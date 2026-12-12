import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../tc0/pure-call-artifact.mjs';
import {nativeProfile,profileBytes} from '../tc1/native-profile.mjs';

const eq=assert.deepEqual;
function syntax(e) {
  // Keep the original binder identities and order, eliding only site IDs.
  const [kind,,x,...tail]=e;
  switch(kind) {
    case 'prim': return [x,...tail.map(syntax)];
    case 'tuple': case 'if': return [kind,...e.slice(2).map(syntax)];
    case 'call': case 'let': return [kind,x,...tail.map(syntax)];
    case 'var': return ['v',x];
    case 'int': case 'bool': return x;
    default: assert.fail('unsupported prefix operation');
  }
}

function rule(f,kind,defs) {
  eq(f.effects,[]);
  let e=f.body;
  const params=[];
  if(f.argument_type[0]==='Tuple') {
    for(const i of f.argument_type.slice(1).keys()) {
      assert(e[0]==='let' && e[3][0]==='project' && e[3][3]===String(i));
      eq(e[3][2],['var',e[3][2][1],f.parameter_id]);
      params.push(['v',e[2]]);
      e=e[4];
    }
  } else params.push(['v',f.parameter_id]);
  const tree=syntax(e);
  if(kind==='range') {
    eq(f.argument_type,['Tuple','I64','I64','I64']);
    eq(f.result_type,'Bool');
    const [x,low,high]=params;
    eq(tree,['if',['lt',x,low],false,['le',x,high]]);
    return '';
  }
  if(kind==='lower') {
    eq(f.argument_type,'I64');
    eq(f.result_type,'I64');
    const [x]=params, name=tree[1][1];
    eq(tree,['if',['call',name,['tuple',x,'65','90']],['add',x,'32'],x]);
    rule(defs.get(name),'range',defs);
    return name;
  }
  eq(kind,'prefix');
  eq(f.argument_type,['Tuple','Bytes','I64','Bytes','I64','Bool']);
  eq(f.result_type,'Bool');
  const [a,i,b,j,fold]=params, body=tree[3][3], x=['v',body[1]], name=body[3][1][1][2][1];
  eq(tree,['if',['eq',j,['bytes_length',b]],true,
    ['if',['ge',i,['bytes_length',a]],false,
      ['let',body[1],['bytes_index',a,i],
        ['if',['eq',['if',fold,['call',name,x],x],['bytes_index',b,j]],
          ['call',f.name,['tuple',a,['add',i,'1'],b,['add',j,'1'],fold]],false]]]]);
  rule(defs.get(name),'lower',defs);
  return name;
}

function instructions(id,kind) {
  // With NZCV=0 the signed LE condition is false if the first comparison
  // failed. Unsigned (x-65)<=25 is true exactly on 65..90, where x+32 fits.
  if(kind==='range') return ['cmp x8, x9','ccmp x8, x10, #0, ge','cset x0, le','mov x1, #0','ret'];
  if(kind==='lower') return ['sub x1, x0, #65','cmp x1, #25','add x2, x0, #32',
    'csel x0, x2, x0, ls','mov x1, #0','ret'];
  const label=s=>'Lprefix'+s+id,slow=label('Slow'),no=label('No'),yes=label('Yes');
  // Both references are immortal external leaves. The unsigned subtraction
  // checks reject negative indices and out-of-range suffixes. A finished
  // word succeeds even at an invalid buffer position. Otherwise, if the
  // remaining buffer is shorter, a match is impossible and all operations
  // until the first mismatch or end are total. No call can overflow an index.
  return ['ldr w0, [x8]','ldr w1, [x10]','orr w0, w0, w1','cbnz w0, '+slow,
    'ldrh w0, [x8, #4]','ldrh w1, [x10, #4]','and w0, w0, w1',
    'mov w2, #65535','cmp w0, w2','b.ne '+slow,'ldr x4, [x10, #8]','ldr x5, [x8, #8]',
    'orr x0, x4, x5','tbnz x0, #63, '+slow,'subs x4, x4, x11','b.lo '+slow,'b.eq '+yes,
    'subs x5, x5, x9','b.lo '+slow,'cmp x5, x4','b.lo '+no,
    'add x2, x8, x9','add x2, x2, #72','add x3, x10, x11','add x3, x3, #72',
    label('Loop')+':','ldrb w0, [x2], #1','ldrb w1, [x3], #1','cbz x12, '+label('Compare'),
    'sub w5, w0, #65','cmp w5, #25','add w5, w0, #32','csel w0, w5, w0, ls',
    label('Compare')+':','cmp w0, w1','b.ne '+no,'subs x4, x4, #1','b.ne '+label('Loop'),
    yes+':','mov x0, #1','mov x1, #0','ret',no+':','mov x0, #0','mov x1, #0','ret',slow+':'];
}

