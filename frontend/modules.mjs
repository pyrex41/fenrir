// Closed, nominal module instances. Only the Shen reader accepts input text.
// A generated abstract client and the final executable are checked separately.
import assert from 'node:assert/strict';
import {join,resolve} from 'node:path';
import {parseArgs} from 'node:util';
import {readFileSync,writeFileSync,mkdirSync,statSync,unlinkSync,existsSync} from 'node:fs';
import {scratch,derive,recheck,shen,native,identity,digest,read,bytes,profileLimits} from './evidence.mjs';
import {validateFrontendArtifact} from '../tools/tc0/pure-call-artifact.mjs';

const hash = value => digest(bytes(value));
const cap = /^[A-Z][A-Za-z0-9_]{0,33}$/;
const lower = /^[a-z][A-Za-z0-9_-]{0,33}$/;
const positions = new WeakMap();
const at = node => positions.get(node) ?? 'generated';
const array = Array.isArray;
const word = x => array(x) ? x[0] : x;
const has = (x,s) => array(x) ? x.some(y=>has(y,s)) : x===s;
const literals = x => x.startsWith('"') || x.startsWith('#x');
const tagged = (term,origin) => { positions.set(term,origin); return term; };

function request(dir,op,data) {
  const out = join(dir,'result.json');
  if (existsSync(out)) unlinkSync(out);
  writeFileSync(join(dir,'modules.json'),bytes(data));
  shen('modules',dir,op);
  return read(out);
}

function datum([k,l,c,v],role) {
  const loc = role+':'+l+':'+c;
  if (k==='list'||k==='brace') {
    const children = v.map(x=>datum(x,role));
    assert(children.length,loc+' empty form');
    return tagged(k==='list'?children:['{',...children],loc);
  }
  if (k==='str') {
    const buf = Buffer.from(v.map(Number));
    const text = buf.toString('utf8');
    if (buf.equals(Buffer.from(text)) && !/[\u0000-\u0009\u000b-\u001f]/.test(text))
      return JSON.stringify(text);
    return '#x'+buf.toString('hex');
  }
  if (k==='hex') return '#x'+v;
  assert(!/^(zfen|Zfen)/.test(v),loc+' generated names are reserved');
  return v;
}

function sources(dir,paths,roles) {
  const files = paths.map((p,i)=>{
    assert(statSync(p).size<=65536,'UNKNOWN module byte limit');
    const path = join(dir,roles[i]+'.input');
    writeFileSync(path,readFileSync(p));
    return path;
  });
  return request(dir,'read',files).map((forms,i)=>({
    sha:digest(readFileSync(files[i])),forms:forms.map(d=>datum(d,roles[i]))
  }));
}

function print(x) {
  if (!array(x)) return x;
  return x[0]==='{' ? '{'+x.slice(1).map(print).join(' ')+'}' : '('+x.map(print).join(' ')+')';
}
const code = forms => forms.map(print).join('\n')+'\n';
function checked(dir,forms) {
  const source = code(forms);
  assert(Buffer.byteLength(source)<=262144,'UNKNOWN expanded source limit');
  const cwd = process.cwd();
  try {
    process.chdir(dir);
    writeFileSync('solution.fen',source);
    const bundle = derive(dir,'solution.fen',native);
    recheck(dir,bundle);
    const nodes = validateFrontendArtifact(bytes(bundle.artifact),profileLimits(native)).node_count;
    return {...bundle,nodes,source};
  } finally { process.chdir(cwd); }
}

function self(s,re) {
  assert(typeof s==='string' && s.startsWith('Self.') && re.test(s.slice(5)),'expected qualified declaration '+s);
  return s.slice(5);
}
function declarations(forms,api) {
  const table = new Map();
  function add(name,f) {
    assert(!table.has(name),at(f)+' duplicate '+name);
    table.set(name,f);
  }
  for (const f of forms) {
    const [kind,n,...rest] = f;
    if (kind==='datatype') {
      assert(rest.length,'missing constructors');
      add(self(n,cap),f);
      for (const ctor of rest) add(self(word(ctor),cap),f);
    } else if (api && kind==='opaque') {
      assert(!rest.length,'opaque type exposes representation');
      add(self(n,cap),f);
    } else {
      assert(kind===(api?'export':'define') && (!api || rest.length===1) && word(rest[0])==='{',
        at(f)+' expected a method signature');
      add(self(n,lower),f);
    }
  }
  return table;
}

