// Fixed source-protocol checker. Its input must already pass both core
// validators. No user or search code participates in this module.
import assert from 'node:assert/strict';

const effectNames = ['Channel','Task','Emit','Time'];
const name = s => typeof s === 'string' && /^[A-Za-z][A-Za-z0-9]{0,31}$/.test(s);
const nat = s => typeof s === 'string' && (/^(0|[1-9][0-9]?)$/.test(s) ||
  ['capacity','used','next'].includes(s));
const effects = s => s === 'effects' || (Array.isArray(s) &&
  new Set(s).size === s.length && s.every(x=>effectNames.includes(x)));
const valid = (ok,msg) => { if (!ok) throw Error(msg); };

function checkGoal(g,known,depth=0,bound=new Set()) {
  valid(Array.isArray(g) && depth <= 8, 'invalid guard or guard depth');
  const [op,l,r] = g;
  const index = n => nat(n) || bound.has(n);
  const arity = op === 'use' ? 2 : op === 'exists' || op === 'plus' ? 4 : 3;
  valid(g.length === arity, 'wrong guard arity');
  switch (op) {
    case 'use': return valid(known.has(l),'undefined or recursive library rule');
    case 'exists':
      valid(typeof l === 'string' && /^\$[a-z][A-Za-z0-9]{0,30}$/.test(l) && !bound.has(l),
        'invalid or shadowed index binder');
      valid(Array.isArray(r) && r.length > 0 && r.length <= 16 && new Set(r).size === r.length &&
        r.every(n=>nat(n) && /^[0-9]+$/.test(n)), 'expected finite literal domain');
      return checkGoal(g[3],known,depth+1,new Set([...bound,l]));
    case 'or': case 'and':
      checkGoal(l,known,depth+1,bound);
      return checkGoal(r,known,depth+1,bound);
    case 'plus': return valid(index(l) && index(r) && index(g[3]),'expected three natural indices');
    case 'lt': case 'eq': case 'succ': return valid(index(l) && index(r),'expected natural indices');
    case 'member': return valid(effectNames.includes(l) && effects(r),'invalid membership');
    case 'subset': return valid(effects(l) && effects(r),'invalid effect sets');
    default: throw Error('untrusted rule form');
  }
}

export function library(lib) {
  assert.deepEqual(Object.keys(lib).sort(),['format','name','rules','steps','wrappers']);
  valid(lib.format === 'fenrir-protocol/1' && name(lib.name), 'unsupported protocol');
  const {wrappers,rules,steps} = lib;
  valid(Array.isArray(wrappers) && wrappers.length === 3 && wrappers.every(name) &&
    !wrappers.includes('main') && new Set(wrappers).size === 3, 'invalid wrappers');
  valid(Array.isArray(rules) && rules.length <= 12 && Array.isArray(steps) && steps.length <= 16,
    'protocol table limits');
  const known = new Set();
  for (const row of rules) {
    valid(Array.isArray(row) && row.length === 2 && name(row[0]) && !known.has(row[0]),'bad rule name');
    checkGoal(row[1],known);
    known.add(row[0]);
  }
  const table = new Map();
  for (const step of steps) {
    valid(Array.isArray(step) && step.length === 4,'bad step');
    const [op,from,to,g] = step;
    valid(wrappers.includes(op) && name(from) && name(to) && !table.has(from+'/'+op),
      'unknown or ambiguous transition');
    valid((op === wrappers[0]) === (from === 'Fresh') && (op === wrappers[2]) === (to === 'Shared')
      && from !== 'Shared' && to !== 'Fresh','invalid lifecycle transition');
    checkGoal(g,known);
    table.set(from+'/'+op,step);
  }
  return table;
}

function ground(g,env) {
  if (Array.isArray(g) && g[0] === 'use') return g;
  return Array.isArray(g) ? g.map(x=>ground(x,env)) : env.get(g) ?? g;
}
function site(a,expr) {
  const {file,line,column} = a.source_map.find(p=>p.id === expr[1]);
  return file+':'+line+':'+column;
}
function variable(expr,id) {
  return expr[0] === 'var' && expr[2] === id;
}

// Match the actual monomorphic wrapper bodies, including evaluation order,
// both projected binders and the handle returned on the successful exit.
function wrappers(a,names) {
  const [init,put,seal] = names.map(n=>a.functions.find(f=>f.name===n));
  valid(init && put && seal && a.entry === 'main','missing wrapper or main');
  for (const f of [init,put,seal]) assert.deepEqual(f.effects,['Channel'],'unexpected wrapper effects');
  const b = init.body;
  valid(init.argument_type === 'Unit' && b[0] === 'channel','expected fresh channel allocation');
  const x = put.body, y = x[4], z = y?.[4];
  const project = (e,k) => e?.[0] === 'let' && e[3][0] === 'project' &&
    variable(e[3][2],put.parameter_id) && e[3][3] === k;
  valid(project(x,'0') && project(y,'1') && z?.[0] === 'let' && z[3][0] === 'send' &&
    variable(z[3][2],x[2]) && variable(z[3][3],y[2]) && variable(z[4],x[2]),
    site(a,x)+' expected exactly one send and return of its channel');
  const s = seal.body;
  valid(s[0] === 'let' && s[3][0] === 'close' && variable(s[3][2],seal.parameter_id)
    && variable(s[4],seal.parameter_id),site(a,s)+' expected exactly one close and return of its channel');
  return {capacity:b[3],operations:[init,put,seal],primitives:[b,z[3],s[3]]};
}

