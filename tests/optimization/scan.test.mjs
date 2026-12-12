import test from 'node:test';
import assert from 'node:assert/strict';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {existsSync,readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {specialize} from '../../tools/aarch64/check-scan.mjs';

const fields='examples/optimization/fields.fen',mac='macos-arm64';
const raw=x=>readFileSync(x);
const json=x=>JSON.parse(raw(x));
function run(args,env={},status=0) {
  const r=spawnSync(args[0],args.slice(1),{input:'',encoding:'utf8',timeout:120000,
    env:{...process.env,FENRIR_NATIVE_BUILD:'1',FENRIR_NATIVE_BACKEND:'shen',...env}});
  assert.equal(r.status,status,r.error??r.stdout+r.stderr);
  return r.stdout+r.stderr;
}
function work(t) {
  const dir=mkdtempSync(join(tmpdir(),'check-scan-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  return dir;
}
function compile(dir,source=fields,mode='rc',target=mac) {
  const artifact=join(dir,'artifact'),out=join(dir,'cert');
  run(['sh','frontend/fenrir.sh','emit',source,artifact]);
  const cmd=['sh','harness/emit-arm64.sh',target,artifact,join(dir,'checked.s'),'--application'];
  run(cmd,{FENRIR_SCAN_EVIDENCE:out,FENRIR_MEMORY:mode,FENRIR_SCAN:'required'});
  run(['bin/fenrir','verify-scan',out]);
  const record=json(join(out,'decision.json'));
  const base=join(out,'ordinary.s'),plans=join(out,'proposal.json');
  const ordinary=join(dir,'ordinary.s');
  run([...cmd.slice(0,4),ordinary,'--application'],{FENRIR_MEMORY:mode,FENRIR_SCAN:'ordinary'});
  assert(raw(ordinary).equals(raw(base)));
  assert(!raw(base).includes('LscanTable'));
  assert(raw(join(out,'selected.s')).equals(raw(join(dir,'checked.s'))));
  return {record,artifact,plans,base,out};
}

test('both layouts and relocation forms check independently for the two HTTP loops and fields',t=>{
  for (const target of [mac,'solo5-arm64-spt']) for (const mode of ['rc','gc']) {
    const {record:r}=compile(work(t),fields,mode,target);
    assert.equal(r.memory,mode);
    assert.equal(r.layout.bytes,mode==='rc'?72:80);
    assert.deepEqual(r.scans.map(x=>x.name),['field-end']);
    assert.deepEqual(r.scans[0].table,Array.from({length:256},(_,i)=>i===44?1:i>=48&&i<=57?2:0));
    const {record:h}=compile(work(t),'benchmarks/http/service.fen',mode,target);
    assert.deepEqual(h.scans.map(x=>x.name),['path-end','value-end']);
    assert.deepEqual(h.scans.map(x=>x.range),[[33,126],[32,126]]);
  }
});

test('tampered proposals fall back to byte-identical ordinary lowering, required mode fails',t=>{
  const dir=work(t),{artifact,base,plans}=compile(dir);
  const edits=[
    [p=>p.table[44]='2',/action mismatch/],
    [p=>{p.range[0]='44'; p.prefix[p.prefix.indexOf('movi v1.16b, #48')]='movi v1.16b, #44';},/terminating byte/],
    [p=>{const i=p.prefix.indexOf('cmp x9, x4'); [p.prefix[i],p.prefix[i+2]]=[p.prefix[i+2],p.prefix[i]];},/unexpected instruction/],
    [p=>p.prefix[p.prefix.indexOf('cmp x6, #16')]='cmp x6, #15',/unexpected instruction/],
    [p=>p.prefix[p.prefix.indexOf('b.hi 9f')]='b.gt 9f',/unexpected instruction/],
    [p=>p.prefix.push('ret'),/prefix length/],
    [p=>p.guardId=p.indexId,/operand or boundary/],
    [p=>p.prefix[0]='ldrh w3, [x8, #6]',/unexpected instruction/]
  ];
  for(const [i,[edit,reason]] of edits.entries()) {
    const corrupt=join(dir,'bad'+i),fallback=join(dir,'ordinary'+i),strict=join(dir,'required'+i);
    const proposal=json(plans);
    edit(proposal[0]);
    writeFileSync(corrupt,JSON.stringify(proposal));
    const args=['node','tools/aarch64/check-scan.mjs','select',artifact,base,corrupt];
    assert.match(run([...args,fallback,mac,'rc','checked','']),reason);
    assert(raw(base).equals(raw(fallback)));
    assert.match(run([...args,strict,mac,'rc','required',''],{},1),/required byte specialization/);
    assert(!existsSync(strict));
  }
  assert.throws(()=>specialize(raw(artifact),raw(base),raw(plans),mac,'gc'),/unexpected instruction/);
});

test('changing a helper after recognition, a receipt or final assembly fails replay',t=>{
  const {artifact,base,plans,out}=compile(work(t));
  const changed=raw(artifact).toString().replace('"le"','"lt"');
  assert.throws(()=>specialize(Buffer.from(changed),raw(base),raw(plans),mac,'rc'),/action mismatch/);
  const cert=join(out,'decision.json'),selected=join(out,'selected.s'),original=raw(cert),d=json(cert);
  d.scans[0].table[1]=2;
  writeFileSync(cert,JSON.stringify(d)+'\n');
  assert.match(run(['bin/fenrir','verify-scan',out],{},1),/corrupt or stale/);
  writeFileSync(cert,original);
  writeFileSync(selected,raw(selected).toString().replace('ldrb w5','ldrb w6'));
  assert.match(run(['bin/fenrir','verify-scan',out],{},1),/changed checked output/);
});

test('effectful predicate and overflow in recursive increment stay ordinary',t=>{
  for(const source of [
    raw(fields).toString().replace('false (<= c b)','false (do (emit "byte" c) (<= c b))'),
    raw(fields).toString().replace('(+ i 1)','(+ i 9223372036854775807)')]) {
    const dir=work(t),src=join(dir,'unsafe.fen'),out=join(dir,'evidence');
    writeFileSync(src,source);
    const cmd=['bin/fenrir','check','--target',mac,src];
    run(cmd,{FENRIR_SCAN:'checked',FENRIR_SCAN_EVIDENCE:out});
    assert.equal(json(join(out,'decision.json')).format,'fenrir-ordinary-scan/1');
    assert.match(run(cmd,{FENRIR_SCAN:'required'},1),/required byte specialization unavailable/);
  }
});
