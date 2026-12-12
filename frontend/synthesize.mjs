// Transport, independent domain audit and replay. Search proposes only bindings,
// pruning evidence and the winning cost. Never accept on a search result alone.
import assert from 'node:assert/strict';
import {isDeepStrictEqual as same,parseArgs} from 'node:util';
import {join,resolve} from 'node:path';
import {readFileSync,writeFileSync,mkdirSync,statSync,rmSync} from 'node:fs';
import {root,scratch,derive,forInteger,recheck,native,bytes,read,shen,taskSchema,identity,digest} from './evidence.mjs';
import {nativeLimits} from '../tools/tc1/native-profile.mjs';
import {validateFrontendArtifact} from '../tools/tc0/pure-call-artifact.mjs';
import {checkSketch,checkPrune,checkLearned,compareCost} from './sketch.mjs';
import {enumerate,limit} from './enumerate.mjs';
import {visible} from './observations.mjs';

function request(dir,mode,data) {
  writeFileSync('request.json',bytes(data));
  rmSync('reply.json',{force:true});
  shen('synthesize',dir,mode);
  return read('reply.json');
}
function options(v) {
  const mode = v.mode ?? 'inverse';
  assert(['inverse','supply','enumerate'].includes(mode),'unknown search mode');
  const bounds = {paths:limit(v.paths??'256',256),budget:limit(v.budget??'50000',50000),
    fuel:limit(v.fuel??'1000',10000)};
  return {mode,bounds,proposals:limit(v.proposals??'64',64)};
}
function bad({observation:o},lines) {
  return o.exit !== '0' || !same(lines,o.lines);
}

// A previous step schedule is only a hint. Check runnable sets in fh.task-run,
// the production policy, and exact consumption before learning any rejection.
function probe(dir,choices,integer,fuel) {
  writeFileSync('trace-input.json',bytes({choices,integer,fuel}));
  shen('trace',dir,native);
  const t = read('trace.json');
  if (['ScheduleIncomplete','ScheduleDiverged','BudgetExhausted'].includes(t.execution))
    return {status:t.execution};
  if (!t.production || t.steps.length !== choices.length) return {status:'ScheduleDiverged'};
  const events = t.steps.flatMap(s => s.events);
  return {status:'replayed',choices,observation:visible({...t,events},true)};
}

function judge(dir,q,bounds,source,learned) {
  writeFileSync('solution.fen',source);
  const bundle = derive(dir,'solution.fen',native);
  const {node_count:nodes} = validateFrontendArtifact(bytes(bundle.artifact),{maxNodes:nativeLimits.max_nodes});
  const checks = [];
  const record = {nodes,source_sha256:digest(source),claim:bundle.claim,checks};
  const result = (verdict,reason) => ({...record,verdict,reason});
  for (const [input,lines] of q.cases) {
    const b = forInteger(bundle,input);
    recheck(dir,b,true);
    const check = {input};
    checks.push(check);
    if (taskSchema(b.artifact) && learned.has(input)) {
      check.probe = probe(dir,learned.get(input),input,bounds.fuel);
      if (check.probe.status === 'replayed' && bad(check.probe,lines))
        return result('REJECT','replayed counterexample');
    }
    const r = check.exploration = enumerate(dir,b,bounds);
    const fail = r.witnesses.find(w => bad(w,lines));
    if (fail) {
      check.counterexample = fail.choices;
      return result('REJECT','observable counterexample');
    }
    if (!r.complete || !r.witnesses.length) return result('UNKNOWN','model limit');
    if (q.require?.some(event => !r.coverage[event]))
      return result('REJECT','missing required history');
  }
  return result('SAT','all cases complete');
}

