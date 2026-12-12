// Trusted local relation for a byte fold. The backend supplies the ordinary
// function, including the tuple calling convention. No proposals execute.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync, writeFileSync, statSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../../../tools/tc0/pure-call-artifact.mjs';
import {nativeProfile,profileBytes} from '../../../tools/tc1/native-profile.mjs';

const sha = data => createHash('sha256').update(data).digest('hex');
function checkTerm(f) {
  assert.deepEqual(f.argument_type,['Tuple','Bytes','I64','I64','I64']);
  assert.equal(f.result_type,'I64');
  assert.deepEqual(f.effects,[]);
  const variable = (e,id) => assert.deepEqual(e,['var',e[1],id]);
  let body=f.body;
  const args=[];
  for (let i=0;i<4;i++) {
    assert.equal(body[0],'let');
    const [, ,id,read,next]=body;
    assert.equal(read[0],'project');
    variable(read[2],f.parameter_id);
    assert.equal(read[3],String(i));
    args.push(id);
    body=next;
  }
  const [buf,start,end,total]=args;
  assert.equal(body[0],'if');
  const [,guard,test,done,recur]=body;
  const prim = (e,op) => assert(e[0]==='prim' && e[2]===op,'expected '+op);
  prim(test,'eq');
  variable(test[3],start);
  variable(test[4],end);
  variable(done,total);
  assert(recur[0]==='call' && recur[2]===f.name);
  const t=recur[3];
  assert(t[0]==='tuple' && t.length===6);
  variable(t[2],buf);
  variable(t[4],end);
  const inc=t[3], add=t[5], read=add[4];
  prim(inc,'add');
  variable(inc[3],start);
  assert.deepEqual(inc[4],['int',inc[4][1],'1']);
  prim(add,'add');
  variable(add[3],total);
  prim(read,'bytes_index');
  variable(read[3],buf);
  variable(read[4],start);
  return [guard,recur[1],inc[1],add[1],read[1]];
}

function instructions(plan,rc) {
  const code=plan.prefix;
  let i=0;
  function expect(...ops) {
    for (const op of ops) assert.equal(code[i++],op,'wrong instruction '+i);
  }
  // Drop is a no-op for immutable image objects. Heap objects, inline
  // bytes and joins take the ordinary path with x8..x11 unchanged.
  if (rc) expect('ldr w4, [x8]','cbnz w4, 9f','ldrh w4, [x8, #4]',
    'mov w5, #65535','cmp w4, w5','b.ne 9f','ldr x4, [x8, #8]','add x2, x8, #72');
  else expect('ldr w4, [x8, #72]','cmn w4, #1','b.ne 9f','ldr x4, [x8]','add x2, x8, #80');
  expect('tbnz x10, #63, 9f','cmp x9, x10','b.hs 9f','cmp x10, x4','b.hi 9f');
  expect('mov x3, x9','mov x4, x11');
  // 16 * 255 fits h1. Intermediate sums are nondecreasing, so a
  // successful checked block addition implies all 16 additions fit.
  const checked=['adds x4, x4, x5','b.vs 9f'];
  expect('6:','sub x6, x10, x3','cmp x6, #16','b.lo 7f','ldr q0, [x2, x3]',
    'uaddlv h1, v0.16b','umov w5, v1.h[0]',...checked,'add x3, x3, #16','b 6b');
  expect('7:','cmp x3, x10','b.eq 8f','ldrb w5, [x2, x3]',...checked,
    'add x3, x3, #1','b 7b','8:','mov x0, x4','mov x1, #0','ret','9:');
  assert.equal(i,code.length);
  const local='Lfold'+plan.id+'_';
  return code.map(line=>line.replace(/^([6-9]):$/,local+'$1:')
    .replace(/ ([6-9])[bf]$/,' '+local+'$1'));
}

export function select(raw,base,plans,target,memory) {
  const {artifact}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  assert(nativeProfile.targets.includes(target) && ['rc','gc'].includes(memory));
  const rc=memory==='rc', sym=target==='macos-arm64'?'_':'';
  const lines=new TextDecoder('utf8',{fatal:true}).decode(base).split('\n');
  assert(Buffer.from(lines.join('\n')).equals(base));
  assert(lines.includes('.globl '+sym+'fenrir_entry') && !base.includes('Lfold'));
  assert(Array.isArray(plans) && plans.length && plans.length<=artifact.functions.length);
  const seen=new Set();
  for (const plan of plans) {
    const f=artifact.functions.find(x=>x.id===plan.id);
    assert(f && !seen.has(f.id));
    seen.add(f.id);
    assert.deepEqual(Object.keys(plan).sort(),['id','prefix','sites']);
    assert.deepEqual(plan.sites,checkTerm(f));
    const unique = label => {
      const pos=lines.indexOf(label);
      assert(pos>0 && pos===lines.lastIndexOf(label),'missing or ambiguous '+label);
      return pos;
    };
    const entry=unique('Lfn'+f.id+':'), direct=unique('Ldirect'+f.id+':');
    for (let i=0;i<4;i++)
      assert.equal(lines[entry+1+i],'ldr x'+(8+i)+', [x0, #'+(8*(i+Number(rc)))+']');
    assert(direct>=entry+5 && lines[direct+1].length>0);
    lines.splice(direct+1,0,...instructions(plan,rc));
  }
  return Buffer.from(lines.join('\n'));
}

function main([op,dir,target,memory,mode,...rest]) {
  assert.equal(rest.length,0);
  const get = name => {
    const path=join(dir,name);
    assert(statSync(path).size<=16*1024*1024);
    return readFileSync(path);
  };
  if (op==='replay') {
    assert(!target && !memory && !mode);
    ({target,memory,mode}=JSON.parse(get('decision.json')));
  } else assert.equal(op,'select');
  assert(['checked','required'].includes(mode));
  const raw=get('artifact.json'), base=get('ordinary.s'), plan=get('proposal.json');
  // Invalid ordinary inputs are never eligible for a fallback.
  validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  assert(nativeProfile.targets.includes(target) && ['rc','gc'].includes(memory));
  let selected, verdict;
  try {
    selected=select(raw,base,JSON.parse(plan),target,memory);
    verdict='checked';
  } catch (err) {
    if (mode==='required') throw err;
    selected=base;
    verdict='fallback';
    console.error('Rejected byte sum, retaining ordinary lowering:',err.message.slice(0,150));
  }
  const report={format:'fenrir-byte-sum/1',mode,target,memory,verdict,
    input:sha(raw),ordinary:sha(base),proposal:sha(plan),selected:sha(selected),
    profile:sha(profileBytes),checker:sha(readFileSync(import.meta.filename)),
    producer:sha(readFileSync(new URL('./propose.shen',import.meta.url))),
    layout:sha(readFileSync(new URL('../../../runtime/native/heap.h',import.meta.url)))};
  const decision=Buffer.from(JSON.stringify(report,null,2)+'\n');
  if (op==='replay') {
    assert(get('decision.json').equals(decision) && get('selected.s').equals(selected),'stale reduction');
  } else {
    writeFileSync(join(dir,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(dir,'decision.json'),decision,{flag:'wx'});
  }
  console.log(verdict,target,memory,report.selected);
}
if (process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
