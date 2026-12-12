import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,mkdtempSync,rmSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {spawnSync} from 'node:child_process';
import {select} from './check.mjs';

const dir=process.argv[2], read=n=>readFileSync(join(dir,n)), json=n=>JSON.parse(read(n));
const raw=read('artifact'),base=read('ordinary.s'),target=json('decision.json').target;
const names=['leaves.json','path.json','sum.json','proposal.json'];
const plans=names.map(json);
const verify=(ps=plans,a=raw)=>select(a,base,...ps,target);
assert(verify().equals(read('selected.s')));
let count=0;
function reject(ps,a) {
  assert.throws(()=>verify(ps,a));
  count++;
}
for(let i=0;i<4;i++) {
  const p=structuredClone(plans);
  p[i].pop();
  reject(p);
}
let bad;
for(const [from,to] of [
  ['cmp x0, #11','cmp x0, #10'],
  ['rev16 w10, w10','nop'],
  ['cmp w2, #7','cmp w2, #8'],
  ['cmp w9, #63','cmp w9, #64'],
  ['ldur x2, [x1, #75]','ldur x2, [x1, #76]'],
  ['lsl x2, x2, x3','lsr x2, x2, x3'],
  ['adds x13, x19, x0','add x13, x19, x0'],
  ['lsr x0, x9, #4','lsr x0, x9, #5'],
  ['ldr x8, [sp, x0, lsl #3]','ldr x8, [sp]'],
  ['mov x21, x12','mov x21, x13'],
  ['mov x10, x21','mov x10, x19'],
  ['ldp x19, x20, [sp], #16','ldp x20, x19, [sp], #16']
]) {
  bad=structuredClone(plans);
  const code=bad[3][0].code, i=code.indexOf(from);
  assert(i>=0,from);
  code[i]=to;
  reject(bad);
}
function change(find,mutate) {
  const a=JSON.parse(raw);
  const f=a.functions.find(f=>f.id===plans[3][0].id);
  function visit(x) {
    if(!Array.isArray(x)) return false;
    if(find(x)) { mutate(x); return true; }
    return x.some(visit);
  }
  assert(visit(f.body));
  reject(plans,Buffer.from(JSON.stringify(a)));
}
change(x=>x[0]==='int' && x[2]==='256',x=>x[2]='255');
change(x=>x[0]==='int' && x[2]==='48',x=>x[2]='49');
change(x=>x[0]==='prim' && x[2]==='le',x=>x[2]='lt');
change(x=>x[0]==='call' && x[2]==='sum-range',x=>x[3][5][2]='1');
change(x=>x[0]==='call' && x[2]==='update-group',x=>[x[3][4],x[3][5]]=[x[3][5],x[3][4]]);

const work=mkdtempSync(join(tmpdir(),'short-span-'));
function run(op,...args) {
  const p=spawnSync(process.execPath,[join(import.meta.dirname,'check.mjs'),op,work,...args],{timeout:60000});
  assert.ifError(p.error);
  return p.status;
}
try {
  for(const n of ['artifact','ordinary.s',...names]) writeFileSync(join(work,n),read(n));
  writeFileSync(join(work,'proposal.json'),JSON.stringify(bad[3]));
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
