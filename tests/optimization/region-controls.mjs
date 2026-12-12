// Run against the exact timed programs extracted by replay-region.py.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,rmSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
import {verify} from '../../tools/aarch64/check-region.mjs';

const root=process.argv[2], target='solo5-arm64-spt';
let count=0;
for (const lane of ['search','check']) {
  const dir=join(root,'spt',lane);
  const read=n=>readFileSync(join(dir,n));
  const raw=read('artifact'), base=read('ordinary.s'), part=read('part.s'), plans=JSON.parse(read('bits.json'));
  const accept=(code=part,ps=plans,t=target)=>verify(raw,base,code,ps,t);
  assert(accept().equals(read('selected.s')));
  assert.throws(()=>accept(part,plans,'macos-arm64'));
  assert.throws(()=>accept(Buffer.concat([part,Buffer.from('ret\n')])));
  const bad=structuredClone(plans);
  bad[0].sites.shift();
  assert.throws(()=>accept(part,bad));
  count+=3;
  const mutations=[
    ['mov sp, x28','mov sp, x24'],
    ['sub sp, sp, #3840','sub sp, sp, #3824'],
    ['ldp x0, x30, [sp]','ldp x1, x30, [sp]'],
    ['b LregionOrdinary','ret'],
    ['cmp sp, x24','cmp sp, x27'],
    ['ldp x27, x30, [sp]','ldp x30, x27, [sp]'],
    ['b.vs LregionExit','b.vc LregionExit'],
    ['cmp x25, x28','cmp x25, x27'],
    ['0x8000000000000001','1'],
    ['b.ne LregionExit','b.eq LregionExit'],
    ['#63, LregionExit','#62, LregionExit'],
    ['.byte 6,9','.byte 2,9'],
    ['.short 65533','.short 65534'],
    ['ldrh w25','ldrh w24'],
    ['.p2align 3','.p2align 2'],
  ];
  if(lane==='check') mutations.push(['b.hs LregionExit','b.hi LregionExit']);
  else mutations.push(
    ['mov x25, x0','mov x25, x1'],
    ['bl fen_equal','bl fen_drop'],
    ['movk x26, #2310','movk x26, #2304'],
    ['cmp x15, #32','cmp x15, #33'],
    ['add x25, x27, #80','add x25, x27, #72'],
    ['stp x25, x26, [x14, #32]','stp x25, x26, [x14, #40]'],
    ['.byte 0x62','.byte 0x63']);
  for(const [from,to] of mutations) {
    assert(part.includes(from),lane+' missing '+from);
    assert.throws(()=>accept(Buffer.from(part.toString().replace(from,to))),from);
    count++;
  }
  if(lane!=='search') continue;
  const cli=(success,...args)=>{
    const result=spawnSync(process.execPath,[join(import.meta.dirname,'../../tools/aarch64/check-region.mjs'),
      args[0],dir,...args.slice(1)],{timeout:30000,encoding:'utf8'});
    assert.ifError(result.error);
    assert.equal(result.status,success?0:1,result.stderr);
    return result.stderr;
  };
  writeFileSync(join(dir,'selected.s'),base);
  assert.match(cli(false,'replay'),/stale region evidence/);
  for(const f of ['decision.json','selected.s']) rmSync(join(dir,f));
  writeFileSync(join(dir,'part.s'),part.toString().replace('b.vs LregionExit','nop'));
  cli(false,'select',target,'required');
  assert(!existsSync(join(dir,'selected.s')));
  assert.match(cli(true,'select',target,'checked'),/Region refused/);
  assert.equal(JSON.parse(read('decision.json')).verdict,'fallback');
  assert(read('selected.s').equals(base));
  cli(true,'replay');
}
console.log(count,'corruptions rejected, stale output detected, exact fallback replayed');