// Tail syntax may read a published channel, but may never refer to its old
// binders. Source nodes can nest in match arms, clauses and operand lists.
function tail(a,tree,old,shared,names,parent) {
  if (!Array.isArray(tree)) return;
  if (tree[0] === 'var') {
    valid(!old.has(tree[2]),site(a,tree)+' consumed builder used again');
    valid(!shared.has(tree[2]) || parent?.[0] === 'receive',site(a,tree)+' published handle is receive-only');
  }
  if (tree[0] === 'call') valid(!names.includes(tree[2]),site(a,tree)+' protocol call outside checked prefix');
  for (const x of tree) tail(a,x,old,shared,names,tree);
}

// A single private phase may contain several builders. Key ownership by
// resolved let binder, never by source spelling or by equal capacities.
export function obligations(a,lib) {
  const table = library(lib), names = lib.wrappers;
  const {capacity,operations,primitives} = wrappers(a,names);
  const live = new Map(), old = new Set(), shared = new Set(), steps = [];
  const main = a.functions.find(f=>f.name === 'main');
  valid(a.functions.length === 4 && main,'only main and checked wrappers admitted');
  let e = main.body;
  while (e[0] === 'let' && e[3][0] === 'call' && names.includes(e[3][2])) {
    const [,node,op,arg] = e[3], k = names.indexOf(op), dest = e[2], where = site(a,e[3]);
    const src = k === 0 ? null : (k === 1 ? arg[2] : arg);
    let before = {id:dest,state:'Fresh',used:'0',previous:where};
    if (k === 0) valid(arg[0] === 'unit',where+' expected unit');
    else {
      if (k === 1) valid(arg[0] === 'tuple' && arg.length === 4 &&
        (['int','unit','bool','bytes'].includes(arg[3][0]) ||
        (arg[3][0] === 'construct' && arg[3].length === 4)),where+' expected a closed literal payload');
      valid(src?.[0] === 'var' && live.has(src[2]),where+' stale or unowned builder');
      before = live.get(src[2]);
      live.delete(src[2]);
      old.add(src[2]);
    }
    const rule = table.get(before.state+'/'+op);
    valid(rule,where+' no '+op+' transition from '+before.state);
    const next = String(Number(before.used) + Number(k === 1));
    const env = new Map([['capacity',capacity],['used',before.used],['next',next],['effects',operations[k].effects]]);
    // Mandatory primitive preconditions are outside the library rule table.
    const guard = k === 1 ? ['and',['lt','used','capacity'],rule[3]] : rule[3];
    const query = [lib.rules.map(([n,g])=>[n,ground(g,env)]),ground(guard,env)];
    const after = {id:before.id,state:rule[2],used:next,previous:where};
    steps.push({node,at:where,op,primitive:primitives[k][1],from:src?.[2]??null,to:dest,
      capacity,before,after,query});
    if (k === 2) shared.add(dest);
    else live.set(dest,after);
    e = e[4];
  }
  valid(steps.length > 0 && live.size === 0,site(a,e)+' expected publication of every private builder before use or escape');
  tail(a,e,old,shared,names);
  return steps;
}

function evidence([op,l,r,body],rules,d) {
  const prove = (g,p) => evidence(g,rules,p);
  const node = (tag,n) => valid(Array.isArray(d) && d[0] === tag && d.length === n,'invalid proof of '+op);
  switch (op) {
    case 'use':
      node('Use',3);
      assert.equal(d[1],l);
      return prove(rules.get(l),d[2]);
    case 'exists':
      node('Witness',3);
      valid(r.includes(d[1]),'witness outside declared domain');
      return prove(ground(body,new Map([[l,d[1]]])),d[2]);
    case 'or':
      if (d?.[0] === 'Left') { node('Left',2); return prove(l,d[1]); }
      node('Right',2); return prove(r,d[1]);
    case 'plus':
      return valid(Number(l)+Number(r)===Number(body) && same(d,['Plus',l,r,body]),'sum failed');
    case 'and':
      node('And',3);
      prove(l,d[1]); return prove(r,d[2]);
    case 'lt': return valid(Number(l)<Number(r) && same(d,['Lt',l,r]),l+' < '+r+' failed');
    case 'eq': return valid(l===r && same(d,['Eq',l]),l+' = '+r+' failed');
    case 'succ': return valid(Number(l)+1===Number(r) && same(d,['Succ',l,r]),'successor failed');
    case 'member':
      valid(r.length,'effect absent');
      if (l === r[0]) return assert.deepEqual(d,['Here',l]);
      node('There',3); assert.equal(d[1],r[0]);
      return prove(['member',l,r.slice(1)],d[2]);
    case 'subset':
      if (!l.length) return assert.deepEqual(d,['Empty']);
      node('Subset',3);
      prove(['member',l[0],r],d[1]); return prove(['subset',l.slice(1),r],d[2]);
    default: throw Error('unrecognized proof obligation');
  }
}
function same(d,expected) {
  return Array.isArray(d) && d.length===expected.length && d.every((x,i)=>x===expected[i]);
}
export function checkStep(step,proof) {
  try {
    evidence(step.query[1],new Map(step.query[0]),proof);
  } catch (err) {
    throw Error(step.at+' '+step.op+' on builder #'+step.before.id+' after '+step.before.previous+': '+err.message);
  }
}
