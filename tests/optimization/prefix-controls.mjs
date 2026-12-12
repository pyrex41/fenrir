// Verify both the structural premises and exact emitted code. Never edit the input bundle.
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {existsSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {select} from '../../tools/aarch64/check-prefix.mjs';
import {validateFrontendArtifact} from '../../tools/tc0/pure-call-artifact.mjs';

const read=name=>readFileSync(join(process.argv[2],name));
const raw=read('artifact'),base=read('ordinary.s'),plans=JSON.parse(read('proposal.json'));
const {target}=JSON.parse(read('decision.json'));
const plan=(ps,k)=>ps.find(p=>p.kind===k);
assert.deepEqual(plans.map(p=>p.kind).sort(),['lower','prefix','range']);
assert(select(raw,base,plans,target).equals(read('selected.s')));
let count=0;
const reject=(ps,src=raw,asm=base)=>{
  assert.throws(()=>select(src,asm,ps,target));
  count++;
};
for(const [kind,from,to] of [
  ['prefix','cbnz w0','cbz w0'],['prefix','ldrh w1','ldrb w1'],
  ['prefix','and w0','orr w0'],['prefix','#65535','#65534'],['prefix','#63','#62'],
  ['prefix','subs x4, x4, x11','subs x4, x4, x9'],['prefix','b.eq','b.ne'],
  ['prefix','b.lo','b.hi'],['prefix','#72','#80'],['prefix','cbz x12','cbnz x12'],
  ['prefix','ldrb w1','ldr w1'],['prefix','csel w0, w5, w0, ls','mov w0, w5'],
  ['prefix','subs x4, x4, #1','subs x4, x4, #2'],['range','ccmp','cmp'],
  ['lower','#25','#26'],['lower','x0, ls','x0, lo']
]) {
  const ps=structuredClone(plans),code=plan(ps,kind).code;
  const i=code.findIndex(s=>s.includes(from));
  assert(i>=0,from);
  code[i]=code[i].replace(from,to);
  reject(ps);
}
reject([]);
reject([plans[0],plans[0]]);
reject([{...plan(plans,'prefix'),helper:'another'}]);
reject([{...plan(plans,'prefix'),id:plan(plans,'range').id}]);
const changed=JSON.parse(raw);
const lower=changed.functions.find(f=>f.id===plan(plans,'lower').id);
lower.body[3][4][2]='31';
const src=Buffer.from(JSON.stringify(changed));
validateFrontendArtifact(src,{maxNodes:2000});
reject([plan(plans,'prefix')],src);
const adapter=base.toString().replace('Lfn'+plan(plans,'prefix').id+':\nldr x8','Lfn'+plan(plans,'prefix').id+':\nldr x9');
reject(plans,raw,Buffer.from(adapter));
reject(plans,raw,Buffer.concat([base,Buffer.from('LprefixLoop:\n')]));
const work=mkdtempSync(join(tmpdir(),'prefix-'));
try {
  const run=(ok,...args)=>{
    const child=spawnSync(process.execPath,[join(import.meta.dirname,'../../tools/aarch64/check-prefix.mjs'),
      args[0],work,...args.slice(1)],{encoding:'utf8',timeout:30000});
    assert.ifError(child.error);
    assert.equal(child.status,ok?0:1,child.stderr);
    return child.stderr;
  };
  const write=(name,b)=>writeFileSync(join(work,name),b);
  write('artifact',raw);
  write('ordinary.s',base);
  write('proposal.json',JSON.stringify([{...plan(plans,'prefix'),helper:'another'}]));
  run(false,'select',target,'required');
  assert(!existsSync(join(work,'selected.s')));
  run(true,'select',target,'checked');
  assert(readFileSync(join(work,'selected.s')).equals(base));
  run(true,'replay');
  write('selected.s',read('selected.s'));
  assert.match(run(false,'replay'),/stale evidence/);
} finally {
  rmSync(work,{recursive:true,force:true});
}
console.log(target,count,'mutations rejected, required refusal, exact fallback and stale output checked');
