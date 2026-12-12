// A deliberately closed RC fragment. Reconstruct the linear resources of
// each arm from the original validated artifact. Perceus supplies only a
// candidate pairing. No liveness or uniqueness facts are trusted from it.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,mkdirSync,writeFileSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {fileURLToPath} from 'node:url';
import {decode} from '../tc0/canonical.mjs';
import {validateFrontendArtifact} from '../tc0/pure-call-artifact.mjs';
import {nativeProfile,profileBytes} from '../tc1/native-profile.mjs';

const sha=x=>createHash('sha256').update(x).digest('hex');
function check(ok,msg) { if (!ok) throw Error(msg); }
const pointer=t=>Array.isArray(t)&&t[0]==='Data';
function schema(a,t,name) {
  check(pointer(t),'expected a data argument');
  const d=a.datatypes.find(d=>d.name===t[1]);
  check(d?.constructors.length===1&&d.constructors[0].name===name,'expected a single variant');
  const types=d.constructors[0].fields;
  check(types.length>0&&types.length<=2&&types.every(t=>pointer(t)||['I64','Bool'].includes(t)),
        'unsupported layout');
  return {types,mask:types.reduce((m,t,i)=>pointer(t)?m|(1<<i):m,0)};
}

function ledger(a,f,ir,code,target) {
  check(!f.effects.length&&f.body[0]==='match','expected a pure match');
  const owned=new Map([[f.parameter_id,f.argument_type]]);
  const live=new Map(), registers=new Map(), arms=[], fills=[], traps=[];
  const split=target==='macos-arm64'?'_fen_split_reuse':'fen_split_reuse';
  const unwind='Lunwind'+f.id;
  const [body,drops,...extra]=code.split('\n'+unwind+':\n');
  check(drops&&!extra.length,'missing unwind');
  let cursor=0;
  function locate(fragment,why) {
    const pos=body.indexOf('\n'+fragment+'\n',cursor);
    check(pos>=0,why);
    cursor=pos+1+fragment.length;
  }
  function resource(key,reg) {
    check(/^x2[4-8]$/.test(reg)&&![...live.values()].includes(reg),'aliased resource register');
    check(!registers.has(key),'duplicate resource');
    registers.set(key,reg);
    live.set(key,reg);
  }
  function trap(id,reason) {
    locate('bl Lreport'+id+'\nb '+unwind,'missing trap edge '+id);
    traps.push({id,reason,drop:[...live.keys()]});
  }
  function arm(e,r) {
    const [,id,v,[name,vars,b]]=e;
    const [tag,node,consumed,subject,[ctor,vs,next,mode,token]]=r;
    check(e.length===4&&v[0]==='var'&&r.length===5&&r[4].length===5&&tag==='match-rc'&&
          id===node&&consumed==='true'&&name===ctor&&mode==='reuse'&&token==='__tok'+id+'_'+name,
          'changed match or ownership policy');
    assert.deepEqual(v,subject);
    assert.deepEqual(vars,vs);
    const key=v[2], {types,mask}=schema(a,owned.get(key),name);
    const label=body.slice(cursor).match(new RegExp('\\nLmatch'+id+'x[0-9]+:\\nmov x2, (x2[4-8])\\n'));
    check(label,'missing match or owned input');
    const reg=label[1];
    if (arms.length) check(live.get(key)===reg,'wrong child subject');
    else check(key===f.parameter_id&&body.includes('\nmov '+reg+', x0\n'),'wrong argument');
    owned.delete(key);
    live.delete(key);
    locate(label[0].slice(1,-1),'match order');
    const fields=[];
    types.forEach((t,i)=>{
      if (!pointer(t)) return;
      const field=vars[i];
      check(!owned.has(field),'binder collision');
      owned.set(field,t);
      const load='\nldr x0, [x2, #'+(8+i*8)+']\nmov ';
      const at=body.indexOf(load,cursor);
      check(at>=0,'missing pointer load');
      const dest=body.slice(at+load.length).split(',')[0];
      resource(field,dest);
      check(dest!==reg,'child overwrites parent');
      locate(load.slice(1)+dest+', x0','field order');
      fields.push({field,slot:i,unique:'move',shared:'dup',static:'immortal'});
    });
    locate(['mov x0, '+reg,'mov '+reg+', xzr','ldr w2, [x0, #0]','cmp w2, #1',
      'b.ne 8f','strb wzr, [x0, #6]','b 9f','8:','cbz w2, 7f','mov x1, #'+mask,
      'bl '+split,'b 9f','7:','mov x0, #0','9:'].join('\n'),'missing independent rc==1 guard '+id);
    const save=body.slice(cursor).match(/^\nmov (x2[4-8]), x0\n/);
    check(save,'unrooted token');
    resource(token,save[1]);
    arms.push({id,subject:key,token,register:save[1],guard:'own rc == 1',mask,fields,
      unique:'clear mask and retain hollow cell',shared:'release subject and return null',static:'null'});
    if(b[0]==='match') arm(b,next);
    else rebuild(b,next);
  }

  function rebuild(e,r) {
    const [kind,id,...args]=e;
    if(kind==='construct') {
      const [type,name,...children]=args;
      const [op,node,token,t,n,...rs]=r;
      check(op==='construct-reuse'&&id===node&&type===t&&name===n&&children.length===rs.length,
            'changed constructor');
      const {mask}=schema(a,['Data',type],name);
      children.forEach((x,i)=>rebuild(x,rs[i]));
      const reg=live.get(token);
      check(arms.some(a=>a.token===token)&&reg,'token consumed twice or absent');
      locate('mov x4, '+reg+'\nmov '+reg+', xzr\ncbnz x4, Lreuse'+id,'wrong token or missing fallback');
      live.delete(token);
      locate('add x5, x0, #24','wrong size class');
      trap(id,'allocation on null token');
      locate('Lreuse'+id+':\nmov x0, x4','wrong reuse edge');
      locate('mov w2, #'+mask+'\nstrb w2, [x0, #6]\nLfill'+id+':','wrong output pointer mask');
      children.forEach((x,i)=>{
        if (!(mask&(1<<i))) return;
        const source=x[0]==='var'?x[2]:'result'+x[1];
        const from=live.get(source);
        check(from,'field absent or used twice');
        locate('mov x2, '+from+'\nmov '+from+', xzr\nstr x2, [x0, #'+(8+8*i)+']','field transfer');
        live.delete(source);
        owned.delete(source);
      });
      if (e!==outer) {
        const save=body.slice(cursor).match(/\nmov (x2[4-8]), x0\n/);
        check(save,'unrooted intermediate result');
        resource('result'+id,save[1]);
      }
      fills.push({id,token,mask});
    } else {
      assert.deepEqual(e,r);
      if(kind==='prim'&&['add','not','lt'].includes(args[0])) {
        for(const a of args.slice(1)) {
          check(['var','int','bool'].includes(a[0])&&!owned.has(a[2]),'expected scalar operand');
        }
        if(args[0]==='add') trap(id,'overflow');
      } else check(['var','int','bool'].includes(kind),'unsupported expression');
    }
  }
  let outer=f.body;
  while(outer[0]==='match') outer=outer[3][2];
  check(outer[0]==='construct','no reconstruction');
  arm(f.body,ir);
  check(!owned.size&&!live.size&&arms.length===fills.length,'normal exit leaves resources');
  check(body.split('\nbl '+split+'\n').length===arms.length+1&&
        (body.match(/\ncbnz x4, Lreuse/g)??[]).length===fills.length,'extra pairing');
  for(const reg of new Set(registers.values())) {
    const drop=['mov x0, '+reg,'mov '+reg+', xzr','cbz x0, 9f','ldr w2, [x0, #0]',
      'cbz w2, 9f','subs w2, w2, #1','str w2, [x0, #0]'].join('\n');
    check(drops.split('\n'+drop+'\n').length===2,'missing or duplicate trap drop '+reg);
  }
  return {name:f.name,id:f.id,arms,fills,traps,normal:'return owned result',registers:Object.fromEntries(registers)};
}

