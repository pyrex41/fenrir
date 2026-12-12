// Translation validation for short-circuiting owned scalar record rebuilds.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../../../tools/tc0/pure-call-artifact.mjs';
import {nativeProfile} from '../../../tools/tc1/native-profile.mjs';

const eq=assert.deepEqual;
const variable=(e,v)=>eq(e,['var',e[1],v]);
const literal=(e,n)=>eq(e,['int',e[1],String(n)]);
function rule(f,plan,tag,fields,body) {
  eq(f.effects,[]);
  assert(f.argument_type[0]==='Tuple' && f.argument_type.length<=9);
  eq(f.argument_type[1],f.result_type);
  assert(f.argument_type.slice(2).every(t=>t==='I64'));
  const args=new Map();
  let e=f.body;
  for(let i=0;i<f.argument_type.length-1;i++) {
    assert(e[0]==='let' && e[3][0]==='project' && e[3][3]===String(i));
    variable(e[3][2],f.parameter_id);
    args.set(e[2],'x'+(i+8));
    e=e[4];
  }
  const [subject]=args.keys();
  args.delete(subject);
  let even, key;
  if(e[0]==='let') {
    // For every signed input 2*trunc(key/2) fits and equals key iff it is even.
    even=e[2];
    const product=e[3], div=product[4];
    assert(product[0]==='prim' && product[2]==='mul' && div[0]==='prim' && div[2]==='div');
    literal(product[3],2);
    literal(div[4],2);
    key=div[3][2];
    variable(div[3],key);
    assert(args.has(key));
    e=e[4];
  }
  assert(e[0]==='match');
  variable(e[2],subject);
  const [,binders,result]=e.slice(3).find(a=>a[0]===plan.variant);
  assert(fields.length===binders.length && fields.length<=8 && fields.every(t=>t==='I64'));
  const sites=[];
  function leaf(c) {
    eq(c.slice(0,4),['construct',c[1],f.result_type[1],plan.variant]);
    // Ordinary ownership lowering must already be able to consume and
    // reuse this argument on this branch. Borrowed calls are ineligible.
    assert(body.includes('Lreuse'+c[1]+':') && body.includes('Lfill'+c[1]+':'));
    const pre=[],writes=[];
    for(const [i,x] of c.slice(4).entries()) {
      if(x[0]==='var') {
        variable(x,binders[i]);
        continue;
      }
      assert(x[0]==='prim' && x[2]==='add');
      variable(x[3],binders[i]);
      const rhs=x[4], r='x'+writes.length, address='[x8, #'+8*(i+1)+']';
      let operand;
      if(rhs[0]==='int') {
        assert(/^[1-8]$/.test(rhs[2]));
        operand='#'+rhs[2];
      } else {
        variable(rhs,rhs[2]);
        operand=args.get(rhs[2]);
        assert(operand);
      }
      sites.push(x[1]);
      assert(body.includes('bl Lreport'+x[1]));
      pre.push('ldr '+r+', '+address,'adds '+r+', '+r+', '+operand,'b.vs 9f');
      writes.push('str '+r+', '+address);
    }
    return [...pre,...writes,'mov x0, x8','mov x1, #0','ret'];
  }
  const code=['ldr w0, [x8]','cmp w0, #1','b.ne 9f','ldrh w0, [x8, #4]','cmp w0, #'+tag,'b.ne 9f'];
  if(even!==undefined) {
    assert(result[0]==='if' && result[2][0]==='prim' && result[2][2]==='eq');
    variable(result[2][3],key);
    variable(result[2][4],even);
    code.push('tbnz '+args.get(key)+', #0, 8f',...leaf(result[3]),'8:',...leaf(result[4]));
  } else code.push(...leaf(result));
  assert(sites.length);
  eq(plan,{id:f.id,variant:plan.variant,sites,code:[...code,'9:']});
}

export function select(raw,base,plans,target) {
  assert(nativeProfile.targets.includes(target));
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const lines=base.toString('utf8').split('\n');
  assert(Buffer.from(lines.join('\n')).equals(base));
  const symbol=target==='macos-arm64'?'_':'';
  assert(lines.includes('.globl '+symbol+'fenrir_entry'));
  const ctors=new Map();
  let tag=7;
  for(const t of a.datatypes) for(const c of t.constructors) {
    assert(!ctors.has(c.name));
    ctors.set(c.name,{tag:tag++,fields:c.fields,type:t.name});
  }
  assert(Array.isArray(plans) && plans.length && plans.length<=a.functions.length*ctors.size);
  const seen=new Set();
  for(const plan of plans) {
    const {id,variant,code}=plan;
    const f=a.functions.find(f=>f.id===id), c=ctors.get(variant);
    eq(f.result_type,['Data',c.type]);
    const key=id+'/'+variant;
    assert(!seen.has(key));
    seen.add(key);
    const idx=label=>{
      const i=lines.indexOf(label);
      assert(i>=0 && lines.lastIndexOf(label)===i);
      return i;
    };
    const start=idx('Lfn'+id+':')+1, entry=idx('Ldirect'+id+':');
    const prefix=f.argument_type.slice(1).map((_,i)=>'ldr x'+(8+i)+', [x0, #'+(8+8*i)+']');
    const saves=['x29, x30','x8, x9','x10, x11','x12, x13','x14, x15'];
    eq(lines.slice(start,entry),[...prefix,...saves.map(r=>'stp '+r+', [sp, #-16]!'),
      'mov x1, #1','bl '+symbol+'fen_split_drop',...saves.reverse().map(r=>'ldp '+r+', [sp], #16')]);
    const body=lines.slice(entry+1,idx('Lreturn'+id+':'));
    assert(body.includes('bl '+symbol+'fen_split_reuse'));
    rule(f,plan,c.tag,c.fields,body);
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
  const report=Buffer.from(JSON.stringify({format:'fenrir-fields/1',target,mode,memory:'rc',verdict,
    artifact:digest(raw),ordinary:digest(base),proposal:digest(proposal),selected:digest(selected),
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
