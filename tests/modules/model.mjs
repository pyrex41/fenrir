import assert from 'node:assert/strict';
import {join} from 'node:path';
import {readFileSync} from 'node:fs';
import {root,derive,forInteger,recheck,scratch,read,run,native,identity,digest} from '../../frontend/evidence.mjs';
import {visible} from '../../frontend/observations.mjs';

const jit=process.env.FENRIR_SHEN_JIT;
const record=read('module.json');
const files=['harness/common.shen','models/tc0/i64.shen','models/tc0/pure-call-machine.shen',
  'models/tc1/handler-machine.shen','tests/modules/model.shen','tests/modules/model.mjs','frontend/observations.mjs'];
scratch(dir=>{
  const bundle=derive(dir,'solution.fen',native);
  assert.equal(bundle.artifact.slice,'TC1-H2');
  assert.deepEqual(bundle.claim,{...record.claim});
  const results=process.argv.slice(2).map(input=>{
    recheck(dir,forInteger(bundle,input),true);
    run(join(jit,'bin/shen-jit'),['script',join(root,'tests/modules/model.shen'),join(jit,'lib'),root,dir,input]);
    const data=read(join(dir,'observed.json'));
    return {input,steps:data.steps,observation:visible(data,false)};
  });
  console.log(JSON.stringify({jit:digest(readFileSync(join(jit,'bin/shen-jit'))),model:identity(files),results}));
});