// Lowercase qualified names denote methods, never binding occurrences.
// Capitalized names are checked by the core as type or constructor names.
function bindings(form,implementation=false) {
  const check = (term,top=false) => {
    for (const [i,x] of term.entries()) {
      if (array(x)) check(x);
      else if (!literals(x) && /\.[a-z]/.test(x)) {
        assert(i===0 || (top && implementation && i===1 && ['define','export'].includes(form[0])),
          at(term)+' qualified method cannot be bound or passed as a value');
      }
    }
  };
  check(form,true);
}

function library(api,body) {
  const [header,...spec] = api.forms, [impl,...defs] = body.forms;
  const name = header[1];
  assert(cap.test(name) && name!=='Self','invalid module name');
  assert.deepEqual(header,['interface',name,'$A']);
  assert.deepEqual(impl,['implementation',name,'$A'],'incompatible module header');
  const exported = declarations(spec,true), local = declarations(defs,false);
  const poly = new Set();
  for (const f of spec) {
    const [kind,id,sig] = f, actual = local.get(id.slice(5));
    assert(actual,at(f)+' missing '+id);
    if (kind==='opaque') {
      assert(actual[0]==='datatype' && actual[1]===id,'expected private datatype '+id);
    } else if (kind==='datatype') {
      assert.deepEqual(actual,f,'incompatible datatype '+id);
    } else {
      assert.deepEqual(actual.slice(0,3),['define',id,sig],'incompatible signature '+id);
      if (has(sig,'$e')) {
        const t = sig[1]?.[1];
        assert.deepEqual(sig,['{',['Tuple',t,['$A','-->','Unit','!','$e']],'-->','Unit'],
          'effect variable must belong to a traversal callback');
        poly.add(id.slice(5));
      }
    }
  }
  for (const [fs,env] of [[spec,exported],[defs,local]]) {
    for (const f of fs) {
      bindings(f,true);
      for (const s of f.flat(Infinity)) {
        if (literals(s)) continue;
        if (s.includes('.')) assert(s.startsWith('Self.') && env.has(s.slice(5)),at(f)+' private or unknown '+s);
        if (s.startsWith('$')) assert(s==='$A'||s==='$e',at(f)+' unbound '+s);
      }
      if (has(f,'$e')) assert(poly.has(f[1].slice(5)) && !has(f.slice(3),'$e'),'unexpected effect variable');
    }
  }
  return {name,spec,defs,exported,local,poly,api:api.sha,body:body.sha};
}

function instance(lib,alias,type) {
  const id = hash([lib.name,lib.api,lib.body,alias,type]);
  const names = new Map();
  for (const n of lib.local.keys())
    names.set(n,(cap.test(n)?'Zfen':'zfen')+id.slice(0,12)+'_'+n);
  return {alias,type,id,names,uses:[],effects:new Map()};
}

function specialize(inst,n,es) {
  const key = hash([inst.id,n,es]);
  const name = inst.names.get(n)+'_'+key.slice(0,10);
  inst.effects.set(key,{key,n,name,es});
  return name;
}

function materialize(dir,lib,instances) {
  const jobs = [], meta = [];
  for (const inst of instances) {
    for (const f of lib.defs) {
      const n = f[1].slice(5);
      const variants = lib.poly.has(n) ? [...inst.effects.values()].filter(v=>v.n===n)
                                       : [{name:inst.names.get(n),es:[]}];
      for (const v of variants) {
        const env = new Map(inst.names);
        env.set('$A',inst.type);
        env.set(n,v.name);
        jobs.push([f,[...env],v.es]);
        meta.push({source:at(f),id:v.name,effects:v.es,kind:f[0]});
      }
    }
  }
  assert(jobs.length<=48,'UNKNOWN expanded declaration limit');
  const forms = request(dir,'expand',jobs);
  return {forms,meta};
}

function confirm(artifact,meta) {
  for (const {id,effects,kind,source} of meta) {
    if (kind!=='define') continue;
    const fn = artifact.functions.find(f=>f.name===id);
    assert(fn,source+' missing method');
    assert.deepEqual(fn.effects,effects,source+' implementation effect differs from public contract');
  }
}

