import {parseArgs} from 'node:util';
import {join} from 'node:path';
import {readFileSync,writeFileSync,copyFileSync,mkdirSync,statSync} from 'node:fs';
import {root,scratch,derive,forInteger,recheck,native,bytes,read,validateFuel,run,model,shen,taskSchema,identity,digest} from './evidence.mjs';
import {visible,observed,compare} from './observations.mjs';

const verb=process.argv[2],fenrir=join(root,'bin/fenrir');
function limit(s,max){
  if(!/^[1-9]\d*$/.test(s)||Number(s)>max)throw Error('expected 1..'+max);
  return s;
}
function enumerate(dir,bundle,bounds){
  const {artifact,claim:{input,profile}}=bundle;
  if(!['TC0-A','TC1-H1','TC1-H2','TC1-C1','TC1-T1'].includes(artifact.slice))throw Error('standalone task or pure/handler program required');
  if(input?.[0]!=='int')throw Error('I64 input required');
  const fuel=Number(bounds.fuel);
  validateFuel(fuel);
  limit(bounds.paths,256);
  limit(bounds.budget,50000);
  let paths,report;
  if(taskSchema(artifact)){
    writeFileSync(join(dir,'bounds.json'),bytes({...bounds,integer:input[1]}));
    shen('explore',dir,profile);
    ({paths,...report}=read(join(dir,'exploration.json')));
  }else{
    const t=model(dir,artifact,input,profile,Math.min(fuel,Number(bounds.budget)));
    const complete=t.execution==='Completed';
    paths=complete?[{...t,choices:[],events:t.steps.flatMap(s=>s.events)}]:[];
    report={complete,forks:'0',cutoffs:complete?'0':'1',transitions:String(t.steps.length)};
  }
  const unique=new Map(),coverage={};
  const cover=(key,path)=>{
    coverage[key]??={paths:'0',choices:path.choices};
    coverage[key].paths=String(Number(coverage[key].paths)+1);
  };
  for(const path of paths){
    const observation=visible(path,taskSchema(artifact)),key=JSON.stringify(observation);
    const es=path.events;
    if(new Set(es.filter(e=>e.kind==='Channel').map(e=>e.channel)).size>=2&&es.some(e=>e.kind==='Received'))
      cover('two_channel_receive',path);
    if(es.some((e,i)=>e.kind==='ReceiveRemoved'&&
      es.slice(0,i).some(w=>w.kind==='ReceiveWait'&&w.task===e.task&&w.channel===e.channel)&&
      es.slice(i+1).some(x=>x.kind==='ScopeExit'&&x.outcome[0]==='Abandoned')))
      cover('receive_removed_before_abandon',path);
    if(!unique.has(key))unique.set(key,{observation,choices:path.choices,events:path.events});
  }
  return {format:'fenrir-exploration/1',artifact_sha256:bundle.claim.artifact_sha256,input,profile,bounds,
    model_sha256:identity(['models/tc0/i64.shen','models/tc0/pure-call-machine.shen','models/tc1/handler-machine.shen',
      'models/tc1/task-machine.shen','harness/common.shen','harness/tc1-task-common.shen','frontend/explore.shen','frontend/trace.shen','frontend/observations.mjs']),
    coverage,policy:taskSchema(artifact)?'production':'deterministic',...report,completed_paths:String(paths.length),
    witnesses:[...unique.values()]};
}
function report(exploration){
  console.log(exploration.complete?'COMPLETE':'UNKNOWN',exploration.policy,'bounds',JSON.stringify(exploration.bounds),
    'transitions',exploration.transitions,'forks',exploration.forks,'completed',exploration.completed_paths,'cutoffs',exploration.cutoffs);
  console.log('coverage',JSON.stringify(exploration.coverage));
  for(const {choices,observation} of exploration.witnesses)console.log(JSON.stringify({observation,choices}));
}
function finish(verdict){
  console.log(JSON.stringify(verdict));
  process.exitCode=({MATCH:0,DIVERGENCE:1,UNKNOWN:4})[verdict.verdict];
}
function replay(dir,folder,image){
  const {bundle,exploration,verdict,receipt_sha256}=read(join(folder,'comparison.json'));
  recheck(dir,bundle,true);
  const rerun=enumerate(dir,bundle,exploration.bounds);
  if(!bytes(rerun).equals(bytes(exploration)))throw Error('model replay changed');
  const receipt=join(folder,'receipt.json');
  if(statSync(receipt).size>2097152)throw Error('receipt size limit');
  const raw=readFileSync(receipt);
  if(digest(raw)!==receipt_sha256)throw Error('receipt identity changed');
  const data=JSON.parse(raw);
  if(data.input!==bundle.claim.input[1])throw Error('receipt input changed');
  const snapshot=join(dir,'receipt.json');
  writeFileSync(snapshot,raw);
  run(fenrir,['replay',image,snapshot]);
  const fresh=compare(rerun,observed(data));
  if(!bytes(fresh).equals(bytes(verdict)))throw Error('comparison changed');
  console.log('Reproduced model and native observations');
  finish(fresh);
}
function main(dir){
  const options=Object.fromEntries(['profile','input','target','fuel','paths','budget','image','schedule','replay'].map(k=>[k,{type:'string'}]));
  options.output={type:'string',short:'o'};
  const {positionals,values:v}=parseArgs({args:process.argv.slice(3),options,allowPositionals:true,allowNegative:true});
  if(v.replay){
    if(verb!=='compare'||!v.image||positionals.length||Object.keys(v).length!==2)throw Error('use compare --replay DIR --image IMAGE');
    return replay(dir,v.replay,v.image);
  }
  if(positionals.length!==1)throw Error('one source required');
  const src=positionals[0],profile=v.profile??native;
  if(verb==='compare'&&(profile!==native||!['macos-arm64','solo5-arm64-spt'].includes(v.target)))throw Error('native profile and --target required');
  if(verb==='explore'&&(v.target||v.schedule||v.image))throw Error('target, schedule and image apply to compare');
  const bounds={fuel:limit(v.fuel??'1000',10000),paths:limit(v.paths??'128',256),budget:limit(v.budget??'20000',50000)};
  const bundle=forInteger(derive(dir,src,profile),v.input??'0');
  recheck(dir,bundle,true);
  const exploration=enumerate(dir,bundle,bounds);
  report(exploration);
  if(verb==='explore'){
    if(v.output)writeFileSync(v.output,bytes({bundle,exploration}),{flag:'wx'});
    if(!exploration.complete)process.exitCode=4;
    return;
  }
  const image=v.image??join(dir,'program');
  if(!v.image){
    const built=run(fenrir,['build','--target',v.target,src,'-o',image],{...process.env,FENRIR_REQUIRE_SHEN_TYPING:'1'});
    if(!built.includes('artifact sha256 '+bundle.claim.artifact_sha256))throw Error('build artifact mismatch');
  }
  const scheduled=taskSchema(bundle.artifact);
  if(v.schedule&&!scheduled)throw Error('dispatch schedule requires a task image');
  const receipt=join(dir,'receipt.json');
  run(fenrir,[scheduled?'record-schedule':'record',v.target,image,bundle.claim.input[1],receipt,...(v.schedule?[v.schedule]:[])]);
  const raw=readFileSync(receipt),actual=observed(JSON.parse(raw));
  const verdict=compare(exploration,actual);
  if(v.output){
    const record={bundle,exploration,verdict,receipt_sha256:digest(raw),candidate:v.image?'external':process.env.FENRIR_MEMORY??'rc'};
    const data=bytes(record);
    mkdirSync(v.output);
    writeFileSync(join(v.output,'comparison.json'),data);
    writeFileSync(join(v.output,'receipt.json'),raw);
    if(!v.image)copyFileSync(image,join(v.output,'image'));
  }
  finish(verdict);
}
try{scratch(main);}catch(e){console.error('Comparison unavailable:',e.message);process.exitCode=2;}
