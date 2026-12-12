// Run after run.py, on either a fresh or a retained evidence directory.
import {select} from './check.mjs';
import {readFileSync,writeFileSync,mkdtempSync,rmSync,existsSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';

const dir=process.argv[2];
const read=n=>readFileSync(join(dir,n));
const raw=read('artifact'), ordinary=read('ordinary.s'), plans=JSON.parse(read('proposal.json'));
const target=JSON.parse(read('decision.json')).target;
const verify=(p=plans,a=raw,base=ordinary)=>select(a,base,p,target);
assert(verify().equals(read('selected.s')));
assert.throws(()=>verify([...plans,...plans]));
const corrupt=mutate=>{
  const p=structuredClone(plans);
  mutate(p[0]);
  assert.throws(()=>verify(p));
  return p;
};
corrupt(p=>p.sites.reverse());
corrupt(p=>p.code.shift());
corrupt(p=>p.code.splice(2,1,'b.eq 9f'));
corrupt(p=>p.code.splice(4,1,'cmp w0, #0'));
corrupt(p=>p.code.splice(6,1,'tbnz x9, #1, 8f'));
corrupt(p=>p.code.splice(9,1,'b.vc 9f'));
corrupt(p=>p.code.splice(12,0,'str x0, [x8, #16]'));
const forged=corrupt(p=>p.code.splice(16,1,'str x0, [x8, #40]'));
for(const text of ['Lreuse','Lfill','fen_split_reuse','fen_split_drop']) {
  assert(ordinary.includes(text));
  assert.throws(()=>verify(plans,raw,Buffer.from(ordinary.toString().replaceAll(text,'Wrong'))));
}
const changed=JSON.parse(raw);
let e=changed.functions.find(f=>f.id===plans[0].id).body;
while(e[0]==='let' && e[3][0]==='project') e=e[4];
assert.equal(e[3][4][4][2],'2');
e[3][4][4][2]='3';
assert.throws(()=>verify(plans,Buffer.from(JSON.stringify(changed))));

const work=mkdtempSync(join(tmpdir(),'fenrir-fields-'));
function run(op,...args) {
  const r=spawnSync(process.execPath,[join(import.meta.dirname,'check.mjs'),op,work,...args],{timeout:60000});
  assert.ifError(r.error);
  return r.status;
}
try {
  for(const [name,content] of [['artifact',raw],['ordinary.s',ordinary],['proposal.json',JSON.stringify(forged)]])
    writeFileSync(join(work,name),content);
  assert.equal(run('select',target,'required'),1);
  assert(!existsSync(join(work,'selected.s')));
  assert.equal(run('select',target,'checked'),0);
  assert(readFileSync(join(work,'selected.s')).equals(ordinary));
  assert.equal(run('replay'),0);
  writeFileSync(join(work,'selected.s'),read('selected.s'));
  assert.equal(run('replay'),1);
} finally {
  rmSync(work,{recursive:true,force:true});
}
console.log(target,'14 invalid inputs rejected, exact fallback and stale replay checked');
