// Independent verifier for the pure scalar region experiment. Producer
// choices are untrusted, and the entire assembly fragment is consumed.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,statSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../tc0/pure-call-artifact.mjs';
import {nativeProfile,profileBytes} from '../tc1/native-profile.mjs';
import {select as checkBits} from './check-bitset.mjs';

const regs=Array.from({length:24},(_,i)=>'x'+i).filter((_,i)=>i<=13||i>=19);
const isPtr=t=>!['Bool','I64','Unit'].includes(t);
const sc=n=>n<=2?0:n<=4?1:n===5?2:3;
const capacity=n=>[2,4,5,8][sc(n)];
const mask=fields=>fields.reduce((m,t,i)=>m+(isPtr(t)?1<<i:0),0);
const eq=assert.deepEqual;
const reserve=(k,...r)=>new Set([...k,...r]);
const small=e=>e[0]==='int' && /^(0|[1-9][0-9]{0,3})$/.test(e[2]) && +e[2]<=4095;
const cmp=new Map([['gt','le'],['lt','ge'],['le','gt'],['ge','lt'],['eq','ne']]);

// Binder identities are global. Find every referenced outer value, with
// no dependency on the producer's liveness analysis or register choices.
function live(k,env,...trees) {
  const out=new Set(k);
  function visit(e) {
    if (!Array.isArray(e)) return;
    if (e[0]==='var' && env.has(e[2])) out.add(env.get(e[2]).r);
    for (const child of e) visit(child);
  }
  for (const e of trees) visit(e);
  return out;
}
function free(k) {
  const r=regs.find(r=>!k.has(r));
  assert(r,'register budget');
  return r;
}
function shape(f) {
  assert.equal(f.effects.length,0);
  let body=f.body;
  const params=[];
  if (f.argument_type[0]==='Tuple') {
    for (const [i,t] of f.argument_type.slice(1).entries()) {
      const [kind,,id,p,b]=body;
      assert(kind==='let' && p[0]==='project' && p[3]===String(i));
      eq(p[2],['var',p[2][1],f.parameter_id]);
      params.push([id,t]);
      body=b;
    }
  } else params.push([f.parameter_id,f.argument_type]);
  assert(params.length<=8);
  return {f,params,body};
}

