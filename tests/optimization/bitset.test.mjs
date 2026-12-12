import test from 'node:test';
import assert from 'node:assert/strict';
import {existsSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {spawnSync} from 'node:child_process';
import {select} from '../../tools/aarch64/check-bitset.mjs';

const target='solo5-arm64-spt', mode='rc', check='tools/aarch64/check-bitset.mjs';
const jit=process.env.FENRIR_SHEN_JIT;
const source=`
(define contains {(Tuple I64 I64) --> Bool}
  flags weight -> (if (< flags weight) false
    (let v (/ flags weight) (= (- v (* 2 (/ v 2))) 1))))
(define mark {(Tuple I64 I64) --> I64}
  flags weight -> (if (< flags weight) (+ flags weight)
    (if (contains flags weight) flags (+ flags weight))))
(define main {I64 --> I64} n -> (mark n 256))
`;

function run(args,expected=0) {
  const r=spawnSync(args[0],args.slice(1),{encoding:'utf8',timeout:120000,
    env:{...process.env,FENRIR_NATIVE_BUILD:'1',FENRIR_MEMORY:mode,FENRIR_NATIVE_BACKEND:'shen'}});
  assert.ifError(r.error);
  assert.equal(r.status,expected,r.stderr+r.stdout);
  return r;
}
function build(t,body=source) {
  const d=mkdtempSync(join(tmpdir(),'bits-'));
  t.after(()=>rmSync(d,{recursive:true,force:true}));
  const path=n=>join(d,n);
  writeFileSync(path('flags.fen'),body);
  run(['sh','frontend/fenrir.sh','emit',path('flags.fen'),path('artifact.json')]);
  run(['sh','harness/emit-arm64.sh',target,path('artifact.json'),path('ordinary.s'),'--application']);
  run([join(jit,'bin/shen-jit'),'script','backends/arm64/bitset.shen',join(jit,'lib'),
       path('artifact.json'),path('proposal.json')]);
  const raw=n=>readFileSync(path(n));
  return {d,path,raw,artifact:JSON.parse(raw('artifact.json')),base:raw('ordinary.s'),
          plans:JSON.parse(raw('proposal.json'))};
}

test('renamed arithmetic and linked predicate with guarded native instructions',t=>{
  const {d,path,raw,artifact,base,plans}=build(t);
  assert.deepEqual(plans.map(p=>p.kind),['test','insert']);
  run([process.execPath,check,'select',d,target,mode,'required']);
  run([process.execPath,check,'replay',d]);
  const changed=raw('selected.s');
  assert(!base.equals(changed));
  const choose=(ps,a=artifact)=>select(a,base,ps,target,mode);
  assert(choose(plans).equals(changed));
  for(const modify of [
    p=>p[0].code.shift(),
    p=>p[1].code.splice(4,1,'tst x2, x8'),
    p=>p[0].code.splice(7,1,'cset x0, eq'),
    p=>p[1].code.splice(6,1,'add x0, x8, x9'),
    p=>p[0].sites.reverse(),
    p=>p.push(p[1]),
  ]){
    const bad=structuredClone(plans);
    modify(bad);
    assert.throws(()=>choose(bad));
  }
  const def=artifact.functions.find(f=>f.name==='contains');
  const constant=def.body[4][4][4][4][4];
  assert.equal(constant[2],'1');
  constant[2]='0';
  assert.throws(()=>choose([plans[1]],artifact));
  writeFileSync(path('selected.s'),base);
  assert.match(run([process.execPath,check,'replay',d],1).stderr,/stale bitset/);
});

test('near miss cannot license insertion, optional refusal keeps identical bytes',t=>{
  const {d,path,raw,plans,base}=build(t,source.replace('(/ v 2)','(/ v 3)'));
  assert.deepEqual(plans,[]);
  writeFileSync(path('proposal.json'),'[{"kind":"insert"}]');
  run([process.execPath,check,'select',d,target,mode,'required'],1);
  assert(!existsSync(path('selected.s')));
  assert.match(run([process.execPath,check,'select',d,target,mode,'checked']).stderr,/refused/);
  assert.equal(JSON.parse(raw('decision.json')).verdict,'fallback');
  assert(raw('selected.s').equals(base));
  run([process.execPath,check,'replay',d]);
});
