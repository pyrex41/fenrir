import assert from 'node:assert/strict';
import {parseArgs} from 'node:util';
import {join} from 'node:path';
import {statSync,readFileSync,writeFileSync} from 'node:fs';
import {scratch,derive,recheck,shen,native,identity,digest,read,bytes} from './evidence.mjs';
import {obligations,checkStep} from '../typing/protocol.mjs';

function explainFailed(step) {
  const {before:b,at,op,capacity,query} = step;
  const why = Number(b.used) >= Number(capacity) && step.from !== null &&
    step.after.used !== b.used ? 'requires a free slot, '+b.used+' < '+capacity+' is false'
      : 'unproved '+JSON.stringify(query[1])+' with '+JSON.stringify(query[0]);
  return at+' '+op+' on builder #'+b.id+' '+why+'. Occupancy '+b.used+
    ' established at '+b.previous+'. Capacity '+capacity+'.';
}

function main(dir) {
  const {positionals,values:v} = parseArgs({allowPositionals:true,options:{
    output:{type:'string',short:'o'},replay:{type:'string'},inferences:{type:'string'}}});
  assert(positionals.length===2 && (!v.replay || Object.keys(v).length===1),
    'use protocol LIBRARY SOURCE [-o FILE | --replay FILE]');
  const [file,src] = positionals, budget = v.inferences ?? '200000';
  assert(/^[1-9]\d{0,6}$/.test(budget) && Number(budget)<=2000000,'expected 1..2000000 inferences');
  assert(statSync(file).size <= 16384,'library size limit');
  const lib = read(file);
  const bundle = derive(dir,src,native);
  recheck(dir,bundle);
  const steps = obligations(bundle.artifact,lib);
  const header = {format:'fenrir-protocol-proof/1',library_sha256:digest(bytes(lib)),
    source_sha256:digest(readFileSync(src)),checker_sha256:identity(['typing/protocol.mjs','frontend/protocol.mjs']),
    claim:bundle.claim};
  let proofs;
  if (v.replay) {
    const saved = read(v.replay);
    assert(bytes(saved.header).equals(bytes(header)),'changed source, rules, core or checker');
    assert.equal(saved.derivation.length,steps.length,'missing transition');
    proofs = saved.derivation.map(d=>d.proof);
  } else {
    writeFileSync(join(dir,'constraints.json'),bytes([budget,steps.map(s=>s.query)]));
    shen('protocol',dir,native);
    const answers = read(join(dir,'witnesses.json'));
    if (answers[0] === 'unknown') {
      console.error('UNKNOWN library inference budget exhausted');
      process.exitCode = 4;
      return;
    }
    assert.equal(answers.length,steps.length,'incomplete search');
    proofs = answers.map(([tag,proof],i)=>{
      if (tag !== 'derived') throw Error(explainFailed(steps[i]));
      return proof;
    });
  }
  const derivation = steps.map((step,i)=>{
    const proof = proofs[i];
    checkStep(step,proof);
    return {step,proof};
  });
  const data = bytes({header,derivation});
  if (v.replay) assert(data.equals(readFileSync(v.replay)),'changed transition, binder or premise');
  if (v.output) writeFileSync(v.output,data,{flag:'wx'});
  console.log('CHECKED',lib.name,'under fenrir-protocol/1',bundle.claim.artifact_sha256);
  for (const {step:s,proof} of derivation)
    console.log(s.at,s.op,'builder #'+s.after.id,s.before.state,s.before.used,'→',s.after.state,
      s.after.used+'/'+s.capacity,'binders',s.from??'fresh','→',s.to,JSON.stringify(proof));
}
try { scratch(main); }
catch (e) {
  const unknown = e.code === 'ETIMEDOUT' || /\bUNKNOWN\b/.test(e.message);
  console.error(unknown ? 'UNKNOWN' : 'Protocol check failed',e.message.slice(0,1500));
  process.exitCode = unknown ? 4 : 1;
}