function solve(dir,q,settings,prior) {
  const {mode,bounds,proposals} = settings;
  const {target,domain} = checkSketch(q);
  const ask = (op,data) => request(dir,op,data);
  const assignments = domain.map(d => d.env);
  const proposalsFromSearch = prior ? prior.rows.map(r => [r.env,r.prune]) :
    ask('propose',[q.holes,[q.program,mode,target,q.minimize]]);
  assert.deepEqual(proposalsFromSearch.map(r => r[0]),assignments,'incomplete or reordered domain');
  const sources = ask('print',[q.program,assignments]);
  assert.equal(sources.length,domain.length);
  const rows = [], solutions = [], learned = new Map();
  let remaining = Number(proposals), refinements = [];
  for (const [i,{env,cost,term}] of domain.entries()) {
    const prune = proposalsFromSearch[i][1];
    checkPrune(mode,term,target,prune);
    const row = {env,cost,prune};
    rows.push(row);
    if (prune.length) {
      row.verdict = 'PRUNED';
      continue;
    }
    if (learned.size && q.program[0] === 'return') {
      row.refutation = prior ? prior.rows[i].refutation : refinements[i];
      checkLearned(q,env,q.cases.filter(([n]) => learned.has(n)),row.refutation);
      if (row.refutation.length) {
        row.verdict = 'PRUNED';
        continue;
      }
    }
    if (!remaining) {
      Object.assign(row,{verdict:'UNKNOWN',reason:'proposal limit'});
      continue;
    }
    --remaining;
    Object.assign(row,judge(dir,q,bounds,sources[i],learned));
    if (row.verdict === 'SAT') solutions.push([[...cost,row.nodes],env]);
    const {input,counterexample} = row.checks.at(-1);
    if (counterexample && mode !== 'enumerate') {
      learned.set(input,counterexample);
      if (!prior && q.program[0] === 'return')
        refinements = ask('refine',[q.program,assignments,q.cases.filter(([n]) => learned.has(n))]);
    }
  }
  const proposed = prior ? prior.best : ask('minimum',solutions);
  const best = solutions.sort(([a],[b]) => compareCost(a,b))[0] ?? [];
  assert.deepEqual(proposed,best,'unjustified choice of minimum');
  const unresolved = rows.some(r => r.verdict === 'UNKNOWN' && (!best.length ||
    (r.nodes ? compareCost([...r.cost,r.nodes],best[0]) < 0 : compareCost(r.cost,best[0]) <= 0)));
  const verdict = !best.length || unresolved ? 'UNKNOWN' : 'BOUNDED_MINIMUM';
  const winner = best.length ? sources[assignments.findIndex(env => same(env,best[1]))] : null;
  const checker_sha256 = identity(['frontend/reader.shen','frontend/elaborate.shen','frontend/main.shen',
    'frontend/recheck.shen','frontend/trace.shen','frontend/observations.mjs','frontend/tasks.shen',
    'frontend/sketch.mjs','frontend/sketch.shen','frontend/synthesize.shen',
    'frontend/synthesize.mjs','frontend/enumerate.mjs','frontend/evidence.mjs','tools/tc0/pure-call-artifact.mjs']);
  const record = {format:'fenrir-synthesis/1',sketch_sha256:digest(bytes(q)),settings,rows,best,
    checker_sha256,verdict,profile:native};
  return {record,winner};
}

function main(dir) {
  const args = Object.fromEntries(['mode','paths','budget','fuel','proposals','replay'].map(k=>[k,{type:'string'}]));
  args.output = {type:'string',short:'o'};
  const {positionals,values:v} = parseArgs({options:args,allowPositionals:true});
  assert(positionals.length === 1 && (v.output || v.replay) && (!v.replay || Object.keys(v).length === 1),
    'use synthesize SKETCH -o DIR or synthesize SKETCH --replay DIR');
  assert(statSync(positionals[0]).size <= 16384,'sketch size limit');
  const q = read(positionals[0]), folder = resolve(v.output ?? v.replay);
  const path = join(folder,'synthesis.json'), source = join(folder,'solution.fen');
  const prior = v.replay ? read(path) : null;
  if (v.replay) assert(prior && prior.sketch_sha256 === digest(bytes(q)), 'changed sketch');
  const settings = prior ? options({...prior.settings,...prior.settings.bounds}) : options(v);
  // The frontend puts its source argument into the artifact. Use a stable
  // relative name inside a private scratch directory for reproducible hashes.
  const cwd = process.cwd();
  assert(process.env.FENRIR_SHEN_JIT?.startsWith('/'),'absolute Shen/JIT path required');
  let result;
  try {
    process.chdir(dir);
    result = solve(dir,q,settings,prior);
  } finally { process.chdir(cwd); }
  const {record,winner} = result;
  const data = bytes(record);
  if (prior) {
    assert(data.equals(readFileSync(path)),'record does not replay');
    if (winner) assert(readFileSync(source).equals(Buffer.from(winner)),'changed program');
  } else {
    mkdirSync(folder);
    writeFileSync(path,data,{flag:'wx'});
    if (winner) writeFileSync(source,winner,{flag:'wx'});
  }
  console.log(prior?'REPLAY':'SEARCH',record.verdict,JSON.stringify(record.best));
  for (const row of record.rows)
    console.log(row.verdict,JSON.stringify(row.env),row.prune[0]??row.refutation?.[0]??row.reason);
  if (record.verdict === 'UNKNOWN') process.exitCode = 4;
}
try { scratch(main); }
catch (e) {
  const exhausted = e.code === 'ETIMEDOUT' || /\bUNKNOWN\b/.test(e.message);
  console.error(exhausted ? 'UNKNOWN' : 'Synthesis unavailable',e.message.slice(0,500));
  process.exitCode = exhausted ? 4 : 2;
}
