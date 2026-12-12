// Speculative loop validation. Unrecognized arms are never executed by the
// shortcut. Each decline transfers the current (not initial) iteration intact.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../../../tools/tc0/pure-call-artifact.mjs';
import {nativeProfile} from '../../../tools/tc1/native-profile.mjs';
import {select as checkPath} from '../path/check.mjs';
import {select as checkSum} from '../sum/check.mjs';

const eq=assert.deepEqual;
function number(e) {
  assert(e[0]==='int' && /^(0|[1-9][0-9]{0,2})$/.test(e[2]));
  return Number(e[2]);
}
function rule(f,sum,update) {
  eq(f.effects,[]);
  eq(f.argument_type.slice(0,4),['Tuple','I64','Bytes','I64']);
  const groups=f.argument_type.slice(4);
  assert([1,2,4].includes(groups.length));
  for(const t of groups) eq(t,update.result_type);
  eq(update.argument_type,['Tuple',update.result_type,'I64','I64','I64']);
  eq(sum.argument_type,['Tuple','Bytes','I64','I64','I64']);
  eq(sum.result_type,'I64');
  eq(sum.effects,[]);
  let body=f.body;
  const args=[];
  for(let i=0;i<groups.length+3;i++) {
    const p=body[3];
    assert(body[0]==='let' && p[0]==='project' && p[3]===String(i));
    eq(p[2],['var',p[2][1],f.parameter_id]);
    args.push(body[2]);
    body=body[4];
  }
  const [offset,bytes,i,...roots]=args;
  const v=id=>['var',id];
  // Strip only site IDs, retaining every variable binding and primitive.
  function term(e) {
    switch(e[0]) {
      case 'int': return number(e);
      case 'var': return v(e[2]);
      case 'prim': return [e[2],...e.slice(3).map(term)];
      case 'call': return ['call',e[2],term(e[3])];
      case 'tuple': return ['tuple',...e.slice(2).map(term)];
      default: assert.fail('unexpected operation '+e[0]);
    }
  }
  function bind(expected) {
    assert(body[0]==='let');
    eq(term(body[3]),expected);
    const id=body[2];
    body=body[4];
    return v(id);
  }
  function follow(condition,choice) {
    assert(body[0]==='if');
    eq(term(body[2]),condition);
    body=body[choice?3:4];
  }
  const length=['bytes_length',v(bytes)];
  const read=pos=>['bytes_index',v(bytes),pos];
  // Current i is unsigned-below length <= 2^31-1, with >=11 bytes
  // available. Length decoding is therefore total. Size is in [2,9].
  follow(['eq',v(i),length],false);
  const hi=bind(['mul',read(v(i)),256]);
  follow(['lt',['sub',length,v(i)],3],false);
  const size=bind(['add',hi,read(['add',v(i),1])]);
  follow(['eq',size,0],false);
  const key=bind(read(['add',v(i),2]));
  const limit=number(body[2][4]),shift=Math.log2((limit+1)/roots.length);
  assert(limit<=255 && Number.isInteger(shift) && shift>=0);
  follow(['gt',key,limit],false);
  const start=bind(['add',v(i),3]),n=bind(['sub',size,1]);
  follow(['le',n,['sub',length,start]],true);
  const end=bind(['add',start,n]);
  const result=bind(['call',sum.name,['tuple',v(bytes),start,end,0]]);
  // A successful final offset addition implies the intermediate addition
  // is safe too. The fold starts at zero and cannot exceed 8*255.
  for(let k=0;k<=limit;k++) {
    let route=body;
    while(route[0]==='if') {
      const c=route[2],threshold=number(c[4]);
      eq(term(c),['lt',key,threshold]);
      route=route[k<threshold?3:4];
    }
    const next=roots.map(v);
    const index=k>>shift;
    assert(index<next.length);
    next[index]=['call',update.name,['tuple',next[index],key,n,result]];
    eq(term(route),['call',f.name,['tuple',['add',['add',v(offset),3],n],v(bytes),end,...next]]);
  }
  return {limit,shift,args};
}

