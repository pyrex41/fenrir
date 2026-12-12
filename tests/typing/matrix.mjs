// Run from the checkout root. Each phase runs once per row, for diagnosis.
// Both modes use a fresh process. Alternate their order to limit warm-cache bias.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {nativeProfile,profileBytes} from '../../tools/tc1/native-profile.mjs';

const jit=process.env.FENRIR_SHEN_JIT;
assert.ok(jit,'set FENRIR_SHEN_JIT to the locked installation');
const root=process.cwd();
const hash=bytes=>createHash('sha256').update(bytes).digest('hex');
const sha=file=>hash(readFileSync(file));
const run=(cmd,args,env={})=>execFileSync(cmd,args,{encoding:'utf8',timeout:120000,maxBuffer:4194304,
  env:{...process.env,FENRIR_NATIVE_BUILD:'1',...env},input:''}).trim();
const files=['examples/recursive-sum.fen','tests/native/discontinue-joins-child.fen',
  'examples/service/accepted-job.fen','tests/native/virtual-clock.fen','examples/remote/ledger-caller.fen',
  'examples/remote/ledger-peer.fen','benchmarks/http/service.fen','benchmarks/framed-log/stream.fen',
  'benchmarks/framed-log/persistent-decoder.fen'];
const dir=mkdtempSync(join(tmpdir(),'typing-'));
const rows=[];
try {
  for (const [part,entry] of [
    ['search','Answer} i -> (search (More false (Binary 2 (Atom 1) (Atom 1)) Empty) 0 0 3)'],
    ['certificate','Bool} i -> (verify-proof (Binary 2 (Atom 1) (Atom 1)) "ssx")']
  ]){
    const src=join(dir,part+'.fen');
    writeFileSync(src,['formula',part].map(f=>readFileSync('benchmarks/prover/'+f+'.fen','utf8')).join('\n')+
      '\n(define main {I64 --> '+entry+')\n');
    files.push(src);
  }
  for (const [i,src] of files.entries()) {
    const out=join(dir,'artifact.json'), report=join(dir,'report.json');
    const ms={};
    let first;
    for(const mode of (i%2?['1','0']:['0','1'])){
      const start=performance.now();
      run('sh',['frontend/fenrir.sh','emit',src,out],{FENRIR_REQUIRE_SHEN_TYPING:mode});
      ms[mode==='1'?'dual_emit':'js_emit']=Math.round(performance.now()-start);
      const bytes=readFileSync(out);
      first??=bytes;
      assert.deepEqual(first,bytes,src);
    }
    const start=performance.now();
    const validation=run('node',['frontend/validate.mjs',out,'--with-input']);
    ms.js_process=Math.round(performance.now()-start);
    writeFileSync(report,validation);
    const {input,status,sha256,nodes,canonical}=JSON.parse(validation);
    assert.equal(status,'valid');
    assert.ok(canonical);
    assert.equal(sha256,hash(first));
    const phases=JSON.parse(run(join(jit,'bin/shen-jit'),['script','tests/typing/phases.shen',join(jit,'lib'),root,
      out,report,nativeProfile.id]).split('\n').at(-1));
    for(const [key,value] of Object.entries(phases))ms['shen_'+key]=Number(value);
    rows.push({source:src.replace(dir+'/','generated/'),source_sha256:sha(src),schema:JSON.parse(first).schema_version,
      nodes:Number(nodes),input,artifact_sha256:sha256,ms,verdict:'PASS'});
  }
  console.log(JSON.stringify({revision:run('git',['rev-parse','HEAD']),system:run('uname',['-sm']),node:process.version,
    jit:readFileSync(join(jit,'VERSION'),'utf8').trim(),jit_sha256:sha(join(jit,'bin/shen-jit')),
    profile:nativeProfile.id,profile_sha256:hash(profileBytes),inferences_per_search:2000000,rows},null,2));
} finally {rmSync(dir,{recursive:true,force:true});}