export function validate(raw,ordinary,candidate,plans,target) {
  check(nativeProfile.targets.includes(target),'unknown target');
  const {artifact:a}=validateFrontendArtifact(raw,{maxNodes:nativeProfile.limits.max_nodes});
  const jobs=decode(plans);
  check(jobs.length>0,'no reusable function');
  const ids=new Set();
  function blocks(bytes) {
    const text=new TextDecoder('utf8',{fatal:true}).decode(bytes);
    return text.split(/(?=^Lfn\d+:$)/m);
  }
  const before=blocks(ordinary), after=blocks(candidate);
  check(before.length===after.length,'changed function layout');
  const functions=jobs.map(([id,ir])=>{
    const f=a.functions.find(f=>f.id===id);
    check(f&&!ids.has(id),'unknown or duplicate function');
    ids.add(id);
    const i=before.findIndex(code=>code.startsWith('Lfn'+id+':\n'));
    check(i>0&&i<before.length-1&&after[i].startsWith('Lfn'+id+':\n'),'function boundary');
    const record=ledger(a,f,ir,after[i],target);
    after[i]=before[i];
    return record;
  });
  assert.deepEqual(after,before,'change outside selected functions');
  return {format:'fenrir-reuse-v1',profile:nativeProfile.id,profile_sha256:sha(profileBytes),target,memory:'rc',
    checker:sha(readFileSync(fileURLToPath(import.meta.url))),artifact:sha(raw),proposal:sha(plans),
    ordinary:sha(ordinary),selected:sha(candidate),functions};
}

const names=['artifact.json','ordinary.s','candidate.s','proposal.json'];
function main([command,...args]) {
  if(command==='replay') {
    const [dir]=args;
    const read=name=>readFileSync(join(dir,name));
    const saved=JSON.parse(read('decision.json'));
    const record=validate(...names.map(read),saved.target);
    assert.deepEqual(saved,record,'different reuse decision');
    console.log('Verified '+record.functions.map(f=>f.name).join(', '));
    return;
  }
  check(command==='select','expected select or replay');
  const [raw,ordinary,candidate,plans,out,target,mode,dir]=args;
  check(['required','checked'].includes(mode),'expected checked or required');
  const inputs=[raw,ordinary,candidate,plans].map(p=>readFileSync(p));
  const start=performance.now();
  let record;
  try {
    record=validate(...inputs,target);
  } catch(err) {
    console.error('reuse refused: '+err.message.slice(0,240));
    if(mode==='required') throw Error('required constructor reuse refused');
    writeFileSync(out,inputs[1]);
    return;
  }
  const elapsed=performance.now()-start;
  if(dir) {
    mkdirSync(dir);
    names.forEach((name,i)=>writeFileSync(join(dir,name),inputs[i]));
    writeFileSync(join(dir,'decision.json'),JSON.stringify(record,null,2)+'\n');
    writeFileSync(join(dir,'time.json'),JSON.stringify({check_ms:elapsed})+'\n');
  }
  writeFileSync(out,inputs[2]);
  console.error('reuse checked '+record.functions.map(f=>f.name).join(', '));
}
if(resolve(process.argv[1]??'')===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
