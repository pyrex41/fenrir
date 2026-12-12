// Fixed finite grammar and proof checks. No imports from the logic engine.
// Inputs are data in a closed language. No source fragments can be spliced.
import assert from 'node:assert/strict';
import {decimal} from '../tools/tc0/canonical.mjs';

function i64(s) {
  assert(decimal(s).length <= 20 && BigInt.asIntN(64, BigInt(s)) === BigInt(s), 'expected I64');
}
const finite = {
  Capacity: ['1','2','3','4','5','6','7','8'],
  Count: ['1','2','3','4','5','6','7','8'],
  Phase: ['open','closed'], Worker: ['yield','receive'],
  Pause: ['none','yield'], Finish: ['discontinue','resume'],
};
const name = s => typeof s === 'string' && /^[a-z][A-Za-z0-9]{0,31}$/.test(s);
function list(a, min, max=min) {
  assert(Array.isArray(a) && a.length >= min && a.length <= max, 'wrong list size');
}
export function compareCost(a, b) {
  for (let i=0; i<a.length; ++i) if (a[i] !== b[i]) return Number(a[i])-Number(b[i]);
  return 0;
}

export function checkSketch(q) {
  assert(q.format === 'fenrir-sketch/1' &&
    Object.keys(q).every(k => ['format','program','holes','minimize','cases','require'].includes(k)),
    'unsupported sketch');
  list(q.holes, 1, 8);
  const types = new Map(), used = new Set();
  let envs = [[]];
  for (const h of q.holes) {
    list(h, 3);
    const [id,t,values] = h;
    assert(name(id) && !types.has(id), 'invalid or duplicate hole');
    assert(typeof t === 'string' && (t === 'I64' || Object.hasOwn(finite,t)), 'unknown hole type');
    list(values, 1, 16);
    assert.equal(new Set(values).size, values.length, 'duplicate value');
    for (const v of values) {
      if (t === 'I64') i64(v);
      else assert(finite[t].includes(v), 'wrong value for '+t);
    }
    types.set(id,t);
    assert(envs.length*values.length <= 64, 'grammar exceeds 64 assignments');
    envs = envs.flatMap(e => values.map(v => [...e,[id,v]]));
  }
  let size = 0;
  const term = (x,t,depth=0) => {
    assert(++size <= 128, 'sketch exceeds 128 terms');
    assert(depth <= 12, 'expression too deep');
    if (typeof x === 'string' && x.startsWith('$')) {
      const id = x.slice(1);
      assert.equal(types.get(id),t,'expected '+t+' hole at '+x);
      used.add(id);
    } else if (t !== 'I64') assert(finite[t].includes(x), 'expected '+t);
    else if (Array.isArray(x)) {
      list(x,3);
      assert(['+','-','*','/'].includes(x[0]), 'unsupported operator');
      term(x[1],t,depth+1);
      term(x[2],t,depth+1);
    } else if (x !== 'input') i64(x);
  };
  const p = q.program;
  list(p,2,9);
  switch (p[0]) {
    case 'share':
      list(p,9);
      for (const x of p.slice(1,6)) assert(typeof x === 'string' && /^[A-Z][a-zA-Z0-9]{0,31}$/.test(x), 'invalid name');
      assert(new Set(p.slice(1,4)).size === 3 && p[4] !== p[5], 'ambiguous names');
      term(p[6],'Capacity'); term(p[7],'Count'); term(p[8],'Phase');
      break;
    case 'scope':
      list(p,4);
      term(p[1],'Worker'); term(p[2],'Pause'); term(p[3],'Finish');
      break;
    case 'return':
      list(p,2);
      term(p[1],'I64');
      break;
    default: throw Error('unsupported program');
  }
  assert.equal(used.size, types.size, 'unused hole');
  list(q.cases,1,16);
  const inputs = new Set();
  for (const c of q.cases) {
    list(c,2);
    i64(c[0]);
    assert(!inputs.has(c[0]), 'ambiguous input');
    inputs.add(c[0]);
    list(c[1],1,16);
    for (const line of c[1]) assert(typeof line === 'string' && /^[ -~]{1,256}$/.test(line),'invalid observation');
  }
  if (q.require !== undefined) {
    assert.equal(p[0],'scope');
    assert.deepEqual(q.require,['receive_removed_before_abandon']);
  }
  list(q.minimize,0,8);
  assert.equal(new Set(q.minimize).size,q.minimize.length);
  for (const k of q.minimize) assert(['Capacity','Count'].includes(types.get(k)), 'expected nonnegative cost hole');
  const target = q.require?.[0] ?? q.cases[0][1].at(-1);
  const domain = envs.map(env => {
    const map = new Map(env);
    const cost = q.minimize.map(k => map.get(k));
    const term = p.map(x => typeof x === 'string' && x.startsWith('$') ? map.get(x.slice(1)) : x);
    return {env,cost,term};
  }).sort((a,b) => compareCost(a.cost,b.cost));
  return {target,domain};
}

// Necessary conditions on successful complete runs of the printed combinators.
// A different ordering or a third way of producing X needs a new rule.
export function checkPrune(mode, term, target, proof) {
  const [kind,worker,item,finish,,,capacity,count,phase] = term;
  if (mode !== 'enumerate') {
    if (kind === 'share') {
      if (mode === 'inverse' && phase === 'closed' && Number(count) > Number(capacity))
        return assert.deepEqual(proof,['full-before-spawn',count,capacity]);
      if (target === '(tuple '+item+' '+item+')' && Number(count) < 2)
        return assert.deepEqual(proof,['insufficient-sends',count,'2']);
    }
    if (kind === 'scope' && target === 'receive_removed_before_abandon' &&
        (worker !== 'receive' || finish !== 'discontinue'))
      return assert.deepEqual(proof,['no-waiter-removal',worker,finish]);
  }
  assert.deepEqual(proof,[]);
}

// Independently discharge a rejected expression against a previously failing
// input. BigInt division truncates toward zero. Either trap falsifies Ok.
export function checkLearned(q,env,learned,proof) {
  const subst = new Map(env);
  function evaluate(e,input) {
    if (!Array.isArray(e)) return BigInt(e === 'input' ? input : e.startsWith('$') ? subst.get(e.slice(1)) : e);
    const [op,a,b] = e, l = evaluate(a,input), r = evaluate(b,input);
    if (l === null || r === null || (op === '/' && r === 0n)) return null;
    const v = op === '+' ? l+r : op === '-' ? l-r : op === '*' ? l*r : l/r;
    return BigInt.asIntN(64,v) === v ? v : null;
  }
  for (const [input,lines] of learned) {
    const v = evaluate(q.program[1],input);
    const got = v === null ? [] : [String(v)];
    if (lines.length !== 1 || got[0] !== lines[0])
      return assert.deepEqual(proof,['learned-input',input,got]);
  }
  assert.deepEqual(proof,[]);
}