// Type-check without any client. A non-serializable abstract parameter also
// prevents library code from inspecting, emitting or constructing its elements.
function separate(dir,lib) {
  const inst = instance(lib,'Abstract','ZfenAbstract');
  for (const n of lib.poly) for (const es of [[],['Emit']]) specialize(inst,n,es);
  const {forms,meta} = materialize(dir,lib,[inst]);
  const result = checked(dir,[['datatype','ZfenAbstract',['ZfenSeal',['Unit','-->','Unit']]],
    ...forms,['define','main',['{','I64','-->','I64'],'i','->','i']]);
  confirm(result.artifact,meta);
  return result.claim;
}

function imports(lib,client) {
  const instances = new Map(), forms = [];
  for (const f of client.forms) {
    assert(array(f),at(f)+' expected form');
    if (f[0]==='use') {
      const [,alias,name,type] = f;
      assert(f.length===4 && name===lib.name && cap.test(alias) && alias!=='Self' && !instances.has(alias),
        at(f)+' invalid or repeated module instance');
      assert(![type].flat(Infinity).some(s=>s.includes('.')||s.startsWith('$')),
        at(f)+' only closed, non-growing type arguments are supported');
      instances.set(alias,instance(lib,alias,type));
    } else {
      assert(['define','datatype','effect'].includes(f[0]) && typeof f[1]==='string' && !f[1].includes('.'),
        at(f)+' expected an unqualified client declaration');
      bindings(f);
      forms.push(f);
    }
  }
  return {instances,forms};
}

function lookup(lib,instances,x,loc) {
  const [alias,n,...tail] = x.split('.');
  const inst = instances.get(alias);
  assert(inst && !tail.length && lib.exported.has(n),loc+' private or unknown '+x);
  return [inst,n];
}

// The inference program exists only inside the elaborator. Sealed types
// contain a function field to prohibit structural comparison, serialization
// and use as entry results. The signatures have unreachable recursive bodies.
function abstractForms(dir,lib,instances) {
  const jobs = [];
  for (const inst of instances) {
    const env = [...inst.names,['$A',inst.type]];
    for (const f of lib.spec) {
      const [kind,x,sig] = f, n = x.slice(5);
      if (lib.poly.has(n)) continue;
      const form = kind==='opaque' ? ['datatype',x,['ZfenHidden'+hash([inst.id,x]).slice(0,14),['Unit','-->','Unit']]]
        : kind==='export' ? ['define',x,sig,'x','->',[x,'x']] : f;
      jobs.push([form,env,[]]);
    }
  }
  return request(dir,'expand',jobs);
}

function clientForms(lib,{forms,instances},sites,probe) {
  let count = 0;
  const active = new Set();
  function visit(x,loc) {
    if (!array(x)) {
      if (literals(x)||!x.includes('.')) return x;
      const [inst,n] = lookup(lib,instances,x,loc);
      assert(!lib.poly.has(n),loc+' traversal requires a direct call');
      active.add(inst);
      if (probe) inst.uses.push([n,loc]);
      return inst.names.get(n);
    }
    loc=at(x);
    const head=x[0];
    if (typeof head==='string' && head.includes('.') && !literals(head)) {
      const [inst,n] = lookup(lib,instances,head,loc);
      if (lib.poly.has(n)) {
        assert(x.length===3 && word(x[2])==='lambda',loc+' traversal needs an inline lambda');
        active.add(inst);
        const i = count++, marker = 'zfenProbe'+i;
        if (probe) {
          sites.push({inst,n,marker,loc,callback:at(x[2])});
          inst.uses.push([n,loc]);
        }
        const q = visit(x[1],loc), cb = visit(x[2],loc);
        if (probe) return ['do',q,[cb,[marker,'unit']]];
        // Bind the unannotated lambda after evaluating the queue. Its exact
        // inferred arrow must match the specialized method during core replay.
        return ['let','zfenQ'+i,q,'zfenCb'+i,cb,[sites[i].name,'zfenQ'+i,'zfenCb'+i]];
      }
    }
    return x.map(y=>visit(y,loc));
  }
  const result = forms.map(f=>visit(f,at(f)));
  return {result,active:[...active]};
}

function walk(x,fn) {
  if (!array(x)) return;
  fn(x);
  for (const child of x) walk(child,fn);
}

