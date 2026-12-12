import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {readFileSync,writeFileSync,renameSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {rewrite} from '../../benchmarks/optimization/compact/check.mjs';

// The replay driver supplies a disposable, previously authenticated bundle.
const d=process.argv[2], read=n=>readFileSync(join(d,n));
const target='solo5-arm64-spt', part=read('part.s'), plans=JSON.parse(read('compact.json'));
const run=(success,...args)=>{
  const p=spawnSync(process.execPath,[join(import.meta.dirname,'../../benchmarks/optimization/compact/image.mjs'),
    args[0],d,...args.slice(1)],{encoding:'utf8',timeout:45000});
  assert.ifError(p.error);
  assert.equal(p.status,success?0:1,p.stderr);
  return p.stderr;
};
const base=read('selected.s');
let count=0;
const reject=(p,b=part)=>{
  assert.throws(()=>rewrite(b,p,target));
  count++;
};
for(const kind of ['select','fall','pair','address']) {
  const ps=structuredClone(plans), p=ps.find(x=>x[1]===kind);
  assert(p);
  p[p.length-1]='nop';
  reject(ps);
}
reject([]);
reject([plans[0],plans[0]]);
reject([[plans[0][0]+1,...plans[0].slice(1)]]);
reject([[0,'unknown']]);
const sel=plans.find(p=>p[1]==='select');
const bad=structuredClone(plans);
bad.find(p=>p[1]==='select')[3]+=' ';
reject(bad);
const lines=part.toString().split('\n');
lines[sel[0]+7]='b.ne LregionExit';
reject([sel],Buffer.from(lines.join('\n')));
const ldr=plans.find(p=>p[1]==='pair');
lines[ldr[0]+1]=lines[ldr[0]];
reject([ldr],Buffer.from(lines.join('\n')));
const addr=plans.find(p=>p[1]==='address');
reject([addr],Buffer.from('.section .rodata\n'+part.toString().split('\n').slice(1).join('\n')));
run(true,'select','required');
assert(!read('final.s').equals(base));
assert(read('final.s').equals(read('compact.s')));
const publish=()=>{
  renameSync(join(d,'final.s'),join(d,'selected.s'));
  renameSync(join(d,'final.json'),join(d,'decision.json'));
};
const old=read('decision.json');
publish();
run(true,'replay');
writeFileSync(join(d,'selected.s'),base);
assert.match(run(false,'replay'),/stale compact evidence/);
writeFileSync(join(d,'decision.json'),old);
writeFileSync(join(d,'compact.json'),JSON.stringify(bad));
run(false,'select','required');
assert(!existsSync(join(d,'final.s')));
run(true,'select','checked');
publish();
assert.equal(JSON.parse(read('decision.json')).outcome,'fallback');
assert(read('selected.s').equals(base));
run(true,'replay');
console.log(count,'invalid rewrites rejected, exact fallback, required refusal and stale selection checked');