export function verify(raw,base,fragment,plans,target) {
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  assert(nativeProfile.targets.includes(target));
  const mac=target==='macos-arm64';
  const ordinary=base.toString('utf8');
  const entry=(mac?'_':'')+'fenrir_entry';
  const marker='\n'+entry+':\n';
  assert(Buffer.from(ordinary).equals(base) && !ordinary.includes('Lregion'));
  assert.equal(ordinary.split(marker).length,2);
  assert(ordinary.includes('.globl '+entry+'\n'));
  assert(Array.isArray(plans));
  if (plans.length) checkBits(a,base,plans,target,'rc');
  const bits=new Map(plans.map(p=>[p.id,p.kind]));
  const defs=new Map(a.functions.map(f=>[f.name,shape(f)]));
  const top=defs.get(a.entry).f;
  eq(top.argument_type,'I64');
  eq(top.result_type,'I64');
  assert(ordinary.includes(marker+'Lfn'+top.id+':\n'));
  const ctors=new Map();
  let tag=7;
  for (const dt of a.datatypes) for (const c of dt.constructors) {
    assert(!ctors.has(c.name) && c.fields.length<=8);
    ctors.set(c.name,{type:['Data',dt.name],tag:tag++,fields:c.fields});
  }
  const text=fragment.toString('utf8');
  assert(Buffer.from(text).equals(fragment));
  const lines=text.split('\n');
  // TB(N)Z has a signed 14-bit instruction displacement. All guards
  // precede data. Bound the text even if the fragment grows after inlining.
  assert(lines.length<=8000,'region branch reach');
  let i=0;
  function expect(...instructions) {
    for (const expected of instructions)
      assert.equal(lines[i++],expected,'region instruction '+i+' expected '+expected);
  }
  function move(d,r) { if (r!==d) expect('mov '+d+', '+r); }
  function address(d,label) {
    if (mac) expect('adrp '+d+', '+label+'@PAGE','add '+d+', '+d+', '+label+'@PAGEOFF');
    else expect('adrp '+d+', '+label,'add '+d+', '+d+', :lo12:'+label);
  }
  const save=['stp x19, x20','stp x21, x22','stp x23, x24','stp x25, x26','stp x27, x28','stp x0, x30'];
  const restore=save.map(s=>s.replace('stp','ldp')+', [sp], #16').reverse();
  assert(nativeProfile.limits.max_managed_frame_bytes>=3936);
  expect(...save.map(s=>s+', [sp, #-16]!'),'mov x28, sp','sub sp, sp, #3840','mov x27, sp',
    'sub x24, x28, #3, lsl #12','bl LregionFn'+top.id,'mov sp, x28','mov x1, #0',
    'ldp xzr, x30, [sp], #16',...restore.slice(1),'ret','LregionExit:','mov sp, x28',
    ...restore,'b LregionOrdinary');

  // Materialize the exact immutable graph, including tag, pointer bitmap,
  // size class, byte literal bounds and zeroed trailing fields.
  const bytes=new Map(), pool=new Map();
  function literal(e) {
    if (e[0]==='bool') return String(Number(e[2]));
    if (e[0]==='int') return e[2];
    if (e[0]==='bytes') {
      assert(e[2].length<=112);
      bytes.set(e[1],e[2]);
      return 'Lbytes'+e[1];
    }
    if (e[0]!=='construct') return;
    const c=ctors.get(e[3]);
    eq(c.type,['Data',e[2]]);
    assert.equal(c.fields.length,e.length-4);
    const words=[];
    for (const field of e.slice(4)) {
      const w=literal(field);
      if(w===undefined) return;
      words.push(w);
    }
    const key=JSON.stringify([c.tag,mask(c.fields),words]);
    if(!pool.has(key)) pool.set(key,{label:'Lstatic'+pool.size,c,words});
    return pool.get(key).label;
  }
  function data() {
    for (const [id,hex] of [...bytes].reverse()) {
      const n=hex.length/2;
      expect('.p2align 3','Lbytes'+id+':','.long 0','.short 65533','.byte 0,11','.quad '+n);
      for(let j=0;j<hex.length;j+=2) expect('.byte 0x'+hex.slice(j,j+2));
      if(n<56) expect('.zero '+(56-n));
    }
    for (const {label,c,words} of [...pool.values()].reverse()) {
      const n=words.length, m=mask(c.fields);
      if(m) expect(mac?'.section __DATA_CONST,__const':'.section .rodata');
      expect('.p2align 3',label+':','.long 0','.short '+c.tag,'.byte '+m+','+(sc(n)+8));
      for(const word of words) expect('.quad '+word);
      if (n<capacity(n)) expect('.zero '+8*(capacity(n)-n));
      expect('.text');
    }
  }

  function finish(v,exit) {
    move(exit.r,v.r);
    expect(exit.branch);
    return v.t;
  }

  // Check an arbitrary schedule of parallel copies by tracking the original
  // value in each register. Verify frame contents as a set, then require the
  // reverse restore. Distinct live values must survive a caller-clobbering call.
  function call(name,args,t,k,tail=false) {
    const d=free(k), stack=[];
    if (!tail) {
      expect('cmp sp, x24','b.lo LregionExit');
      const need=reserve(k,'x30');
      if(!isPtr(t)) need.add('x27');
      while(need.size) {
        const m=/^(stp|str) (x\d+)(?:, (x\d+))?, \[sp, #-16\]!$/.exec(lines[i++]);
        assert(m && (m[1]==='stp')===!!m[3]);
        assert(need.delete(m[2]));
        if(m[3]) assert(need.delete(m[3]));
        stack.unshift((m[3]?'ldp '+m[2]+', '+m[3]:'ldr '+m[2])+', [sp], #16');
      }
    }
    const state=new Map(regs.map(r=>[r,r]));
    while(lines[i]?.startsWith('mov ')) {
      const m=/^mov (x[0-7]|x25), (x\d+)$/.exec(lines[i++]);
      assert(m && state.has(m[2]));
      state.set(m[1],state.get(m[2]));
    }
    args.forEach((v,n)=>assert.equal(state.get('x'+n),v.r,'wrong argument transfer'));
    expect((tail?'b ':'bl ')+name);
    if(tail) return t;
    move(d,'x0');
    expect(...stack);
    return {t,r:d};
  }

  function actuals(trees,env,k) {
    const values=[];
    for(const [n,e] of trees.entries()) {
      const v=expr(e,env,live(k,env,...trees.slice(n+1)));
      values.push(v);
      k=reserve(k,v.r);
    }
    return values;
  }
  function invoke(e,env,k,tail=false) {
    const {f,params}=defs.get(e[2]);
    const unpack=f.argument_type[0]==='Tuple';
    if(unpack) assert.equal(e[3][0],'tuple');
    const args=actuals(unpack?e[3].slice(2):[e[3]],env,k);
    eq(args.map(v=>v.t),params.map(p=>p[1]));
    const kind=bits.get(f.id);
    if(!kind) return call('LregionFn'+f.id,args,f.result_type,k,tail);
    const [{r:x},{r:y}]=args,r=free(k);
    expect('tbnz '+x+', #63, LregionExit','cmp '+y+', #0','b.le LregionExit',
      'sub x25, '+y+', #1','tst x25, '+y,'b.ne LregionExit');
    if(kind==='test') expect('tst '+x+', '+y,'cset '+r+', ne');
    else expect('orr '+r+', '+x+', '+y);
    const v={r,t:f.result_type};
    return tail ? finish(v,{r:'x0',branch:'ret'}) : v;
  }

  function allocate(c,args,d) {
    eq(args.map(v=>v.t),c.fields);
    const cap=capacity(args.length);
    const flags=mask(c.fields)+256*(8+sc(args.length));
    expect('add x25, x27, #'+(8*(1+cap)),'cmp x25, x28','b.hi LregionExit',
      'movz x26, #'+c.tag+', lsl #32','movk x26, #'+flags+', lsl #48','str x26, [x27]');
    let offset=8;
    for (const group of [args.map(v=>v.r),Array(cap-args.length).fill('xzr')]) {
      for (let j=0;j<group.length;j+=2) {
        const pair=j+1<group.length;
        expect((pair?'stp ':'str ')+group.slice(j,j+2).join(', ')+', [x27, #'+offset+']');
        offset+=pair?16:8;
      }
    }
    eq(offset,8*(1+cap));
    move(d,'x27');
    move('x27','x25');
  }

  function concat(x,y,d) {
    expect('ldr x14, ['+x+', #8]','ldr x15, ['+y+', #8]',
      'add x15, x14, x15','cmp x15, #32','b.hi LregionExit',
      'add x25, x27, #80','cmp x25, x28','b.hi LregionExit',
      'movz x26, #65533, lsl #32','movk x26, #2816, lsl #48',
      'stp x26, x15, [x27]','add x14, x27, x14');
    for (const [src,dst] of [[x,'x27'],[y,'x14']]) for (const offset of [16,32]) {
      expect('ldp x25, x26, ['+src+', #'+offset+']','stp x25, x26, ['+dst+', #'+offset+']');
    }
    move(d,'x27');
    expect('add x27, x27, #80');
    return {t:'Bytes',r:d};
  }

  function equality(args,k) {
    const t=args[0].t;
    eq(t,args[1].t);
    // Bound native helper recursion to one level of byte fields.
    if (t!=='Bytes') {
      assert(t[0]==='Data');
      for (const c of ctors.values()) if (c.type[1]===t[1])
        assert(c.fields.every(s=>!isPtr(s)||s==='Bytes'),'recursive comparison');
    }
    return call((mac?'_':'')+'fen_equal',args,'Bool',k);
  }

  // For signed truncating division the doubled half always fits. Only
  // a positive odd dividend has remainder +1. Require the SAME dividend.
  function parity([,,op,a,b]) {
    const m=a?.[4], q=m?.[4];
    return op==='eq' && b?.[0]==='int' && b[2]==='1' &&
      a[0]==='prim' && a[2]==='sub' && a[3][0]==='var' &&
      m[0]==='prim' && m[2]==='mul' && m[3][0]==='int' && m[3][2]==='2' &&
      q[0]==='prim' && q[2]==='div' && q[3][0]==='var' && q[3][2]===a[3][2] &&
      q[4][0]==='int' && q[4][2]==='2';
  }

  function prim(e,env,k,d) {
    const [,,op,a,b]=e;
    if (parity(e)) {
      const {r}=expr(a[3],env,k);
      expect('and x25, '+r+', #0x8000000000000001','cmp x25, #1','cset '+d+', eq');
      return {t:'Bool',r:d};
    }
    if (op==='not'||op==='bytes_length') {
      const {r}=expr(a,env,k);
      if(op==='not') expect('eor '+d+', '+r+', #1');
      else expect('ldr '+d+', ['+r+', #8]');
      return {t:op==='not'?'Bool':'I64',r:d};
    }
    const args=(op==='add'||op==='sub')&&small(b)
      ? [expr(a,env,k),{r:'#'+b[2],t:'I64'}] : actuals([a,b],env,k);
    const [{r:x,t},{r:y}]=args;
    const operands=d+', '+x+', '+y;
    switch(op) {
      case 'add': case 'sub':
        expect(op+'s '+operands,'b.vs LregionExit');
        break;
      case 'mul':
        expect('smulh x25, '+x+', '+y,'mul '+operands,
          'cmp x25, '+d+', asr #63','b.ne LregionExit');
        break;
      case 'div':
        expect('cbz '+y+', LregionExit','cmn '+y+', #1','b.ne 1f',
          'negs xzr, '+x,'b.vs LregionExit','1:','sdiv '+operands);
        break;
      case 'bytes_concat': return concat(x,y,d);
      case 'bytes_index':
        expect('ldr x25, ['+x+', #8]','cmp '+y+', x25','b.hs LregionExit',
          'add x25, '+x+', #16','ldrb w25, [x25, '+y+']');
        move(d,'x25');
        break;
      default:
        assert(cmp.has(op));
        if (isPtr(t)) {
          eq(op,'eq');
          return equality(args,k);
        }
        expect('cmp '+x+', '+y,'cset '+d+', '+op);
        return {t:'Bool',r:d};
    }
    return {t:'I64',r:d};
  }

  function expr(e,env,k) {
    const [kind,id,p]=e;
    if(kind==='var') {
      assert(env.has(p),'unavailable binder '+p);
      return env.get(p);
    }
    if(kind==='call') return invoke(e,env,k);
    const r=free(k);
    switch(kind) {
      case 'int': case 'bool':
        assert(kind==='bool'||small(e)||p==='-1');
        expect('mov '+r+', #'+literal(e));
        return {r,t:kind==='bool'?'Bool':'I64'};
      case 'bytes':
        address(r,literal(e));
        return {r,t:'Bytes'};
      case 'construct': {
        const label=literal(e), c=ctors.get(e[3]);
        if(label) address(r,label);
        else allocate(c,actuals(e.slice(4),env,k),r);
        return {r,t:c.type};
      }
      case 'prim': return prim(e,env,k,r);
      case 'if': case 'match': case 'let': {
        const join='LregionJoin'+id;
        const t=block(e,env,k,{r,branch:'b '+join});
        expect(join+':');
        return {r,t};
      }
      default: assert.fail('unsupported expression '+kind);
    }
  }

  function branch(e,env,k,label) {
    const [kind,,op,a,b]=e;
    if (kind==='prim' && cmp.has(op)) {
      if(small(b)) {
        const {r}=expr(a,env,k);
        if(op==='eq' && b[2]==='0') expect('cbnz '+r+', '+label);
        else expect('cmp '+r+', #'+b[2],'b.'+cmp.get(op)+' '+label);
        return;
      }
      const args=actuals([a,b],env,k);
      if(isPtr(args[0].t)) {
        eq(op,'eq');
        expect('cbz '+equality(args,k).r+', '+label);
      } else expect('cmp '+args[0].r+', '+args[1].r,'b.'+cmp.get(op)+' '+label);
    } else expect('cbz '+expr(e,env,k).r+', '+label);
  }

  function block(e,env,k,exit) {
    const [kind,id,p,a,b]=e;
    if (kind==='let') {
      const v=expr(a,env,live(k,env,b));
      return block(b,new Map(env).set(p,v),k,exit);
    }
    if (kind==='if') {
      const next='LregionElse'+id;
      branch(p,env,live(k,env,a,b),next);
      const t=block(a,env,k,exit);
      expect(next+':');
      eq(block(b,env,k,exit),t);
      return t;
    }
    if (kind==='match') {
      const arms=e.slice(3);
      const subject=expr(p,env,live(k,env,...arms));
      expect('ldrh w25, ['+subject.r+', #4]');
      const remaining=new Set([...ctors.keys()].filter(n=>ctors.get(n).type[1]===subject.t[1]));
      let t;
      for(const [index,[name,vars,body]] of arms.entries()) {
        assert(remaining.delete(name));
        const {tag,fields}=ctors.get(name);
        const next='LregionArm'+id+'x'+tag, last=index===arms.length-1;
        if(!last) expect('cmp x25, #'+tag,'b.ne '+next);
        const inner=new Map(env);
        const used=live(new Set(),new Map(vars.map(v=>[v,{r:v}])),body);
        const busy=live(reserve(k,subject.r),env,body);
        for(const [j,v] of vars.entries()) if(used.has(v)) {
          const r=free(busy);
          expect('ldr '+r+', ['+subject.r+', #'+8*(j+1)+']');
          inner.set(v,{r,t:fields[j]});
          busy.add(r);
        }
        const result=block(body,inner,k,exit);
        if(t) eq(t,result);
        t=result;
        if(!last) expect(next+':');
      }
      eq(remaining.size,0);
      return t;
    }
    if (kind==='call' && exit.branch==='ret') return invoke(e,env,k,true);
    return finish(expr(e,env,k),exit);
  }

  for (const {f,params,body} of defs.values()) {
    expect('LregionFn'+f.id+':');
    const env=new Map(params.map(([id,t],j)=>[id,{r:'x'+j,t}]));
    eq(block(body,env,new Set(),{r:'x0',branch:'ret'}),f.result_type);
  }
  data();
  expect('');
  eq(i,lines.length);
  const renamed=text.replaceAll('Lstatic','LregionStatic').replaceAll('Lbytes','LregionBytes');
  return Buffer.from(ordinary.replace(marker,()=>marker+renamed+'\n.text\nLregionOrdinary:\n'));
}

const digest=data=>createHash('sha256').update(data).digest('hex');
function main([op,dir,target,mode,...extra]) {
  const get=name=>{
    const path=join(dir,name);
    assert(statSync(path).size<=16*1024*1024);
    return readFileSync(path);
  };
  assert(!extra.length);
  if(op==='replay') {
    assert(!target && !mode);
    ({target,mode}=JSON.parse(get('decision.json')));
  } else eq(op,'select');
  assert(nativeProfile.targets.includes(target) && ['checked','required'].includes(mode));
  const raw=get('artifact'),base=get('ordinary.s'),part=get('part.s'),bits=get('bits.json');
  validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  let verdict, selected;
  try {
    selected=verify(raw,base,part,JSON.parse(bits),target);
    verdict='checked';
  } catch(err) {
    if(mode==='required') throw err;
    selected=base;
    verdict='fallback';
    console.error('Region refused, keeping ordinary lowering',err.message.slice(0,120));
  }
  const decision=Buffer.from(JSON.stringify({format:'fenrir-region/1',target,memory:'rc',mode,verdict,
    input:digest(raw),ordinary:digest(base),proposal:digest(part),bits:digest(bits),selected:digest(selected),
    checker:digest(readFileSync(import.meta.filename)),producer:digest(readFileSync(new URL('../../backends/arm64/region.shen',import.meta.url))),
    bit_checker:digest(readFileSync(new URL('./check-bitset.mjs',import.meta.url))),
    profile:digest(profileBytes)},null,2)+'\n');
  if(op==='replay') {
    assert(get('decision.json').equals(decision) && get('selected.s').equals(selected),'stale region evidence');
  } else {
    writeFileSync(join(dir,'selected.s'),selected,{flag:'wx'});
    writeFileSync(join(dir,'decision.json'),decision,{flag:'wx'});
  }
  console.log(verdict,target,digest(selected));
}
if(process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
