import test from 'node:test';
import assert from 'node:assert/strict';
import {execFileSync, spawnSync} from 'node:child_process';
import {existsSync, readFileSync, writeFileSync, mkdtempSync, rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {select} from '../../benchmarks/optimization/sum/check.mjs';

const target = 'macos-arm64';
const check = 'benchmarks/optimization/sum/check.mjs';
const read = file => execFileSync('tar', ['-xOf','verification/extensions/sum/bundles.tar.gz',
  target+'/rc/'+file], {timeout:10000});
const ast = read('artifact.json'), base = read('ordinary.s'), plan = read('proposal.json');
const choose = (plans,raw=ast,assembly=base) => select(raw,assembly,plans,target,'rc');

test('exact reduction, source recurrence and entry convention', () => {
  const plans = JSON.parse(plan);
  assert(choose(plans).equals(read('selected.s')));
  const changed = JSON.parse(ast);
  let body = changed.functions.find(f => f.id===plans[0].id).body;
  while (body[0]==='let') body=body[4];
  const step = body[4][3][3][4];
  assert.equal(step[2],'1');
  step[2]='2';
  assert.throws(()=>choose(plans,Buffer.from(JSON.stringify(changed))),/deep-equal/);
  assert.throws(()=>choose(plans,ast,Buffer.from(base.toString().replace(
    'Lfn'+plans[0].id+':\nldr x8','Lfn'+plans[0].id+':\nldr x7'))));
  assert.throws(()=>choose([...plans,...plans]));
  plans[0].sites.reverse();
  assert.throws(()=>choose(plans));
});

test('reject lost ownership guard, clobber, overread and both inverted overflow guards', () => {
  for (const [from,to,last] of [
    ['cbnz w4, 9f','cbz w4, 9f'],
    ['mov x3, x9','mov x8, x9'],
    ['cmp x6, #16','cmp x6, #15'],
    ['b.vs 9f','b.vc 9f',false],
    ['b.vs 9f','b.vc 9f',true],
  ]) {
    const plans=JSON.parse(plan), ops=plans[0].prefix;
    const i=last ? ops.lastIndexOf(from) : ops.indexOf(from);
    assert(i>=0);
    ops[i]=to;
    assert.throws(()=>choose(plans),/wrong instruction/);
  }
});

test('required fails closed, checked records ordinary fallback, replay detects stale code', t => {
  const dir=mkdtempSync(join(tmpdir(),'sum-check-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  function run(op,...rest) {
    const r=spawnSync(process.execPath,[check,op,dir,...rest],{encoding:'utf8',timeout:15000});
    assert.ifError(r.error);
    return r;
  }
  const selected=join(dir,'selected.s');
  writeFileSync(join(dir,'artifact.json'),ast);
  writeFileSync(join(dir,'ordinary.s'),base);
  writeFileSync(join(dir,'proposal.json'),plan.toString().replace('b.vs','b.vc'));
  const required=run('select',target,'rc','required');
  assert.equal(required.status,1);
  assert.match(required.stderr,/wrong instruction/);
  assert(!existsSync(selected));
  const optional=run('select',target,'rc','checked');
  assert.equal(optional.status,0);
  assert.match(optional.stderr,/Rejected byte sum/);
  assert.equal(JSON.parse(readFileSync(join(dir,'decision.json'))).verdict,'fallback');
  assert(readFileSync(selected).equals(base));
  assert.equal(run('replay').status,0);
  writeFileSync(selected,read('selected.s'));
  assert.match(run('replay').stderr,/stale reduction/);
});