function instructions(plan,limit,shift,path) {
  const label='Lspan'+plan.id, slow=label+'Slow',stop=label+'Stop',loop=label+'Loop',next=label+'Next';
  const code=plan.code;
  let index=0;
  function expect(...ops) {
    for (const op of ops) assert.equal(code[index++],op,'span instruction '+index);
  }
  expect('ldr w0, [x9]','cbnz w0, '+slow,'ldrh w0, [x9, #4]','mov w1, #65535',
    'cmp w0, w1','b.ne '+slow,'ldr x0, [x9, #8]','lsr x1, x0, #31','cbnz x1, '+slow,
    'cmp x10, x0','b.hs '+slow);
  const saves=['x19, x20','x21, x22','x13, x14','x11, x12'];
  for(const pair of saves) expect('stp '+pair+', [sp, #-16]!');
  expect('mov x19, x8','mov x20, x9','mov x21, x10','mov x22, x0',
    loop+':','sub x0, x22, x21','cmp x0, #11','b.lo '+stop,'add x1, x20, x21',
    'ldrh w10, [x1, #72]','rev16 w10, w10','sub w10, w10, #1','sub w2, w10, #1',
    'cmp w2, #7','b.hi '+stop,'ldrb w9, [x1, #74]','cmp w9, #'+limit,'b.hi '+stop,
    'add x0, x10, #3','adds x13, x19, x0','b.vs '+stop,'add x12, x21, x0');
  // Little-endian load. Shift by (-8*n) mod 64 keeps exactly the low n
  // input bytes, zero-filling other lanes, including shift zero when n=8.
  expect('ldur x2, [x1, #75]','neg w3, w10','lsl w3, w3, #3','lsl x2, x2, x3',
    'fmov d0, x2','uaddlv h1, v0.8b','umov w11, v1.h[0]',
    'lsr x0, x9, #'+shift,'ldr x8, [sp, x0, lsl #3]');
  // On success only the designated leaf fields changed. On failure no
  // write occurred. The current and next positions must both survive.
  for(const insn of path.code) {
    assert(!/\b[wx](12|13|19|20|21|22)\b|\bsp\b/.test(insn));
    expect(insn==='ret'?'b '+next:insn);
  }
  expect('b '+stop,next+':','mov x19, x13','mov x21, x12','b '+loop,stop+':',
    'mov x8, x19','mov x9, x20','mov x10, x21');
  for(const pair of saves.reverse()) expect('ldp '+pair+', [sp], #16');
  expect(slow+':');
  eq(index,code.length);
}

export function select(raw,base,leaves,paths,sums,plans,target) {
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const parent=checkPath(raw,base,leaves,paths,target);
  const combined=checkSum(raw,parent,sums,target,'rc');
  const lines=combined.toString().split('\n');
  assert(!combined.includes('Lspan'));
  eq(paths.length,1);
  eq(sums.length,1);
  eq(plans.length,1);
  const [plan]=plans;
  eq(Object.keys(plan).sort(),['code','id','path','sum']);
  eq(plan.sum,sums[0].id);
  eq(plan.path,paths[0].id);
  const fn=id=>a.functions.find(f=>f.id===id);
  const {args,limit,shift}=rule(fn(plan.id),fn(plan.sum),fn(plan.path));
  instructions(plan,limit,shift,paths[0]);
  function unique(label) {
    const index=lines.indexOf(label);
    assert(index>=0 && index===lines.lastIndexOf(label));
    return index;
  }
  const entry=unique('Ldirect'+plan.id+':');
  const loads=args.map((_,i)=>'ldr x'+(8+i)+', [x0, #'+(8+8*i)+']');
  const saves=['x29, x30','x8, x9','x10, x11','x12, x13','x14, x15'];
  const prefix=target==='macos-arm64'?'_':'';
  eq(lines.slice(unique('Lfn'+plan.id+':')+1,entry),[
    ...loads,...saves.map(r=>'stp '+r+', [sp, #-16]!'),
    'mov x1, #'+((1<<args.length)-6),'bl '+prefix+'fen_split_drop',
    ...saves.reverse().map(r=>'ldp '+r+', [sp], #16')]);
  lines.splice(entry+1,0,...plan.code);
  return Buffer.from(lines.join('\n'));
}

const hash=b=>createHash('sha256').update(b).digest('hex');
function main([op,dir,target,mode,...rest]) {
  assert(!rest.length);
  const read=n=>{
    const b=readFileSync(join(dir,n));
    assert(b.length<=16*1024*1024);
    return b;
  };
  if(op==='replay') {
    assert(!target && !mode);
    ({target,mode}=JSON.parse(read('decision.json')));
  } else eq(op,'select');
  assert(nativeProfile.targets.includes(target) && ['required','checked'].includes(mode));
  const names=['artifact','ordinary.s','leaves.json','path.json','sum.json','proposal.json'];
  const files=names.map(read);
  validateFrontendArtifact(files[0],{maxNodes:nativeProfile.limits.max_nodes});
  let selected,verdict;
  try {
    selected=select(files[0],files[1],...files.slice(2).map(b=>JSON.parse(b)),target);
    verdict='checked';
  } catch(err) {
    if(mode==='required') throw err;
    selected=files[1];
    verdict='fallback';
  }
  const dependencies=['check.mjs','propose.shen',...['fields','path','sum'].flatMap(d=>['check.mjs','propose.shen'].map(n=>'../'+d+'/'+n))];
  const decision=Buffer.from(JSON.stringify({format:'fenrir-span-loop/1',mode,target,memory:'rc',verdict,
    files:Object.fromEntries(names.map((n,i)=>[n,hash(files[i])])),selected:hash(selected),
    dependencies:Object.fromEntries(dependencies.map(n=>[n,hash(readFileSync(new URL(n,import.meta.url)))]))},null,2)+'\n');
  if(op==='replay') {
    assert(read('decision.json').equals(decision) && read('selected.s').equals(selected),'stale loop evidence');
  } else {
    writeFileSync(join(dir,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(dir,'decision.json'),decision,{flag:'wx'});
  }
  console.log(verdict,target,hash(selected));
}
if(process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
