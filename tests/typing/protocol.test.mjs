import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {mkdtempSync,readFileSync,writeFileSync,rmSync,existsSync} from 'node:fs';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {encode} from '../../tools/tc0/canonical.mjs';
import {library,obligations,checkStep} from '../../typing/protocol.mjs';

const lib = 'examples/protocols/fill.json', src = 'examples/protocols/bakery.fen';
const code = readFileSync(src,'utf8'), policy = JSON.parse(readFileSync(lib));
function workspace(t) {
  const dir = mkdtempSync(join(tmpdir(),'protocol-'));
  t.after(()=>rmSync(dir,{force:true,recursive:true}));
  return join(dir,'proof.json');
}
function command(status,...args) {
  const p = spawnSync('bin/fenrir',['protocol',...args],{input:'',encoding:'utf8',timeout:180000});
  assert.equal(p.status,status,p.error ?? p.stdout+p.stderr);
  return p.stdout+p.stderr;
}
test('library definitions can strengthen transitions but cannot add axioms or cycles',()=>{
  for (const alter of [
    q=>q.rules[0][1]=['axiom','true','true'],
    q=>q.rules[1][1]=['use','fits'],
    q=>q.steps[1][2]='Shared',
    q=>q.steps.push(q.steps[1]),
    q=>q.steps[2][3]=['lt','capacity','-1']
  ]) {
    const q = structuredClone(policy);
    alter(q);
    assert.throws(()=>library(q));
  }
});
test('recheck every binder, proof node, transition and header from the original source',t=>{
  const path = workspace(t);
  const result = command(0,lib,src,'-o',path);
  assert.match(result,/bakery.fen:15:20 put builder #29 Filling 1 → Filling 2\/2/);
  assert.equal(command(0,lib,src,'--replay',path),result);
  const saved = JSON.parse(readFileSync(path));
  for (const alter of [
    d=>d.derivation[2].proof[1]=['Lt','5','2'],
    d=>d.derivation[3].proof[2].pop(),
    d=>d.derivation[1].step.to='100',
    d=>d.derivation.splice(1,1),
    d=>d.derivation[2]=d.derivation[1],
    d=>d.header.library_sha256='other'
  ]) {
    const d = structuredClone(saved);
    alter(d);
    writeFileSync(path,encode(d));
    assert.match(command(1,lib,src,'--replay',path),/Protocol check failed/);
  }
});
test('ordinary typechecking admits both sends but the second has no private slot',t=>{
  const file = workspace(t)+'.fen';
  writeFileSync(file,code.replace('channel Breakfast 2','channel Breakfast 1'));
  const output = command(1,lib,file);
  assert.match(output,/15:20 put.*1 < 1 is false.*14:19/);
  const weak = structuredClone(policy);
  weak.steps[1][3] = ['eq','1','1'];
  writeFileSync(file+'.json',encode(weak));
  assert.match(command(1,file+'.json',file),/1 < 1 is false/);
  // A dishonest search can return a tree for the false judgment.
  const step = {query:[[],['lt','1','1']],before:{id:'1',previous:'origin'},at:'put',op:'send'};
  assert.throws(()=>checkStep(step,['Lt','1','1']),/1 < 1 failed/);
});
test('reject aliases, stale binders, capture, duplicate sends and missing publication',t=>{
  const file = workspace(t)+'.fen';
  for (const [changed,why] of [
    [code.replace('(put first','(put empty'),/stale or unowned/],
    [code.replace('(send q item)','(send q item) (send q item)'),/exactly one send/],
    [code.replace('first (put empty','alias empty first (put alias'),/before use or escape/],
    [code.replace('first (put empty','capture (lambda (_ : Unit) (receive empty)) first (put empty'),/before use or escape/],
    [code.replace('bag (publish second)','bag second'),/before use or escape/],
    [code.replace('(receive bag)','(receive first)'),/consumed builder/],
    [code.replace('bag (publish second)','bag (publish second) copy bag').replace('(receive bag)','(receive copy)'),/receive-only/]
  ]) {
    writeFileSync(file,changed);
    assert.match(command(1,lib,file),why);
  }
});
test('disjoint live resources and a second state machine share primitive rules',t=>{
  const path = workspace(t), file = path+'.fen';
  const other = structuredClone(policy);
  other.steps[1][2] = 'Half';
  other.steps.push(['put','Half','Full',['use','fits']]);
  other.steps[2][1] = 'Full';
  writeFileSync(file+'.json',encode(other));
  writeFileSync(file,code.replace('first (put empty Doughnut)',
    'another (new unit) one (put another Doughnut) first (put empty Doughnut) two (put one Doughnut) other (publish two)'));
  const result = command(0,file+'.json',file,'-o',path);
  assert.match(result,/Half 1 → Full 2/);
  const steps = JSON.parse(readFileSync(path)).derivation.map(x=>x.step);
  assert.equal(new Set(steps.map(s=>s.after.id)).size,2);
  assert.equal(steps.filter(s=>s.after.state==='Shared').length,2);
  assert.throws(()=>obligations({functions:[]},other),/missing wrapper/);
});
test('search exhaustion never writes evidence',t=>{
  const path = workspace(t);
  assert.match(command(4,lib,src,'--inferences','1','-o',path),/UNKNOWN/);
  assert(!existsSync(path));
});

test('existential slot counts and alternatives require a valid scoped witness',t=>{
  const spec = 'examples/protocols/slack.json', path = workspace(t);
  const output = command(0,spec,src,'-o',path);
  assert.equal(command(0,spec,src,'--replay',path),output);
  const saved = JSON.parse(readFileSync(path));
  const [first,second,last] = saved.derivation.slice(1);
  const witness = first.proof[2][2];
  assert.deepEqual(witness,['Witness','1',['And',['Plus','1','1','2'],['Lt','1','3']]]);
  assert.equal(second.proof[2][2][1],'0');
  assert.deepEqual(last.proof,['Use','ready',['Right',['Eq','2']]]);
  for (const edit of [
    w=>w[1]='7', w=>w[1]='0', w=>w[2][1][3]='3', w=>w[2].pop(),
    w=>{ w[1]='0'; w[2]=['And',['Plus','1','0','2'],['Lt','0','3']]; }
  ]) {
    const proof = structuredClone(first.proof);
    edit(proof[2][2]);
    assert.throws(()=>checkStep(first.step,proof),/bakery.fen:14:19/);
  }
  assert.throws(()=>checkStep(last.step,['Use','ready',['Left',['Eq','2']]]));
  const q = JSON.parse(readFileSync(spec));
  for (const invalid of [
    ['eq','$free','1'],
    ['exists','$x',['1','1'],['eq','$x','1']],
    ['exists','$x',['0'],['exists','$x',['1'],['eq','$x','1']]],
    ['exists','capacity',['1'],['eq','capacity','1']],
    ['or',['eq','1','1'],['axiom','1','2']]
  ]) assert.throws(()=>library({...q,rules:[...q.rules,['invalid',invalid]]}));
  const alt = join(path,'..','nested.json');
  q.rules[1][1] = ['exists','$a',['0','1'],['exists','$b',['1','2'],
    ['and',['eq','$b','next'],['plus','$a','$b','capacity']]]];
  writeFileSync(alt,JSON.stringify(q));
  assert.match(command(0,alt,src),/"Witness","1",\["Witness","1"/);
  q.rules[1][1][2] = ['0'];
  writeFileSync(alt,JSON.stringify(q));
  assert.match(command(1,alt,src),/bakery.fen:14:19/);
});
