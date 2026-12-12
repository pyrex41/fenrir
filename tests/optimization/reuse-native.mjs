import assert from 'node:assert/strict';
import {mkdirSync,writeFileSync,readFileSync,appendFileSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {scratch,derive,forInteger,recheck,native,digest,root,run,identity} from '../../frontend/evidence.mjs';
import {enumerate} from '../../frontend/enumerate.mjs';
import {observed} from '../../frontend/observations.mjs';

const out=resolve(process.argv[2]),cli=join(root,'bin/fenrir');
const read=file=>JSON.parse(readFileSync(file));
const max='9223372036854775807';
const cases=[
  ['models/compiler/shared-child.fen','updated',[
    ['0','(tuple true false)'],['-1','(tuple false true)'],[max,'trap: Overflow']]],
  ['examples/optimization/rebuild.fen','bump',[
    ['0','1'],['9223372036854775806',max],[max,'trap: Overflow']]]
];
mkdirSync(out);
for(const [source,name,inputs] of cases) {
  const model=scratch(dir=>{
    const seed=derive(dir,source,native);
    const observations=inputs.map(([input,expected])=>{
      const b=forInteger(seed,input);
      recheck(dir,b,true);
      const result=enumerate(dir,b,{fuel:'10000',budget:'10000',paths:'1'});
      assert(result.complete&&result.witnesses.length===1,'UNKNOWN model result');
      const actual=result.witnesses[0].observation;
      assert.deepEqual(actual,{exit:expected.startsWith('trap:')?'1':'0',lines:[expected]});
      return {input,actual,steps:result.transitions,model:result.model_sha256};
    });
    return {source,claim:seed.claim,observations,
      jit:digest(readFileSync(join(process.env.FENRIR_SHEN_JIT,'bin/shen-jit'))),
      runner:identity(['tests/optimization/reuse-native.mjs','tools/aarch64/check-reuse.mjs',
        'backends/arm64/emit.shen','backends/arm64/perceus.shen','backends/arm64/rc-emit.shen',
        'runtime/native/heap.c','runtime/native/managed.c','harness/emit-arm64.sh',source])};
  });
  writeFileSync(join(out,name+'.json'),JSON.stringify(model,null,2)+'\n');
  console.log('model matched',name);
  for (const target of ['macos-arm64','solo5-arm64-spt']) {
    const baseline=new Map();
    for(const [memory,mode] of [['rc','ordinary'],['rc','required'],['gc','ordinary']]) {
      const dir=join(out,target,name,memory,mode),img=join(dir,'image'),proof=join(dir,'evidence');
      mkdirSync(dir,{recursive:true});
      const env={...process.env,FENRIR_MEMORY:memory,FENRIR_NATIVE_BACKEND:'shen',
        FENRIR_RC_CHECK:memory==='rc'?'1':'0',FENRIR_REUSE:mode,FENRIR_REUSE_EVIDENCE:proof};
      const built=run(cli,['build','--target',target,source,'-o',img],env);
      assert(built.includes('artifact sha256 '+model.claim.artifact_sha256),'artifact changed');
      if(mode==='required') {
        run(cli,['verify-reuse',proof]);
        const record=read(join(proof,'decision.json'));
        assert.deepEqual(record.functions.map(f=>f.name),[name]);
        assert.equal(record.artifact,model.claim.artifact_sha256);
      }
      for(const {input,actual} of model.observations) {
        const path=join(dir,input+'.json');
        run(cli,['record',target,img,input,path],env);
        const receipt=read(path);
        assert.equal(receipt.target,target);
        assert.equal(receipt.input,input);
        assert.equal(receipt.image_sha256,digest(readFileSync(img)));
        assert.deepEqual(observed(receipt),actual);
        if(!baseline.has(input)) baseline.set(input,receipt.observations);
        else assert.equal(receipt.observations,baseline.get(input),'different output or trap location');
        run(cli,['replay',img,path],env);
        appendFileSync(join(out,'receipts.jsonl'),JSON.stringify({name,memory,mode,receipt})+'\n');
      }
      console.log('MATCH',target,name,memory,mode);
    }
  }
}
