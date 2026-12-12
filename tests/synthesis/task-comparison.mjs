// Compare the unmodified C1 generator with the typed inverse scope sketch.
// Measure the same abandoned-scope mutant with an independent production run.
import assert from 'node:assert/strict';
import {join,resolve} from 'node:path';
import {mkdirSync,readFileSync,writeFileSync,rmSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {generateTaskProgram} from '../../tools/tc1/task-generate.mjs';
import {validatePureCallArtifact} from '../../tools/tc0/pure-call-artifact.mjs';
import {native,root,read,bytes,digest,identity,scratch} from '../../frontend/evidence.mjs';
import {visible} from '../../frontend/observations.mjs';
import {checkSketch,checkPrune} from '../../frontend/sketch.mjs';

const out=resolve(process.argv[2]), jit=process.env.FENRIR_SHEN_JIT;
const limits={ms:300000,attempts:8,nodes:80,seed:1},
      bounds={fuel:'1000',paths:'256',budget:'50000',integer:'0'};
const source=f=>readFileSync(join(root,f),'utf8');
const model='models/tc1/task-machine.shen', explorer='frontend/explore.shen';
const start='(define tm.scope-abort-rec', end='(define tm.all-terminal?';
function replaceOnce(text,from,to) {
  assert.equal(text.split(from).length,2,'changed instrumentation or mutation site');
  return text.replace(from,to);
}
const abort=source(model).split(start)[1].split(end)[0];
const mutant=start+replaceOnce(abort,'I Ch [])','I (if (= Reason abandon) [] Ch) [])');
// This adds the actual applied rule sequence to ex.summary. No scheduler,
// step, event or footer changes in the baseline.
const instrumented=replaceOnce(source(explorer),'["events" (fh.task-events Steps)]',
  '["events" (fh.task-events Steps)] ["rules" (map (/. S (fh.field "rule" (fh.field "site" S))) Steps)]');
const variant=replaceOnce(instrumented,'(ex.run (tl',mutant+'\n(ex.run (tl');
const sketch='examples/synthesis/cancel.json';
const sources=[model,explorer,sketch,'tests/synthesis/task-comparison.mjs','tests/synthesis/check-task.shen',
  'tools/tc1/task-generate.mjs','tools/tc0/pure-call-artifact.mjs','harness/tc1-task-common.shen',
  'harness/common.shen','harness/synthesis.shen','typing/search.shen','typing/checker.shen','typing/structure.shen',
  'frontend/sketch.mjs','frontend/sketch.shen','frontend/synthesize.shen','frontend/observations.mjs',
  'models/tc0/i64.shen','models/tc0/pure-call-machine.shen','models/tc1/handler-machine.shen'];

function waiter({events:es}) {
  return es.some((e,i)=>{
    if(e.kind!=='ReceiveRemoved') return false;
    const prior=es.slice(0,i),spawn=prior.find(s=>s.kind==='Spawn'&&s.child===e.task);
    return spawn&&prior.some(w=>w.kind==='ReceiveWait'&&w.task===e.task&&w.channel===e.channel)
      &&es.slice(i+1).some(s=>s.kind==='ScopeExit'&&s.scope===spawn.scope&&s.outcome[0]==='Abandoned')
      &&!es.slice(i+1).some(s=>s.kind==='Emit'&&s.task===e.task);
  });
}

function compare(dir,lane) {
  const started=performance.now();
  const elapsed=()=>Math.ceil(performance.now()-started);
  function run(cmd,args) {
    const timeout=limits.ms-elapsed();
    if(timeout<=0) throw Error('deadline');
    const r=spawnSync(cmd,args,{input:'',encoding:'utf8',timeout,maxBuffer:4194304,cwd:dir,
      env:{...process.env,FENRIR_NATIVE_BUILD:'1',FENRIR_REQUIRE_SHEN_TYPING:'1'}});
    if(r.error?.code==='ETIMEDOUT'||elapsed()>=limits.ms) throw Error('deadline');
    assert.equal(r.status,0,r.error??(r.stdout+r.stderr).slice(-900));
    return r.stdout.trim();
  }
  const path=f=>join(dir,f),save=(file,x)=>writeFileSync(path(file),bytes(x));
  function shen(script,option=native) {
    return run(join(jit,'bin/shen-jit'),['script',script,join(jit,'lib'),root,dir,option]);
  }
  function ask(op,data) {
    save('request.json',data);
    rmSync(path('reply.json'),{force:true});
    shen(join(root,'frontend/synthesize.shen'),op);
    return read(path('reply.json'));
  }
  function explore(file) {
    rmSync(path('exploration.json'),{force:true});
    shen(path(file));
    return read(path('exploration.json'));
  }
  const rows=[],pairs=new Set(),rules=new Set();
  const stats={lane,rows,deadline:false,first_failure_ms:null,smallest_observed_nodes:null};
  try {
    save('bounds.json',bounds);
    writeFileSync(path('baseline.shen'),instrumented);
    writeFileSync(path('mutant.shen'),variant);
    let proposals,printed;
    if(lane==='inverse') {
      const q=read(join(root,sketch)), {domain,target}=checkSketch(q);
      proposals=ask('propose',[q.holes,[q.program,'inverse',target,q.minimize]]);
      assert.equal(domain.length,limits.attempts);
      assert.deepEqual(proposals.map(r=>r[0]),domain.map(d=>d.env));
      proposals.forEach(([,p],i)=>checkPrune('inverse',domain[i].term,target,p));
      printed=ask('print',[q.program,domain.map(d=>d.env)]);
    }
    for(let i=0;i<limits.attempts;i++) {
      const row={i,verdict:'UNKNOWN'};
      rows.push(row);
      let program;
      if(lane==='inverse') {
        [row.env,row.prune]=proposals[i];
        if(row.prune.length) { row.verdict='PRUNED'; continue; }
        writeFileSync(path('solution.fen'),printed[i]);
        run('sh',[join(root,'frontend/fenrir.sh'),'emit','solution.fen','artifact.json']);
        program=read(path('artifact.json'));
      } else {
        row.seed=limits.seed+i;
        ({shape:row.shape,...program}=generateTaskProgram(row.seed,'tc1-task-generated-'+i));
        save('artifact.json',program);
      }
      assert.equal(program.slice,'TC1-C1');
      const raw=bytes(program);
      const valid=validatePureCallArtifact(raw,['int','0']);
      row.nodes=Number(valid.node_count);
      assert(Number.isSafeInteger(row.nodes));
      if(row.nodes>limits.nodes) {row.limit='nodes'; continue;}
      const result=shen(join(root,'tests/synthesis/check-task.shen'));
      if(result.split('\n').at(-1).startsWith('UNKNOWN')) {row.limit='typing';continue;}
      assert(result.endsWith('checked'),result.slice(-300));
      row.artifact=digest(raw);
      const good=explore('baseline.shen');
      row.complete=good.complete;
      row.paths=good.paths.length;
      row.transitions=good.transitions;
      for(const path of good.paths) {
        for(const [i,r] of path.rules.entries()) {
          rules.add(r);
          if(i) pairs.add(path.rules[i-1]+' -> '+r);
        }
      }
      const witness=good.paths.find(waiter);
      if(!witness) {
        if(good.complete) row.verdict='NO_WITNESS';
        continue;
      }
      row.waiter=witness.choices;
      const bad=explore('mutant.shen');
      row.mutant_paths=bad.paths.length;
      row.mutant_complete=bad.complete;
      const allowed=new Set(good.paths.map(p=>JSON.stringify(visible(p,true))));
      const failure=bad.paths.find(p=>!allowed.has(JSON.stringify(visible(p,true))));
      if(!good.complete||!failure) continue;
      row.verdict='MUTANT_KILLED';
      row.elapsed_ms=elapsed();
      stats.first_failure_ms??=row.elapsed_ms;
      stats.smallest_observed_nodes=Math.min(stats.smallest_observed_nodes??Infinity,row.nodes);
      writeFileSync(join(out,lane+'-'+i+'.json'),JSON.stringify({program,witness,failure,
        allowed:[...allowed].map(s=>JSON.parse(s))},null,2)+'\n');
    }
  } catch(err) {
    if(err.message!=='deadline') throw err;
    stats.deadline=true;
  }
  // Minimize only over the independently rechecked substitutions in this
  // sketch. Unrelated forward terms have no such finite-domain guarantee.
  if(lane==='inverse'&&rows.length===limits.attempts&&
      rows.every(r=>['PRUNED','MUTANT_KILLED','NO_WITNESS'].includes(r.verdict))) {
    const failures=rows.filter(r=>r.verdict==='MUTANT_KILLED').sort((a,b)=>a.nodes-b.nodes);
    if(failures.length) {
      const {nodes,env,i}=failures[0];
      stats.minimum_in_sketch={nodes,env,i,reduced_from:failures.slice(1).map(r=>r.i)};
    }
  }
  return {...stats,elapsed_ms:elapsed(),attempts:rows.length,complete:rows.filter(r=>r.complete).length,
    completed_paths:rows.reduce((n,r)=>n+(r.paths??0),0),rules:[...rules].sort(),rule_pairs:[...pairs].sort(),
    verdict:stats.first_failure_ms===null?'UNKNOWN':'MUTANT_KILLED'};
}

mkdirSync(out);
const report={limits,bounds,identity:identity(sources),jit:digest(readFileSync(join(jit,'bin/shen-jit'))),
  mutation:mutant,lanes:[]};
for(const lane of ['inverse','forward']) {
  const r=scratch(dir=>compare(dir,lane));
  report.lanes.push(r);
  console.log(lane,r.attempts,r.complete,r.completed_paths,r.verdict,r.elapsed_ms);
}
assert.equal(identity(sources),report.identity);
writeFileSync(join(out,'report.json'),JSON.stringify(report,null,2)+'\n');

if(process.argv[3]) {
  // Re-execute both searches. Only timing samples vary between replays.
  const project=x=>JSON.parse(JSON.stringify(x,(k,v)=>['elapsed_ms','first_failure_ms'].includes(k)?v!==null:v));
  const saved=resolve(process.argv[3]);
  assert.deepEqual(project(report),project(JSON.parse(readFileSync(join(saved,'report.json')))));
  for(const {lane,rows} of report.lanes) for(const r of rows) if(r.verdict==='MUTANT_KILLED') {
    const name=lane+'-'+r.i+'.json';
    assert(readFileSync(join(out,name)).equals(readFileSync(join(saved,name))),'stale witness '+name);
  }
  console.log('Replayed task comparison and mutant witnesses');
}
