// Translation validator for the byte-scan prefix and its read-only table.
// Only the unmodified input bytes and the proposed output are inputs here.
// No backend pattern matcher, optimized IR or helper interpreter is trusted.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {mkdirSync,readFileSync,statSync,writeFileSync} from 'node:fs';
import {decode} from '../tc0/canonical.mjs';
import {join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {validateFrontendArtifact} from '../tc0/pure-call-artifact.mjs';
import {nativeProfile,profileBytes} from '../tc1/native-profile.mjs';

const sha=b=>createHash('sha256').update(b).digest('hex');
const file=path=>readFileSync(new URL(path,import.meta.url));
const isVar=(x,v)=>x?.[0]==='var'&&x[2]===v;
const literal=(x,n)=>x?.[0]==='int'&&x[2]===String(n);
function require(ok,why) { if (!ok) throw Error(why); }

function unbox(f) {
  const [kind,...types]=f.argument_type;
  require(kind==='Tuple'&&types.length<=8&&!f.effects.length,'expected a pure tuple method');
  let body=f.body;
  const params=types.map((_,i)=>{
    const p=body[3];
    require(body[0]==='let' && p[0]==='project' && isVar(p[2],f.parameter_id) && p[3]===String(i),
      'bad argument projection');
    const binder=body[2];
    body=body[4];
    return binder;
  });
  return {body,params};
}

function decisions(artifact,fn) {
  assert.deepEqual(fn.argument_type,['Tuple','Bytes','I64']);
  assert.equal(fn.result_type,'I64');
  const {body,params:[buf,i]}=unbox(fn);
  const [,guardId,eq,end,read]=body;
  require(body[0]==='if' && eq[0]==='prim' && eq[2]==='eq' && isVar(eq[3],i)
    && eq[4][0]==='prim' && eq[4][2]==='bytes_length' && isVar(eq[4][3],buf) && literal(end,-1),
    'end test must precede read');
  const [,letId,c,index,branch]=read;
  require(read[0]==='let' && index[0]==='prim' && index[2]==='bytes_index'
    && isVar(index[3],buf) && isVar(index[4],i),'different buffer or index');
  const helpers=new Map(), leaves=new Set();
  let work=1000000;
  function tick(depth) { require(--work>=0 && depth<96,'validator work limit'); }
  function value(x,env,depth) {
    tick(depth);
    const [tag,,a,b,d]=x;
    const child=t=>value(t,env,depth+1);
    if (tag==='int' && /^(0|[1-9]\d{0,2})$/.test(a)) return Number(a);
    if (tag==='bool') return a;
    if (tag==='var' && env.has(a)) return env.get(a);
    if (tag==='if') return child(child(a)?b:d);
    if (tag==='prim') {
      const p=child(b), q=child(d);
      switch (a) {
        case 'eq':return p===q;
        case 'lt':return p<q;
        case 'le':return p<=q;
        case 'gt':return p>q;
        case 'ge':return p>=q;
      }
    }
    if (tag==='call' && b[0]==='tuple') {
      const f=artifact.functions.find(g=>g.name===a);
      require(f && f!==fn,'invalid predicate call');
      const {body,params}=unbox(f);
      const args=b.slice(2).map(child);
      require(args.length===params.length,'predicate arity');
      helpers.set(a,{name:a,id:f.id,sha256:sha(JSON.stringify(f))});
      return value(body,new Map(params.map((n,j)=>[n,args[j]])),depth+1);
    }
    throw Error('unsupported or partial predicate at '+x[1]);
  }
  const table=Array.from({length:256},(_,byte)=>{
    let x=branch;
    while (x[0]==='if') {
      const p=value(x[2],new Map([[c,byte]]),0);
      require(typeof p==='boolean','non-Boolean test');
      x=x[p?3:4];
    }
    leaves.add(x[1]);
    if (literal(x,-1)) return 0;
    if (isVar(x,i)) return 1;
    const args=x[3],plus=args?.[3];
    require(x[0]==='call' && x[2]===fn.name && args[0]==='tuple' && args.length===4 &&
      isVar(args[2],buf) && plus[0]==='prim' && plus[2]==='add' && isVar(plus[3],i) && literal(plus[4],1),
      'unsafe scan continuation');
    return 2;
  });
  return {name:fn.name,id:fn.id,buf,i,guardId,letId,indexId:index[1],byteBinder:c,
    leaves:[...leaves],helpers:[...helpers.values()],table};
}

function layout(memory) {
  if (memory==='rc') return {tag:4,tagBits:16,length:8,bytes:72,argument:'borrowed'};
  require(memory==='gc','unknown memory layout');
  return {tag:72,tagBits:32,length:0,bytes:80,argument:'traced'};
}

// Check actual machine instructions in order, including addressing and all
// branch destinations in the local prefix. Later instructions are the
// ordinary slow path. A signed negative index is above length as unsigned.
function prefix(lines,start,info,abi,target) {
  let pos=start;
  function take(...expected) {
    for (const op of expected) require(lines[pos++]===op,'unexpected instruction at line '+pos+', expected '+op);
  }
  const sym='LscanTable'+info.id;
  take('Ldirect'+info.id+':');
  if (abi.tagBits===16)
    take('ldrh w3, [x8, #4]','mov w4, #0xffff','cmp w3, w4','b.ne 9f','ldr x4, [x8, #8]');
  else take('ldr w3, [x8, #72]','cmn w3, #1','b.ne 9f','ldr x4, [x8]');
  take('cmp x9, x4','b.hi 9f','add x2, x8, #'+abi.bytes);
  if (target==='macos-arm64') take('adrp x0, '+sym+'@PAGE','add x0, x0, '+sym+'@PAGEOFF');
  else take('adrp x0, '+sym,'add x0, x0, :lo12:'+sym);
  let range=null;
  if (lines[pos]!=='6:') {
    const lo=Number(lines[pos].split('#')[1]), hi=Number(lines[pos+1].split('#')[1]);
    require(Number.isInteger(lo) && Number.isInteger(hi) && lo>=0 && lo<=hi && hi<=255 &&
      info.table.slice(lo,hi+1).every(n=>n===2),'vector range includes terminating byte');
    range=[lo,hi];
    take('movi v1.16b, #'+lo,'movi v2.16b, #'+hi,'6:',
         'sub x6, x4, x9','cmp x6, #16','b.lo 7f','ldr q0, [x2, x9]',
         'cmhs v3.16b, v0.16b, v1.16b','cmhs v4.16b, v2.16b, v0.16b',
         'and v3.16b, v3.16b, v4.16b','uminv b3, v3.16b','umov w5, v3.b[0]',
         'cbz w5, 7f','add x9, x9, #16','b 6b','7:');
  } else take('6:');
  take('cmp x9, x4','b.eq 8f','ldrb w5, [x2, x9]','ldrb w5, [x0, x5]',
       'cbz w5, 8f','cmp w5, #1','b.eq 7f','add x9, x9, #1','b 6b','8:',
       'mov x9, #-1','7:','mov x0, x9','mov x1, #0','ret','9:');
  require(lines[pos]?.length>0,'missing slow path');
  return {range,prefix_sha256:sha(lines.slice(start,pos).join('\n')),slow_path_line:pos+1};
}

export function validate(raw,assembly,target,memory) {
  require(nativeProfile.targets.includes(target),'unsupported target');
  const abi=layout(memory);
  const {artifact}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const lines=new TextDecoder('utf8',{fatal:true}).decode(assembly).split('\n');
  const tables=lines.filter(l=>/^LscanTable\d+:$/.test(l));
  require(tables.length>0 && new Set(tables).size===tables.length,'missing or duplicate scan table');
  require(lines.filter(l=>l.includes('LscanTable')).length===3*tables.length,'unbound table reference');
  const scans=tables.map(label=>{
    const id=label.slice('LscanTable'.length,-1);
    const fn=artifact.functions.find(f=>f.id===id);
    require(fn,'no such scanner');
    const info=decisions(artifact,fn);
    const data=lines.indexOf(label)+1;
    for (const [b,a] of info.table.entries()) require(lines[data+b]==='.byte '+a,'action mismatch for byte '+b);
    const entry='Ldirect'+id+':', start=lines.indexOf(entry);
    require(start>0 && start===lines.lastIndexOf(entry),'missing or ambiguous direct entry');
    if (memory==='rc') require(lines[start-1]==='ret' && lines.slice(0,start).includes('bl Ldirect'+id),
      'no boxed caller for borrowed bytes');
    const emitted=prefix(lines,start,info,abi,target);
    return {...info,...emitted};
  });
  return {format:'fenrir-checked-scan/1',artifact_sha256:sha(raw),assembly_sha256:sha(assembly),
    profile:nativeProfile.id,profile_sha256:sha(profileBytes),target,memory,layout:abi,
    heap_sha256:sha(file('../../runtime/native/heap.h')),checker_sha256:sha(file('./check-scan.mjs')),
    recognizer_sha256:sha(file('../../backends/arm64/byte-scan.shen')),scans};
}

// Splice only at the start of an existing direct entry. Recheck the result
// including the two address instructions, all guards, table and exact extent.
// No arbitrary assembly from a proposal may follow the checked block.
export function specialize(raw,base,plans,target,memory) {
  const original=new TextDecoder('utf8',{fatal:true}).decode(base);
  require(original.endsWith('\n') && !original.includes('LscanTable'),'expected ordinary assembly');
  const jobs=decode(plans);
  require(Array.isArray(jobs) && jobs.length>0 && jobs.length<=32,'no bounded proposal');
  const entries=new Map(),data=[];
  for (const job of jobs) {
    const {id,table,prefix}=job;
    require(typeof id==='string' && /^\d+$/.test(id) && Array.isArray(table) && table.length===256 &&
      table.every(a=>['0','1','2'].includes(a)),'invalid table');
    require(Array.isArray(prefix) && prefix.length<=64 && prefix.every(l=>typeof l==='string' && /^[ -~]+$/.test(l)),
      'invalid instruction sequence');
    const key='Ldirect'+id+':';
    require(!entries.has(key),'duplicate proposal');
    entries.set(key,job);
    data.push('LscanTable'+id+':',...table.map(a=>'.byte '+a));
  }
  const lines=original.slice(0,-1).split('\n');
  const output=[],ends=new Map();
  for (const line of lines) {
    output.push(line);
    const job=entries.get(line);
    if (job) {
      output.push(...job.prefix);
      ends.set(job.id,output.length+1);
    }
  }
  const assembly=Buffer.from([...output,...data,''].join('\n'));
  const record=validate(raw,assembly,target,memory);
  for (const [index,scan] of record.scans.entries()) {
    const job=jobs[index];
    assert.equal(ends.get(scan.id),scan.slow_path_line,'prefix length differs from validation');
    assert.deepEqual(Object.keys(job).sort(),['buf','byteBinder','guardId','i','id','indexId','letId','prefix','range','table']);
    for (const k of ['buf','byteBinder','guardId','i','id','indexId','letId'])
      assert.equal(job[k],scan[k],'wrong operand or boundary '+k);
    assert.deepEqual(job.range,(scan.range??[0,-1]).map(String),'wrong vector range');
  }
  return {assembly,record:{...record,ordinary_sha256:sha(base),proposal_sha256:sha(plans)}};
}

const encode=x=>Buffer.from(JSON.stringify(x)+'\n');
function bounded(path,max=1048576) {
  require(statSync(path).size<=max,'validation input limit');
  return readFileSync(path);
}

function replay(dir) {
  const get=name=>bounded(join(dir,name),16777216);
  const cert=get('decision.json');
  const {target,memory}=JSON.parse(cert);
  const {assembly,record}=specialize(get('artifact.json'),get('ordinary.s'),get('proposal.json'),target,memory);
  require(encode(record).equals(cert),'corrupt or stale scan certificate');
  require(assembly.equals(get('selected.s')),'changed checked output');
  console.log('CHECKED',record.scans.map(s=>s.name).join(', '),record.assembly_sha256);
}

function select([input,base,proposal,out,target,memory,mode,dir,...extra]) {
  require(!extra.length && dir!==undefined && ['checked','required','ordinary'].includes(mode),'invalid selection');
  const raw=bounded(input),ordinary=bounded(base,16777216);
  let plans=Buffer.from('[]'),decision,selected=ordinary;
  const start=performance.now();
  try {
    require(mode!=='ordinary','disabled by caller');
    require(proposal,'no eligible scan');
    plans=bounded(proposal);
    const {record,assembly}=specialize(raw,ordinary,plans,target,memory);
    decision=record;
    selected=assembly;
  } catch (e) {
    decision={format:'fenrir-ordinary-scan/1',target,memory,artifact_sha256:sha(raw),
      ordinary_sha256:sha(ordinary),reason:e.message.slice(0,300)};
  }
  const ms=performance.now()-start;
  if (dir) {
    mkdirSync(dir);
    for (const [name,content] of [['artifact.json',raw],['ordinary.s',ordinary],['proposal.json',plans],
      ['selected.s',selected],['decision.json',encode(decision)],['validation-ms.txt',ms.toFixed(3)+'\n']])
      writeFileSync(join(dir,name),content,{flag:'wx'});
  }
  if (decision.scans) console.error('checked byte scans',decision.scans.map(s=>s.name).join(', '));
  else {
    console.error('ordinary byte lowering',decision.reason);
    require(mode!=='required','required byte specialization unavailable');
  }
  writeFileSync(out,selected,{flag:'wx'});
}

if (process.argv[1] && resolve(process.argv[1])===fileURLToPath(import.meta.url)) {
  try {
    const [op,...args]=process.argv.slice(2);
    if (op==='replay' && args.length===1) replay(args[0]);
    else if (op==='select') select(args);
    else throw Error('use replay DIR');
  } catch (e) { console.error('scan check failed',e.message.slice(0,300)); process.exitCode=1; }
}
