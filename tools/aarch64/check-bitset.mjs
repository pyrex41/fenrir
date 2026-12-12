// Translation validation for guarded single-bit membership and insertion.
// The validated ordinary code supplies the direct numeric ABI and slow path.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync, statSync, writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../tc0/pure-call-artifact.mjs';
import {nativeProfile, profileBytes} from '../tc1/native-profile.mjs';

const digest = data => createHash('sha256').update(data).digest('hex');
const producer = new URL('../../backends/arm64/bitset.shen',import.meta.url);

function rule(f, kind, functions) {
  assert.deepEqual(f.argument_type,['Tuple','I64','I64']);
  assert.deepEqual(f.effects,[]);
  const variable = (e,id) => assert.deepEqual(e,['var',e[1],id]);
  const op = (e,name) => assert(e[0]==='prim' && e[2]===name, 'expected '+name);
  const literal = (e,n) => assert.deepEqual(e,['int',e[1],String(n)]);
  let b=f.body;
  const field = i => {
    const [, ,id,p,next]=b;
    assert(b[0]==='let' && p[0]==='project' && p[3]===String(i));
    variable(p[2],f.parameter_id);
    b=next;
    return id;
  };
  const x=field(0), y=field(1);
  const binary = (e,name) => {
    op(e,name);
    variable(e[3],x);
    variable(e[4],y);
  };
  assert(b[0]==='if');
  binary(b[2],'lt');
  const a=b[3], other=b[4];
  if (kind==='test') {
    assert.equal(f.result_type,'Bool');
    assert.deepEqual(a,['bool',a[1],false]);
    assert.equal(other[0],'let');
    const [, ,q,div,eq]=other;
    binary(div,'div');
    op(eq,'eq');
    literal(eq[4],1);
    const sub=eq[3], mul=sub[4], half=mul[4];
    op(sub,'sub');
    variable(sub[3],q);
    op(mul,'mul');
    literal(mul[3],2);
    op(half,'div');
    variable(half[3],q);
    literal(half[4],2);
    return [b[1],div[1],eq[1],sub[1],mul[1],half[1]];
  }
  assert.equal(kind,'insert');
  assert.equal(f.result_type,'I64');
  binary(a,'add');
  assert.equal(other[0],'if');
  const call=other[2], tuple=call[3];
  assert(call[0]==='call' && tuple[0]==='tuple' && tuple.length===4);
  variable(tuple[2],x);
  variable(tuple[3],y);
  rule(functions.get(call[2]),'test',functions);
  variable(other[3],x);
  binary(other[4],'add');
  return [b[1],a[1],call[1],other[4][1]];
}

export function select(artifact, base, plans, target, memory) {
  const lines = new TextDecoder('utf8',{fatal:true}).decode(base).split('\n');
  assert(Buffer.from(lines.join('\n')).equals(base));
  assert(nativeProfile.targets.includes(target) && ['rc','gc'].includes(memory));
  assert(lines.includes('.globl '+(target==='macos-arm64'?'_':'')+'fenrir_entry'));
  assert(!base.includes('LbitSlow'));
  const defs = new Map(artifact.functions.map(f=>[f.name,f]));
  assert(Array.isArray(plans) && plans.length && plans.length<=defs.size);
  const seen = new Set();
  for (const plan of plans) {
    const {id, kind, sites, code} = plan;
    assert.deepEqual(Object.keys(plan).sort(),['code','id','kind','sites']);
    const f=artifact.functions.find(f=>f.id===id);
    assert(f && !seen.has(id));
    seen.add(id);
    assert.deepEqual(rule(f,kind,defs),sites);
    const start = label => {
      const pos=lines.indexOf(label);
      assert(pos>0 && pos===lines.lastIndexOf(label),'missing or ambiguous '+label);
      return pos+1;
    };
    const boxed=start('Lfn'+id+':'), entry=start('Ldirect'+id+':');
    assert.deepEqual(lines.slice(boxed,entry-1),memory==='gc'
      ? ['ldr x8, [x0, #0]','ldr x9, [x0, #8]']
      : ['ldr x8, [x0, #8]','ldr x9, [x0, #16]',
         'stp x29, x30, [sp, #-16]!','stp x8, x9, [sp, #-16]!','stp x10, x11, [sp, #-16]!',
         'stp x12, x13, [sp, #-16]!','stp x14, x15, [sp, #-16]!','mov x1, #0',
         'bl '+(target==='macos-arm64'?'_':'')+'fen_split_drop',
         'ldp x14, x15, [sp], #16','ldp x12, x13, [sp], #16','ldp x10, x11, [sp], #16',
         'ldp x8, x9, [sp], #16','ldp x29, x30, [sp], #16']);
    assert.equal(lines[entry],'stp x29, x30, [sp, #-16]!');
    const slow='LbitSlow'+id;
    // x8 >= 0, x9 > 0 and x9 & (x9-1) == 0. Thus x9 is 2^k
    // with 0 <= k <= 62. Division is total and the low quotient bit
    // is bit k of x8. Adding an absent bit cannot overflow the sign.
    const fast=kind==='test'?['tst x8, x9','cset x0, ne']:['orr x0, x8, x9'];
    assert.deepEqual(code,['tbnz x8, #63, '+slow,'cmp x9, #0','b.le '+slow,
      'sub x2, x9, #1','tst x2, x9','b.ne '+slow,...fast,'mov x1, #0','ret',slow+':']);
    lines.splice(entry,0,...code);
  }
  return Buffer.from(lines.join('\n'));
}

function main([op,dir,target,memory,mode,...extra]) {
  const get = name => {
    const path=join(dir,name);
    assert(statSync(path).size<=16*1024*1024);
    return readFileSync(path);
  };
  assert(!extra.length);
  if (op==='replay') {
    assert(!target && !memory && !mode);
    ({target,memory,mode}=JSON.parse(get('decision.json')));
  } else assert.equal(op,'select');
  assert(['checked','required'].includes(mode));
  assert(nativeProfile.targets.includes(target) && ['rc','gc'].includes(memory));
  const raw=get('artifact.json'), base=get('ordinary.s'), proposal=get('proposal.json');
  const {artifact}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  let selected, verdict;
  try {
    selected=select(artifact,base,JSON.parse(proposal),target,memory);
    verdict='checked';
  } catch (err) {
    if (mode==='required') throw err;
    verdict='fallback';
    selected=base;
    console.error('Bitset plan refused, keeping ordinary lowering',err.message.slice(0,120));
  }
  const decision=Buffer.from(JSON.stringify({format:'fenrir-bitset/1',verdict,target,memory,mode,
    input:digest(raw),ordinary:digest(base),proposal:digest(proposal),selected:digest(selected),
    checker:digest(readFileSync(import.meta.filename)),producer:digest(readFileSync(producer)),
    profile:digest(profileBytes)},null,2)+'\n');
  if (op==='replay') {
    assert(get('decision.json').equals(decision) && get('selected.s').equals(selected),'stale bitset evidence');
  } else {
    writeFileSync(join(dir,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(dir,'decision.json'),decision,{flag:'wx'});
  }
  console.log(verdict,target,memory,digest(selected));
}
if (process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
