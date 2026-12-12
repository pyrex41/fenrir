import {select} from './check.mjs';
import {readFileSync,writeFileSync,mkdtempSync,rmSync,existsSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';

const dir=process.argv[2], read=n=>readFileSync(join(dir,n));
const raw=read('artifact'), base=read('ordinary.s'), leaves=JSON.parse(read('leaves.json'));
const plans=JSON.parse(read('proposal.json')), target=JSON.parse(read('decision.json')).target;
const verify=(ps=plans,a=raw,ls=leaves)=>select(a,base,ls,ps,target);
assert(verify().equals(read('selected.s')));
let count=0;
const reject=(...args)=>{
  assert.throws(()=>verify(...args));
  count++;
};
reject([...plans,...plans]);
reject(plans,raw,[]);
const badLeaf=structuredClone(leaves);
badLeaf[0].code[1]='cmp w0, #2';
reject(plans,raw,badLeaf);

let bad;
for(const [op,replace] of [
  ['mov x15, x8','mov x14, x8'],
  ['cmp w0, #1','cmp w0, #2'],
  ['cmp w0, #12','cmp w0, #11'],
  ['tbnz x9, #63, 9f','nop'],
  ['ubfx x0, x9, #1, #3','ubfx x0, x9, #1, #4'],
  ['ldr x8, [x0, #8]','ldr x8, [x0, #16]'],
  ['mov x0, x15','mov x0, x8'],
  ['mov x8, x15','nop']
]) {
  bad=structuredClone(plans);
  const i=bad[0].code.indexOf(op);
  assert(i>=0);
  bad[0].code[i]=replace;
  reject(bad);
}
function change(fn) {
  const a=JSON.parse(raw);
  let e=a.functions.find(f=>f.id===plans[0].id).body;
  while(e[0]==='let') e=e[4];
  const arm=e.slice(3).find(c=>c[0]===plans[0].variant);
  fn(arm[2]);
  reject(plans,Buffer.from(JSON.stringify(a)));
}
change(b=>b[3][4][2]='3'); // Wrong stride
change(b=>b[3][3][4][3][2]='15'); // Different modulus
change(b=>b[4][2][4][2]='5'); // Wrong midpoint
change(b=>{
  let e=b[4];
  while(e[0]==='if') e=e[3];
  const args=e[4][3];
  [args[4],args[5]]=[args[5],args[4]]; // Same type, different binding
});

const work=mkdtempSync(join(tmpdir(),'fenrir-path-'));
function run(op,...args) {
  const r=spawnSync(process.execPath,[join(import.meta.dirname,'check.mjs'),op,work,...args],{timeout:60000});
  assert.ifError(r.error);
  return r.status;
}
try {
  for(const n of ['artifact','ordinary.s','leaves.json']) writeFileSync(join(work,n),read(n));
  writeFileSync(join(work,'proposal.json'),JSON.stringify(bad));
  assert.equal(run('select',target,'required'),1);
  assert(!existsSync(join(work,'selected.s')));
  assert.equal(run('select',target,'checked'),0);
  assert(readFileSync(join(work,'selected.s')).equals(base));
  assert.equal(run('replay'),0);
  writeFileSync(join(work,'selected.s'),read('selected.s'));
  assert.equal(run('replay'),1);
} finally {
  rmSync(work,{recursive:true,force:true});
}
console.log(target,count,'invalid inputs rejected, exact fallback and stale replay checked');
