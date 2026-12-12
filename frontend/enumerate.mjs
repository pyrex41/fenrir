import {join} from 'node:path';
import {writeFileSync} from 'node:fs';
import {bytes,read,validateFuel,model,shen,taskSchema,identity} from './evidence.mjs';
import {visible} from './observations.mjs';

export function limit(s,max){
  if(!/^[1-9]\d*$/.test(s)||Number(s)>max)throw Error('expected 1..'+max);
  return s;
}
export function enumerate(dir,bundle,bounds){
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
