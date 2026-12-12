import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,readFileSync,writeFileSync,rmSync,existsSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';

const src='tests/native/discontinue-joins-child.fen';
function explain(status,...args){
  const r=spawnSync('bin/fenrir',['explain',...args],{timeout:60000,encoding:'utf8',input:''});
  assert.equal(r.status,status,r.error??r.stderr+r.stdout.slice(-500));
  return status?r.stderr:r.stdout;
}
function file(t){
  const dir=mkdtempSync(join(tmpdir(),'explain-test-'));
  t.after(()=>rmSync(dir,{force:true,recursive:true}));
  return join(dir,'bundle.json');
}
test('type evidence and FIFO evidence replay independently of search',t=>{
  const path=file(t);
  const output=explain(0,src,'-o',path);
  assert.match(output,/\.fen:7:31 #30 T-Discontinue .*consumes resumption 27/);
  assert.match(output,/Shen model[\s\S]*\.fen:8:12 ScopeAbort[\s\S]*ReceiveRemoved[\s\S]*Termination .*Cancelled[\s\S]*Scope 1 was abandoned[\s\S]*Emit .*after[\s\S]*Completed .*42/);
  assert.match(explain(0,'--replay',path),/Independent fixed checker replay passed/);
  const bundle=JSON.parse(readFileSync(path));
  for(const [alter,why] of [
    [b=>b.claim.input[1]='1',/stale/],
    [b=>b.claim.profile='portable',/stale/],
    [b=>b.claim.checker_sha256='old',/stale/],
    [b=>b.artifact.module='other',/stale/],
    [b=>b.proof[1][2][1]='1',/derivation replay failed/],
    [b=>b.proof[2].pop(),/derivation replay failed/],
    [b=>b.model.trace.steps[36].events=[],/model replay disagrees/],
    [b=>b.model.choices[0]='1',/model replay disagrees/]
  ]){
    const changed=structuredClone(bundle);
    alter(changed);
    writeFileSync(path,JSON.stringify(changed));
    assert.match(explain(1,'--replay',path),why);
  }
});
test('reject an unused resumption without proof and report exhausted execution separately',t=>{
  const path=file(t);
  assert.match(explain(1,'tests/frontend/bad/resumption-unused.fen','-o',path),/5:5: .*never uses it/);
  assert.ok(!existsSync(path));
  assert.match(explain(0,src,'--fuel','1'),/UNKNOWN .*model fuel/);
});
test('typed host probe and serving artifact replay without a fabricated host run',t=>{
  for(const src of ['examples/service/accepted-job.fen','examples/remote/ledger-peer.fen']){
    const path=file(t);
    explain(0,src,'-o',path);
    assert.doesNotMatch(explain(0,'--replay',path),/Shen model/);
  }
});
