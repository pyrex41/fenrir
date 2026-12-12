// Validate composition of a pure owned-record update with a single indexed
// parent rebuild. The candidate cannot choose its own field routing.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../../../tools/tc0/pure-call-artifact.mjs';
import {nativeProfile} from '../../../tools/tc1/native-profile.mjs';
import {select as checkLeaf} from '../fields/check.mjs';

const eq=assert.deepEqual;
const variable=(e,v)=>eq(e,['var',e[1],v]);
const op=(e,p)=>assert(e[0]==='prim' && e[2]===p);
function numeric(e) {
  assert(e[0]==='int' && /^(0|[1-9][0-9]{0,3})$/.test(e[2]));
  return Number(e[2]);
}

function verifyRoute(e,index,n,variant,data,binders,leaf,args,body) {
  while(e[0]==='if') {
    const c=e[2];
    op(c,'lt');
    variable(c[3],index);
    e=e[n<numeric(c[4])?3:4];
  }
  eq(e.slice(0,4),['construct',e[1],data,variant]);
  assert(body.includes('Lreuse'+e[1]+':') && body.includes('Lfill'+e[1]+':'));
  eq(e.length,4+binders.length);
  for(const [j,id] of binders.entries()) {
    const field=e[4+j];
    if(j!==n) variable(field,id);
    else {
      assert(field[0]==='call' && field[2]===leaf.name && field[3][0]==='tuple');
      const actual=field[3].slice(2), expected=[id,...args];
      eq(actual.length,expected.length);
      actual.forEach((x,i)=>variable(x,expected[i]));
    }
  }
}

export function select(raw,base,leaves,plans,target) {
  // Consume the independently validated instruction sequence as a lemma.
  // Only the parent entry is changed in this experiment.
  checkLeaf(raw,base,leaves,target);
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const lines=base.toString().split('\n');
  const ctors=a.datatypes.flatMap(t=>t.constructors.map(c=>({...c,data:t.name})));
  assert(Array.isArray(plans) && plans.length>0);
  const seen=new Set();
  for(const plan of plans) {
    const {id,variant}=plan;
    assert(!seen.has(id));
    seen.add(id);
    const parent=a.functions.find(f=>f.id===id);
    const leaf=a.functions.find(f=>f.id===plan.leaf);
    const dependencies=leaves.filter(p=>p.id===leaf.id);
    eq(dependencies.length,1);
    const c=ctors.find(c=>c.name===variant);
    eq(parent.effects,[]);
    eq(parent.argument_type,leaf.argument_type);
    eq(parent.result_type,leaf.result_type);
    eq(parent.result_type,['Data',c.data]);
    const arity=parent.argument_type.length-1;
    assert(arity>=2 && arity<=7); // x15 must be free throughout the child.
    const width=c.fields.length;
    assert([2,4,8].includes(width));
    for(const t of c.fields) eq(t,parent.result_type);
    let e=parent.body;
    const params=[];
    for(let i=0;i<arity;i++) {
      assert(e[0]==='let' && e[3][0]==='project' && e[3][3]===String(i));
      variable(e[3][2],parent.parameter_id);
      params.push(e[2]);
      e=e[4];
    }
    assert(e[0]==='match');
    variable(e[2],params[0]);
    const [,binders,arm]=e.slice(3).find(a=>a[0]===variant);
    assert(arm[0]==='let');
    const div=arm[3], sub=div[3], mul=sub[4], quotient=mul[4];
    op(div,'div'); op(sub,'sub'); op(mul,'mul'); op(quotient,'div');
    variable(sub[3],params[1]);
    variable(quotient[3],params[1]);
    const stride=numeric(div[4]), block=numeric(mul[3]);
    eq(numeric(quotient[4]),block);
    eq(block,width*stride);
    assert(stride>0 && Number.isInteger(Math.log2(stride)));
    const position=label=>{
      const i=lines.indexOf(label);
      assert(i>=0 && lines.lastIndexOf(label)===i);
      return i;
    };
    const start=position('Lfn'+id+':'), entry=position('Ldirect'+id+':');
    const loads=params.map((_,i)=>'ldr x'+(8+i)+', [x0, #'+8*(i+1)+']');
    const saves=['x29, x30','x8, x9','x10, x11','x12, x13','x14, x15'];
    const prefix=target==='macos-arm64'?'_':'';
    eq(lines.slice(start+1,entry),[...loads,...saves.map(r=>'stp '+r+', [sp, #-16]!'),
      'mov x1, #1','bl '+prefix+'fen_split_drop',...saves.reverse().map(r=>'ldp '+r+', [sp], #16')]);
    const body=lines.slice(entry+1,position('Lreturn'+id+':'));
    assert(body.includes('bl '+prefix+'fen_split_reuse'));
    // For a nonnegative key the quotient product lies in [0,key].
    // The remainder is in [0,block), so exhaust the entire set of possible
    // routes. No expression other than a comparison is skipped on a route.
    for(let n=0;n<width;n++) verifyRoute(arm[4],arm[2],n,variant,c.data,binders,leaf,params.slice(1),body);
    const code=['mov x15, x8','ldr w0, [x8]','cmp w0, #1','b.ne 9f',
      'ldrh w0, [x8, #4]','cmp w0, #'+(ctors.indexOf(c)+7),'b.ne 9f','tbnz x9, #63, 9f',
      'ubfx x0, x9, #'+Math.log2(stride)+', #'+Math.log2(width),
      'add x0, x15, x0, lsl #3','ldr x8, [x0, #8]'];
    for(const insn of dependencies[0].code) {
      assert(!insn.includes('x15'));
      code.push(insn==='mov x0, x8'?'mov x0, x15':insn);
    }
    code.push('mov x8, x15');
    eq(plan,{id,variant,leaf:leaf.id,code});
    lines.splice(entry+1,0,...code);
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
  const leaves=read('leaves.json'); const raw=read('artifact'),base=read('ordinary.s'),proposal=read('proposal.json');
  validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  let selected,verdict;
  try {
    selected=select(raw,base,JSON.parse(leaves),JSON.parse(proposal),target);
    verdict='checked';
  } catch(err) {
    if(mode==='required') throw err;
    selected=base;
    verdict='fallback';
  }
  const report=Buffer.from(JSON.stringify({format:'fenrir-path/1',target,mode,memory:'rc',verdict,
    leaf_checker:digest(readFileSync(new URL('../fields/check.mjs',import.meta.url))),leaves:digest(leaves),artifact:digest(raw),ordinary:digest(base),proposal:digest(proposal),selected:digest(selected),
    checker:digest(readFileSync(import.meta.filename)),producer:digest(readFileSync(new URL('propose.shen',import.meta.url)))},null,2)+'\n');
  if(op==='replay') {
    assert(read('selected.s').equals(selected) && read('decision.json').equals(report),'stale evidence');
  } else {
    writeFileSync(join(d,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(d,'decision.json'),report,{flag:'wx'});
  }
  console.log(verdict,target,digest(selected));
}
if(process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
