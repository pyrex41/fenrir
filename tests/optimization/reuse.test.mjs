import test from 'node:test';
import assert from 'node:assert/strict';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {existsSync,readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {spawnSync} from 'node:child_process';

const checker='tools/aarch64/check-reuse.mjs', raw=readFileSync;
const text=p=>raw(p,'utf8');
const read=p=>JSON.parse(text(p));
function run(args,env={},status=0) {
  const r=spawnSync(args[0],args.slice(1),{input:'',encoding:'utf8',timeout:180000,
    env:{...process.env,FENRIR_NATIVE_BUILD:'1',FENRIR_MEMORY:'rc',...env}});
  assert.equal(r.status,status,r.error??r.stdout+r.stderr);
  return r.stdout+r.stderr;
}
function compile(t,source,target) {
  const d=mkdtempSync(join(tmpdir(),'fenrir-reuse-'));
  t.after(()=>rmSync(d,{recursive:true,force:true}));
  const a=join(d,'artifact'),proof=join(d,'proof'),output=join(d,'program.s');
  run(['sh','frontend/fenrir.sh','emit',source,a]);
  const emit=['sh','harness/emit-arm64.sh',target,a,output,'--application'];
  run(emit,{FENRIR_REUSE:'required',FENRIR_REUSE_EVIDENCE:proof});
  run(['bin/fenrir','verify-reuse',proof]);
  const path=n=>join(proof,n);
  const plain=path('ordinary.s'),plan=path('proposal.json'),candidate=path('candidate.s');
  assert(raw(output).equals(raw(candidate)));
  run(emit,{FENRIR_REUSE:'ordinary'});
  assert(raw(output).equals(raw(plain)));
  assert(!text(plain).includes('Lreuse'));
  return {d,a,proof,plain,plan,candidate,target,decision:path('decision.json')};
}
function corrupt(files,mutate,reason) {
  const {d,a,plain,candidate,plan,target}=files;
  const bad=join(d,'bad.s'),out=join(d,'chosen'),strict=join(d,'strict');
  const changed=mutate(text(candidate));
  assert.notEqual(changed,text(candidate));
  writeFileSync(bad,changed);
  const args=['node',checker,'select',a,plain,bad,plan];
  assert.match(run([...args,out,target,'checked','']),reason);
  assert(raw(out).equals(raw(plain)));
  assert.match(run([...args,strict,target,'required',''],{},1),/required constructor reuse refused/);
  assert(!existsSync(strict));
}

for(const target of ['macos-arm64','solo5-arm64-spt']) {
  test('nested aliases and distinct guards '+target,t=>{
    const f=compile(t,'models/compiler/shared-child.fen',target);
    const record=read(f.decision), [fn]=record.functions;
    assert.deepEqual(fn.fills.map(x=>x.token),fn.arms.map(a=>a.token));
    assert.equal(fn.arms[0].fields[0].shared,'dup');
    assert.equal(fn.arms[1].guard,'own rc == 1');
    corrupt(f,s=>s.replace(/(Lmatch6x\d+:[\s\S]*?)cmp w2, #1\nb.ne 8f/,'$1mov w2, #1'),/independent rc/);
    corrupt(f,s=>s.replace('mov x1, #1\nbl ','mov x1, #0\nbl '),/independent rc/);
    corrupt(f,s=>s.replace('cbnz x4, Lreuse','b Lreuse'),/missing fallback/);
    corrupt(f,s=>s.replace('Lfn14:\n','Lfn14:\nnop\n'),/outside selected/);
    const plan=read(f.plan);
    plan[0][1][4][2][4][2][2]=fn.arms[0].token;
    writeFileSync(f.plan,JSON.stringify(plan));
    const out=join(f.d,'fallback');
    assert.match(run(['node',checker,'select',f.a,f.plain,f.candidate,f.plan,out,target,'checked','']),/consumed twice/);
    assert(raw(out).equals(raw(f.plain)));
  });
  test('trap drop, normal transfer and forged ledger '+target,t=>{
    const f=compile(t,'examples/optimization/rebuild.fen',target);
    const record=read(f.decision),[fn]=record.functions;
    assert.deepEqual(fn.traps[0].drop,[fn.arms[0].token]);
    const reg=fn.arms[0].register;
    corrupt(f,s=>s.replace('mov x0, '+reg+'\nmov '+reg+', xzr\ncbz x0, 9f','cbz x0, 9f'),/trap drop/);
    corrupt(f,s=>s.replace('bl Lreport6\nb Lunwind0','bl Lreport6\nret'),/trap edge/);
    fn.traps[0].drop=[];
    writeFileSync(f.decision,JSON.stringify(record));
    assert.match(run(['bin/fenrir','verify-reuse',f.proof],{},1),/different reuse decision/);
  });
}
