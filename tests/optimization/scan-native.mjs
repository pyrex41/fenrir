import assert from 'node:assert/strict';
import {mkdirSync,writeFileSync,readFileSync} from 'node:fs';
import {join,resolve} from 'node:path';
import {scratch,derive,forInteger,recheck,native,digest,root,run,identity} from '../../frontend/evidence.mjs';
import {enumerate} from '../../frontend/enumerate.mjs';
import {observed} from '../../frontend/observations.mjs';

const out=resolve(process.argv[2]);
const read=path=>readFileSync(path,'utf8');
const source=read(join(root,'examples/optimization/fields.fen')).split('(define main ')[0]+
  read(join(root,'tests/optimization/scan-boundaries.fen'));
const expected=['-1','0','14','15','16','-1','-1','-1','trap: Bounds','trap: Bounds','-1','17','16',
  'emit "read": 49\nemit "read": 50\nemit "read": 44\n2','trap: Overflow',
  'emit "buffer": 15\nemit "start": 15\n1','trap: Bounds','trap: Bounds'];
const cli=join(root,'bin/fenrir');
mkdirSync(out);
process.chdir(out);
writeFileSync('boundary.fen',source);
const model=scratch(dir=>{
  const seed=derive(dir,'boundary.fen',native);
  const checks=expected.map((text,n)=>{
    const bundle=forInteger(seed,String(n));
    recheck(dir,bundle,true);
    const r=enumerate(dir,bundle,{fuel:'10000',paths:'1',budget:'10000'});
    assert(r.complete && r.witnesses.length===1,'UNKNOWN model result');
    const actual=r.witnesses[0].observation;
    assert.equal(actual.lines.join('\n'),text);
    assert.equal(actual.exit,text.startsWith('trap:')?'1':'0');
    return {n,steps:r.transitions,model:r.model_sha256,actual};
  });
  return {claim:seed.claim,checks,source_sha256:digest(source),
    jit:digest(readFileSync(join(process.env.FENRIR_SHEN_JIT,'bin/shen-jit'))),
    runner:identity(['tests/optimization/scan-native.mjs','tests/optimization/scan-boundaries.fen'])};
});
writeFileSync('model.json',JSON.stringify(model,null,2)+'\n');
console.log('model matched',expected.length);
for(const target of ['macos-arm64','solo5-arm64-spt']) for(const memory of ['rc','gc']) {
  const reference=new Map();
  for(const mode of ['ordinary','required']) {
    const dir=join(out,target,memory,mode),img=join(dir,'image'),proof=join(dir,'evidence');
    mkdirSync(dir,{recursive:true});
    const env={...process.env,FENRIR_MEMORY:memory,FENRIR_NATIVE_BACKEND:'shen',
      FENRIR_RC_CHECK:memory==='rc'?'1':'0',FENRIR_SCAN:mode,FENRIR_SCAN_EVIDENCE:proof};
    const built=run(cli,['build','--target',target,'boundary.fen','-o',img],env);
    assert(built.includes('artifact sha256 '+model.claim.artifact_sha256),'artifact changed');
    const record=JSON.parse(read(join(proof,'decision.json')));
    if (mode==='required') {
      run(cli,['verify-scan',proof]);
      assert.deepEqual(record.scans.map(s=>s.name),['field-end']);
      assert.equal(read(join(proof,'ordinary.s')),read(join(dir,'../ordinary/evidence/selected.s')));
    } else assert.equal(record.format,'fenrir-ordinary-scan/1');
    const hash=digest(readFileSync(img));
    for (const {n,actual} of model.checks) {
      const file=join(dir,n+'.json');
      run(cli,['record',target,img,String(n),file],env);
      const receipt=JSON.parse(read(file));
      assert.equal(receipt.image_sha256,hash);
      assert.equal(receipt.target,target);
      assert.equal(receipt.input,String(n));
      assert.deepEqual(observed(receipt),actual);
      if (mode==='ordinary') reference.set(n,receipt.observations);
      else assert.equal(receipt.observations,reference.get(n),'changed output or trap location');
      run(cli,['replay',img,file],env);
    }
    console.log('MATCH',target,memory,mode,model.checks.length);
  }
}