function infer(dir,lib,client) {
  const sites = [], {result,active} = clientForms(lib,client,sites,true);
  assert(active.length,'client does not use a module');
  assert(active.length<=8 && sites.length<=16,'UNKNOWN expected 1..8 used instances and at most 16 traversals');
  const probe = [...abstractForms(dir,lib,active),
    ...sites.map(({marker,inst})=>['define',marker,['{','Unit','-->',inst.type],'x','->',[marker,'x']]),...result];
  const file = join(dir,'probe.fen');
  writeFileSync(file,code(probe));
  const artifact = request(dir,'infer',[file]);
  for (const s of sites) {
    const matches=[];
    for (const f of artifact.functions) walk(f.body,x=>{
      if (x[0]==='apply' && x[2][0]==='lambda' && x[3][0]==='call' && x[3][2]===s.marker)
        matches.push(x[2]);
    });
    assert.equal(matches.length,1,s.loc+' unresolved callback');
    const [,,,param,output,es] = matches[0];
    assert.equal(output,'Unit',s.callback+' traversal must return Unit');
    s.es=es;
    s.param=param;
    s.name=specialize(s.inst,s.n,es);
  }
  return {sites,active,probe:hash(artifact),client:clientForms(lib,client,sites,false).result};
}

function elaborate(dir,paths) {
  const lib = library(...sources(dir,paths.slice(0,2),['interface','implementation']));
  const separateClaim = separate(dir,lib);
  const [client] = sources(dir,paths.slice(2),['client']);
  const {sites,active,probe,client:forms} = infer(dir,lib,imports(lib,client));
  const {forms:defs,meta} = materialize(dir,lib,active);
  const result = checked(dir,[...defs,...forms]);
  // Positions in the flat program are deterministic, one definition per line.
  const origins = [...meta.map(m=>m.source),...client.forms.filter(f=>f[0]!=='use').map(at)];
  assert.equal(origins.length,result.source.trimEnd().split('\n').length);
  confirm(result.artifact,meta);
  const methods = result.artifact.functions.map(f=>[f.name,f.effects]);
  const rules = new Map();
  walk(result.proof,x=>{
    if (x[0]==='T-Apply'||x[0]==='T-Handle') rules.set(x[0],(rules.get(x[0])??0)+1);
  });
  const record = {format:'fenrir-module/1',interface:lib.api,implementation:lib.body,client:client.sha,
    elaborator:identity(['frontend/modules.shen','frontend/modules.mjs','frontend/reader.shen','frontend/elaborate.shen']),
    independent_module:separateClaim,abstract_client:probe,
    instances:active.map(({alias,type,id,names,uses,effects})=>({alias,type,id,names:[...names],uses,variants:[...effects.values()]})),
    definitions:meta,origins,substitutions:sites.map(({n,inst,es,loc,callback,name,param})=>({
      method:inst.alias+'.'+n,at:loc,callback,parameter:param,effects:es,target:name})),
    functions:methods,rules:[...rules].map(([k,v])=>[k,String(v)]),nodes:result.nodes,
    solution_sha256:digest(result.source),claim:result.claim,proof_sha256:hash(result.proof)};
  return {record,source:result.source};
}

function main(dir) {
  const {positionals,values:v} = parseArgs({allowPositionals:true,options:{
    output:{type:'string',short:'o'},replay:{type:'string'}}});
  assert(positionals.length===3 && !!v.output!==!!v.replay,
    'use elaborate INTERFACE IMPLEMENTATION CLIENT (-o DIR | --replay DIR)');
  const {record,source} = elaborate(dir,positionals.map(p=>resolve(p)));
  const out = resolve(v.output??v.replay);
  if (v.replay) {
    assert(readFileSync(join(out,'module.json')).equals(bytes(record)),'changed elaboration, source or checker');
    assert(readFileSync(join(out,'solution.fen')).equals(Buffer.from(source)),'changed generated source');
  } else {
    mkdirSync(out);
    writeFileSync(join(out,'module.json'),bytes(record));
    writeFileSync(join(out,'solution.fen'),source);
  }
  console.log('CHECKED',record.nodes,'nodes',record.claim.artifact_sha256);
  for (const s of record.substitutions) console.log(s.at,s.method,'e = {'+s.effects.join(', ')+'}',s.target);
}

try { scratch(main); }
catch (e) {
  const unknown = e.code==='ETIMEDOUT'||/\bUNKNOWN\b/.test(e.message)||/node limit|at most \d+ (functions|datatypes)|exceeds.*limit/i.test(e.message);
  console.error(unknown?'UNKNOWN':'Module rejected',e.message.slice(-1300));
  process.exitCode=unknown?4:1;
}
