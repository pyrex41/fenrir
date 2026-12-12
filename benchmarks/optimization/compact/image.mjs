// Only use rewrites inside a region rederived from the validated source.
// The base selector is also used for replay. Recompute its entire output.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,statSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {verify} from '../../../tools/aarch64/check-region.mjs';
import {profileBytes} from '../../../tools/tc1/native-profile.mjs';
import {rewrite} from './check.mjs';

const [op,dir,...args]=process.argv.slice(2);
const digest=b=>createHash('sha256').update(b).digest('hex');
function read(name) {
  const path=join(dir,name);
  assert(statSync(path).size<=16*1024*1024);
  return readFileSync(path);
}
const source=name=>digest(readFileSync(new URL(name,import.meta.url)));
const input=read('artifact'), ordinary=read('ordinary.s'), part=read('part.s');
const bits=read('bits.json'), proposal=read('compact.json');
const parent=JSON.parse(read('decision.json'));
const {target,mode}=parent;
assert(target==='solo5-arm64-spt' && ['checked','required'].includes(mode));
const region=verify(input,ordinary,part,JSON.parse(bits),target);
let policy;
if(op==='replay') {
  assert(!args.length);
  policy=parent.policy;
} else {
  assert(op==='select' && args.length===1);
  assert(parent.format==='fenrir-region/1' && parent.verdict==='checked');
  assert(read('selected.s').equals(region),'different base region');
  policy=args[0];
}
assert(['checked','required'].includes(policy));
let selected=region, outcome='fallback';
try {
  const changed=rewrite(part,JSON.parse(proposal),target);
  const rename=b=>b.toString().replaceAll('Lstatic','LregionStatic').replaceAll('Lbytes','LregionBytes');
  const pieces=region.toString().split(rename(part));
  assert.equal(pieces.length,2);
  selected=Buffer.from(pieces.join(rename(changed)));
  outcome='checked';
} catch(error) {
  if(policy==='required') throw error;
}
const record=Buffer.from(JSON.stringify({
  format:'fenrir-region-compact/1',target,memory:'rc',mode,verdict:'checked',policy,outcome,
  input:digest(input),ordinary:digest(ordinary),proposal:digest(part),bits:digest(bits),
  region:digest(region),compact:digest(proposal),selected:digest(selected),profile:digest(profileBytes),
  sources:Object.fromEntries(['./image.mjs','./check.mjs','./propose.shen',
    '../../../tools/aarch64/check-region.mjs','../../../tools/aarch64/check-bitset.mjs',
    '../../../backends/arm64/region.shen','../../../backends/arm64/bitset.shen'].map(n=>[n,source(n)]))
},null,2)+'\n');
if(op==='replay') {
  assert(read('decision.json').equals(record) && read('selected.s').equals(selected),'stale compact evidence');
} else {
  writeFileSync(join(dir,'final.json'),record,{flag:'wx'});
  writeFileSync(join(dir,'final.s'),selected,{flag:'wx'});
}
console.log('checked',target,digest(selected),'compact',outcome);
