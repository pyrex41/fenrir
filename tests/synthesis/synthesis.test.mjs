import test from 'node:test';
import assert from 'node:assert/strict';
import {mkdtempSync,readFileSync,writeFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {spawnSync} from 'node:child_process';
import {checkSketch,checkLearned,checkPrune} from '../../frontend/sketch.mjs';

const example = name => JSON.parse(readFileSync('examples/synthesis/'+name+'.json'));
const load = dir => JSON.parse(readFileSync(join(dir,'synthesis.json')));
function invoke(status,...args) {
  const r = spawnSync('bin/fenrir',['synthesize',...args],{timeout:360000,input:'',encoding:'utf8'});
  assert.equal(r.status,status,r.error ?? r.stderr+r.stdout);
  return r.stdout+r.stderr;
}
function setup(t,sketch) {
  const dir = mkdtempSync(join(tmpdir(),'fenrir-sketch-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const input = join(dir,'query.json');
  writeFileSync(input,JSON.stringify(sketch));
  return (name,status,...args) => {
    const out = join(dir,name);
    invoke(status,input,'-o',out,...args);
    return {record:load(out),out,replay:code=>invoke(code,input,'--replay',out)};
  };
}
test('typed domains, occurrences, ground constraints and intermediate overflow',()=>{
  for (const change of [
    q=>q.holes[0][1]='Count',q=>q.holes[2][2][0]='(close q)',
    q=>q.program[3]=q.program[2],q=>q.program[5]='invalid name',
    q=>q.holes.push(q.holes[0]),q=>q.holes[0][2].push('1'),q=>q.cases=[]
  ]) {
    const q = example('breakfast');
    change(q);
    assert.throws(()=>checkSketch(q));
  }
  const q = example('temperature');
  q.program = ['return',['-',['+','input','1'],'1']];
  const n = '9223372036854775807';
  checkLearned(q,[],[[n,[n]]],['learned-input',n,[]]);
  assert.throws(()=>checkLearned(q,[],[[n,[n]]],[]));
  const {domain,target} = checkSketch(example('breakfast'));
  assert.throws(()=>checkPrune('inverse',domain[3].term,target,['full-before-spawn','2','1']));
});

test('closed bag four-case audit and missing capacity inequality control',t=>{
  const q = example('breakfast');
  q.holes[2][2] = ['closed'];
  const run = setup(t,q);
  const all = run('all',0,'--mode','enumerate').record;
  assert.deepEqual(all.rows.map(r=>r.verdict),['REJECT','REJECT','REJECT','SAT']);
  assert.deepEqual(all.rows.map(r=>r.checks[0].exploration.completed_paths),['15','1','15','15']);
  assert.ok(all.rows.every(r=>r.checks[0].exploration.complete));
  const ctrl = run('control',0,'--mode','supply').record;
  const deadlock = ctrl.rows[1].checks[0].exploration.witnesses[0].observation;
  assert.equal(deadlock.exit,'1');
  assert.match(deadlock.lines.at(-1),/^deadlock: .*sends on channel/);
  assert.deepEqual(ctrl.best,all.best);
  assert.equal(ctrl.rows[3].checks[0].probe.status,'ScheduleIncomplete');
  const directed = run('directed',0).record;
  assert.deepEqual(directed.best,all.best);
  assert.deepEqual(directed.rows.map(r=>r.verdict),['PRUNED','PRUNED','PRUNED','SAT']);
});

test('cheapest open-bag solution replays and cannot omit a cheaper row or falsify a proof',t=>{
  const run = setup(t,example('breakfast'));
  const {record,out,replay} = run('result',0);
  assert.deepEqual(record.best,[['1','2','44'],[['slots','1'],['copies','2'],['launch','open']]]);
  assert.equal(record.rows[3].checks[0].exploration.completed_paths,'110');
  assert.match(replay(0),/REPLAY BOUNDED_MINIMUM/);
  for (const change of [
    r=>r.rows.shift(),r=>r.rows[0].prune[2]='3',r=>r.rows[2].prune=[],
    r=>r.rows.reverse(),r=>r.sketch_sha256='other'
  ]) {
    const copy = structuredClone(record);
    change(copy);
    writeFileSync(join(out,'synthesis.json'),JSON.stringify(copy));
    assert.match(replay(2),/Synthesis unavailable/);
  }
});

test('a working solution does not prove minimality under a cutoff',t=>{
  const run = setup(t,example('breakfast'));
  const {record} = run('partial',4,'--paths','15');
  assert.equal(record.verdict,'UNKNOWN');
  assert.equal(record.rows[3].verdict,'UNKNOWN');
  assert.equal(record.rows[6].verdict,'SAT');
  assert.deepEqual(record.best[0].slice(0,2),['2','2']);
  const limited = run('limited',4,'--proposals','1','--fuel','1').record;
  assert.deepEqual(limited.best,[]);
  assert.equal(limited.rows[6].reason,'proposal limit');
});

test('a removed waiter is existential and the visible result universal over these paths',t=>{
  const {record} = setup(t,example('cancel'))('cancel',0);
  const r = record.rows[5].checks[0].exploration;
  assert.deepEqual(record.best[0],['22']);
  assert.equal(r.coverage.receive_removed_before_abandon.paths,'5');
  assert.equal(r.completed_paths,'15');
  assert.equal(r.witnesses.length,1);
  assert.equal(r.complete,true);
});

test('counterexamples prune expression holes, including repeated occurrences',t=>{
  const {record,replay} = setup(t,example('temperature'))('temp',0);
  assert.equal(record.rows.filter(r=>r.refutation?.length).length,5);
  assert.deepEqual(record.best[1].map(p=>p[1]),['9','5','32']);
  assert.equal(record.rows[5].checks.length,4);
  replay(0);
  const q = {format:'fenrir-sketch/1',holes:[['x','I64',['0','2']]],
    program:['return',['+','$x','$x']],cases:[['0',['2']]],minimize:[]};
  const exhausted = setup(t,q)('impossible',4).record;
  assert.deepEqual(exhausted.best,[]);
  assert.equal(exhausted.rows[1].verdict,'PRUNED');
});

test('refinement keeps input bindings and checked traps distinct across shared subtrees',t=>{
  // Zero traps at division. One agrees on the first input only. The shared
  // numerator must be evaluated under each binding before filtering two.
  const q = {format:'fenrir-sketch/1',holes:[['d','I64',['0','1','2','3']]],
    program:['return',['/',['+','input','input'],'$d']],
    cases:[['0',['0']],['-5',['-5']],['8',['8']]],minimize:[]};
  const run = setup(t,q);
  const {record,replay} = run('inverse',0);
  assert.deepEqual(record.best[1],[['d','2']]);
  assert.deepEqual(record.rows.map(x=>x.verdict),['REJECT','REJECT','SAT','PRUNED']);
  assert.equal(record.rows[3].refutation[1],'-5');
  assert.deepEqual(record.best,run('all',0,'--mode','enumerate').record.best);
  replay(0);
});
