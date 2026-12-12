import assert from 'node:assert/strict';
import {writeFileSync} from 'node:fs';
import {parseArgs} from 'node:util';
import {scratch,derive,recheck,execution,native,bytes,read,validateFuel} from './evidence.mjs';

function describe({claim,artifact,proof,model}){
  const locations=new Map(artifact.source_map.map(x=>[x.id,x.file+':'+x.line+':'+x.column]));
  const loc=id=>locations.get(id)??'machine';
  const format=JSON.stringify;
  console.log('Checked',artifact.slice,claim.profile,claim.artifact_sha256,'input',format(claim.input));
  function show([rule,judgment,premises]){
    if(rule==='Function') {
      const f=judgment[1];
      console.log(loc(f.id),f.name,format(f.argument_type),'→',format(f.result_type),'effects',format(f.effects));
    }
    if(judgment[0]==='expr'){
      const [, ,e,type,effects,uses]=judgment;
      const use=['T-Discontinue','T-Resume'].includes(rule)?' consumes resumption '+e[2]:'';
      const plain=premises.filter(p=>p[1][0]==='plain').map(p=>format(p[1][2]));
      console.log(loc(e[1]),'#'+e[1],rule,format(type),'effects',format(effects),'uses',format(uses)+use+
        (plain.length?' plain '+plain.join(', '):''));
    }
    for(const p of premises)show(p);
  }
  show(proof);
  if(!model)return;
  const {trace}=model;
  console.log('Shen model, FIFO, zero-based steps, fuel',model.fuel);
  for(const s of trace.steps){
    if(s.after==='Abandon'||s.site.rule==='ScopeAbort')
      console.log(s.epoch,loc(s.site.node),s.site.rule,'→',s.after);
    for(const e of s.events){
      console.log(s.epoch,loc(s.site.node),e.kind,format(e));
      if(e.kind==='ScopeExit'&&e.outcome[0]==='Abandoned')
        console.log('Scope',e.scope,'was abandoned. Join requires every child to terminate before the handler continues.');
    }
  }
  console.log(trace.execution==='BudgetExhausted'?'UNKNOWN (model fuel exhausted)':trace.execution,format(trace.detail));
}
function main(dir){
  const {values,positionals}=parseArgs({args:process.argv.slice(3),allowPositionals:true,options:{
    replay:{type:'string'},output:{type:'string',short:'o'},profile:{type:'string'},fuel:{type:'string'}}});
  if(values.replay){
    if(positionals.length||Object.keys(values).length!==1)throw Error('use explain --replay BUNDLE');
    const bundle=read(values.replay);
    assert.deepEqual(Object.keys(bundle).sort(),['artifact','claim','model','proof']);
    recheck(dir,bundle);
    const witness=execution(dir,bundle,Number(bundle.model?.fuel??1000));
    assert.ok(bytes(bundle.model).equals(bytes(witness)),'model replay disagrees');
    console.log('Independent fixed checker replay passed');
    describe(bundle);
    return;
  }
  if(positionals.length!==1)throw Error('use explain SOURCE [-o BUNDLE] [--profile PROFILE] [--fuel STEPS]');
  const fuel=Number(values.fuel??1000);
  validateFuel(fuel);
  const bundle=derive(dir,positionals[0],values.profile??native);
  bundle.model=execution(dir,bundle,fuel);
  if(values.output)writeFileSync(values.output,bytes(bundle),{flag:'wx'});
  describe(bundle);
}
try{scratch(main);}catch(e){console.error(e.message);process.exitCode=1;}
