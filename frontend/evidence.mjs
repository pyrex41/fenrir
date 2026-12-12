// Transport for checked derivations and independent model records.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,statSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {decode,encode} from '../tools/tc0/canonical.mjs';
import {validateFrontendArtifact,validatePureCallArtifact} from '../tools/tc0/pure-call-artifact.mjs';
import {NATIVE_PROFILE,nativeLimits,profileBytes} from '../tools/tc1/native-profile.mjs';
import {scheduleFor} from '../tools/tc1/task-schedule.mjs';

export const root=resolve(import.meta.dirname,'..');
export const native=NATIVE_PROFILE;
const jit=process.env.FENRIR_SHEN_JIT;
const bounds={maxBytes:48*1024*1024,maxDepth:270,maxValues:2000000};
export const digest=b=>createHash('sha256').update(b).digest('hex');
export const identity=files=>digest(encode(files.map(f=>digest(readFileSync(join(root,f))))));
export const bytes=data=>encode(data,bounds);
export function read(path){
  if(statSync(path).size>bounds.maxBytes)throw Error('evidence size limit');
  return decode(readFileSync(path),bounds);
}
export function scratch(fn){
  const dir=mkdtempSync(join(tmpdir(),'fenrir-evidence-'));
  try{return fn(dir);}finally{rmSync(dir,{force:true,recursive:true});}
}
export function run(cmd,args,env=process.env){
  const r=spawnSync(cmd,args,{encoding:'utf8',input:'',timeout:120000,maxBuffer:4194304,env});
  if(r.error)throw r.error;
  if(r.status!==0)throw Error((r.stderr||r.stdout||String(r.signal)).trim().slice(-900));
  return r.stdout.trim();
}
export function shen(name,dir,profile){
  return run(join(jit,'bin/shen-jit'),['script',join(root,'frontend',name+'.shen'),join(jit,'lib'),root,dir,profile]);
}
export function profileLimits(profile){
  if(profile===native)return {maxNodes:nativeLimits.max_nodes};
  if(profile==='portable')return {maxNodes:200};
  throw Error('unknown profile '+profile);
}
export const taskSchema=a=>['TC1-C1','TC1-T1'].includes(a.slice);
export function validateFuel(fuel){
  if(!Number.isSafeInteger(fuel)||fuel<1||fuel>10000)throw Error('fuel must be 1..10000');
}
export function model(dir,artifact,input,profile,fuel,choices=[]){
  validateFuel(fuel);
  if(input?.[0]!=='int')throw Error('standalone model requires an I64 input');
  if(!Array.isArray(choices)||choices.length>fuel||choices.some(c=>typeof c!=='string'||!/^(0|[1-9][0-9]{0,19})$/.test(c)))
    throw Error('invalid schedule');
  if(!taskSchema(artifact)&&choices.length)throw Error('schedule requires C1 or T1');
  writeFileSync(join(dir,'artifact.json'),encode(artifact));
  writeFileSync(join(dir,'trace-input.json'),encode({choices,integer:input[1],fuel:String(fuel)}));
  shen('trace',dir,profile);
  const trace=read(join(dir,'trace.json'));
  if(!['Completed','Deadlock','BudgetExhausted'].includes(trace.execution))throw Error(trace.execution+' at step '+trace.steps.length);
  if(taskSchema(artifact)&&trace.steps.length!==choices.length)throw Error('unused schedule suffix');
  return trace;
}
function binding(artifact,input,profile){
  const b={format:'fenrir-derivation/1',rules:'TC1-TYPING/2',profile,
    profile_sha256:profile===native?digest(profileBytes):digest(encode({max_nodes:'200'})),
    checker_sha256:identity(['typing/structure.shen','typing/checker.shen','harness/common.shen']),
    artifact_sha256:digest(encode(artifact)),input};
  return {...b,claim_sha256:digest(encode(b))};
}
export function derive(dir,source,profile){
  const limits=profileLimits(profile);
  const file=join(dir,'artifact.json'),proof=join(dir,'proof.json');
  run('sh',[join(root,'frontend/fenrir.sh'),'emit-proof',source,file,proof],
    {...process.env,FENRIR_NATIVE_BUILD:profile===native?'1':'0'});
  const raw=readFileSync(file),{artifact,input}=validateFrontendArtifact(raw,limits);
  assert.ok(encode(artifact).equals(raw),'artifact is not canonical');
  return {claim:binding(artifact,input,profile),artifact,proof:read(proof)};
}
export function forInteger(bundle,integer){
  const {artifact,claim:{profile}}=bundle;
  const {input}=validatePureCallArtifact(encode(artifact),['int',integer],profileLimits(profile));
  if(input?.[0]!=='int')throw Error('expected standalone I64 entry');
  const [rule,[tag,a],ps]=bundle.proof;
  return {artifact,claim:binding(artifact,input,profile),proof:[rule,[tag,a,input],ps]};
}
export function recheck(dir,{claim,artifact,proof},integer=false){
  const {profile}=claim;
  const raw=encode(artifact);
  const {input}=integer?validatePureCallArtifact(raw,claim.input,profileLimits(profile))
                       :validateFrontendArtifact(raw,profileLimits(profile));
  assert.ok(bytes(claim).equals(bytes(binding(artifact,input,profile))),'stale checker, profile, artifact or input');
  writeFileSync(join(dir,'input.json'),encode(input));
  writeFileSync(join(dir,'artifact.json'),raw);
  writeFileSync(join(dir,'proof.json'),bytes(proof));
  let result;
  try{result=shen('recheck',dir,profile);}
  catch(e){throw Error('derivation replay failed: '+e.message.slice(-200));}
  if(!result.endsWith('checked'))throw Error('checker did not finish');
}
export function execution(dir,{artifact,claim:{input,profile}},fuel){
  validateFuel(fuel);
  if(!taskSchema(artifact))return null;
  const choices=scheduleFor(artifact,input,{name:'fifo',policy:'fifo',profile},fuel).choices;
  const trace=model(dir,artifact,input,profile,fuel,choices);
  if(!trace.production)throw Error('FIFO witness violates production scheduling');
  return {policy:'fifo',fuel:String(fuel),choices,trace,
    model_sha256:identity(['models/tc0/i64.shen','models/tc0/pure-call-machine.shen','models/tc1/handler-machine.shen',
      'models/tc1/task-machine.shen','harness/tc1-task-common.shen','frontend/trace.shen'])};
}