export function select(raw,base,plans,target) {
  assert(nativeProfile.targets.includes(target));
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const lines=base.toString().split('\n'),sym=target==='macos-arm64'?'_':'';
  assert(lines.includes('.globl '+sym+'fenrir_entry') && !base.includes('Lprefix'));
  assert(Buffer.from(lines.join('\n')).equals(base));
  const defs=new Map(a.functions.map(f=>[f.name,f])),seen=new Set();
  assert(Array.isArray(plans) && plans.length && plans.length<=defs.size);
  const index=label=>{
    const i=lines.indexOf(label);
    assert(i>0 && lines.lastIndexOf(label)===i);
    return i;
  };
  for(const p of plans) {
    const {id,kind}=p;
    assert(!seen.has(id));
    seen.add(id);
    const f=a.functions.find(x=>x.id===id);
    eq(p,{id,kind,helper:rule(f,kind,defs),code:instructions(id,kind)});
    let entry=index('Lfn'+id+':')+1;
    if(kind!=='lower') {
      const loads=f.argument_type.slice(1).map((_,i)=>'ldr x'+(8+i)+', [x0, #'+8*(i+1)+']');
      const save=['x29, x30','x8, x9','x10, x11','x12, x13','x14, x15'];
      const adapter=[...loads,...save.map(r=>'stp '+r+', [sp, #-16]!'),
        'mov x1, #'+(kind==='prefix'?5:0),'bl '+sym+'fen_split_drop',
        ...save.slice(1).reverse().map(r=>'ldp '+r+', [sp], #16')];
      if(kind==='prefix') adapter.push(...save.slice(1).reverse().map(r=>'stp '+r+', [sp, #-16]!'),
                                        'bl Ldirect'+id);
      else adapter.push('ldp x29, x30, [sp], #16','Ldirect'+id+':');
      eq(lines.slice(entry,entry+adapter.length),adapter);
      entry=index('Ldirect'+id+':')+1;
    }
    eq(lines[entry],'stp x29, x30, [sp, #-16]!');
    lines.splice(entry,0,...p.code);
  }
  return Buffer.from(lines.join('\n'));
}
const digest=b=>createHash('sha256').update(b).digest('hex');
function main([op,d,target,mode,...extra]) {
  assert(!extra.length);
  const read=n=>{
    const b=readFileSync(join(d,n));
    assert(b.length<=16*1024*1024);
    return b;
  };
  if(op==='replay') {
    assert(!target && !mode);
    ({target,mode}=JSON.parse(read('decision.json')));
  } else eq(op,'select');
  assert(nativeProfile.targets.includes(target) && ['checked','required'].includes(mode));
  const raw=read('artifact'),base=read('ordinary.s'),proposal=read('proposal.json');
  validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  let selected,verdict;
  try {
    selected=select(raw,base,JSON.parse(proposal),target);
    verdict='checked';
  } catch(err) {
    if(mode==='required') throw err;
    selected=base;
    verdict='fallback';
  }
  const report=Buffer.from(JSON.stringify({format:'fenrir-prefix/1',target,mode,memory:'rc',verdict,
    artifact:digest(raw),ordinary:digest(base),proposal:digest(proposal),selected:digest(selected),
    profile:digest(profileBytes),checker:digest(readFileSync(import.meta.filename)),producer:digest(readFileSync(new URL('../../backends/arm64/byte-prefix.shen',import.meta.url)))},null,2)+'\n');
  if(op==='replay') {
    assert(read('selected.s').equals(selected) && read('decision.json').equals(report),'stale evidence');
  } else {
    writeFileSync(join(d,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(d,'decision.json'),report,{flag:'wx'});
  }
  console.log(verdict,target,digest(selected));
}
if(process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
