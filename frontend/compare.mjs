import {parseArgs} from 'node:util';
import {join} from 'node:path';
import {readFileSync,writeFileSync,copyFileSync,mkdirSync,statSync} from 'node:fs';
import {root,scratch,derive,forInteger,recheck,native,bytes,read,run,taskSchema,digest} from './evidence.mjs';
import {enumerate,limit} from './enumerate.mjs';
import {observed,compare} from './observations.mjs';

const verb=process.argv[2],fenrir=join(root,'bin/fenrir');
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
