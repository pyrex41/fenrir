import test from 'node:test';
import assert from 'node:assert/strict';
import {spawnSync} from 'node:child_process';
import {join} from 'node:path';
import {tmpdir} from 'node:os';
import {existsSync,readFileSync,writeFileSync,mkdtempSync,rmSync} from 'node:fs';

const dir='examples/modules/';
const api=dir+'queue.fni';
const text=p=>readFileSync(p,'utf8');
const list=text(dir+'list.fnm');
function invoke(status,...args) {
  const r=spawnSync('bin/fenrir',args,{encoding:'utf8',input:'',timeout:240000});
  assert.equal(r.status,status,r.error??r.stderr+r.stdout);
  return r.stdout+r.stderr;
}
function testCase(t,client,impl=list) {
  const tmp=mkdtempSync(join(tmpdir(),'fenrir-modules-'));
  t.after(()=>rmSync(tmp,{recursive:true,force:true}));
  const out=join(tmp,'compiled');
  const body=join(tmp,'impl.fnm'),source=join(tmp,'client.fen');
  writeFileSync(body,impl);
  writeFileSync(source,client);
  return {out,run:(status=0,replay=false)=>invoke(status,'elaborate',api,body,source,replay?'--replay':'-o',out),
    model:()=>invoke(0,'model','--profile','fenrir-native-standalone/1',join(out,'solution.fen')),
    record:()=>JSON.parse(text(join(out,'module.json')))};
}
function reject(t,client,why,impl,status=1) {
  const c=testCase(t,client,impl);
  assert.match(c.run(status),why);
  assert(!existsSync(c.out));
}
const simple=expr=>'(use Q Queue I64)\n(define main {I64 --> I64} n -> '+expr+')\n';
const empty='(Q.empty unit)';
test('two representations preserve old snapshots and FIFO across rear reversal',t=>{
  for (const impl of [list,text(dir+'banked.fnm')]) {
    const c=testCase(t,text(dir+'laws.fen'),impl);
    c.run();
    const d=c.record();
    assert.deepEqual(d.substitutions.map(s=>s.effects),[[],['Emit']]);
    assert.equal(new Set(d.substitutions.map(s=>s.target)).size,2);
    assert.match(c.model(),/emit "order": 22\nemit "order": 33\noutcome: Ok \(tuple 11 11 22 33 -1\)/);
    c.run(0,true);
    const path=join(c.out,'module.json');
    d.substitutions[0].effects=['Emit'];
    writeFileSync(path,JSON.stringify(d));
    assert.match(c.run(1,true),/changed elaboration/);
  }
});
test('signature-compatible stack is caught by a distinguishable order check',t=>{
  const stack=list.replace(/q item -> \(match q[^]*?(?=\n\n)/,'q item -> (Self.Link item q))');
  assert.notEqual(stack,list);
  const c=testCase(t,text(dir+'laws.fen'),stack);
  c.run();
  assert.match(c.model(),/emit "order": 33\nemit "order": 11\noutcome: Ok \(tuple 11 22 33 11 -1\)/);
});
test('private representation, opaque observation and qualified captures fail',t=>{
  reject(t,simple('(do Q.Nil n)'),/private or unknown Q.Nil/);
  reject(t,simple('(do (emit "private" '+empty+') n)'),/serializable|contains a function/);
  reject(t,simple('(let Q.push n n)'),/cannot be bound/);
  reject(t,simple('(do zfenGuess n)'),/reserved/);
});
test('separate interface check precedes the client and rejects hidden effects',t=>{
  reject(t,'(',/incompatible signature/,list.replace('Self.empty {Unit','Self.empty {Bool'));
  reject(t,'(',/implementation effect differs/,list.replace('_ -> Self.Nil','_ -> (do (emit "hidden" 0) Self.Nil)'));
});
test('mixed elements, nominally distinct equal representations and growing instantiations fail',t=>{
  reject(t,simple('(do (Q.push '+empty+' true) n)'),/I64/);
  reject(t,'(use R Queue I64)\n'+simple('(do (R.pop '+empty+') n)'),/Zfen/);
  reject(t,'(use R Queue R.T)\n'+simple('(do '+empty+' n)'),/non-growing/);
});
test('handler removes Audit and preserves effects of its own clause',t=>{
  const c=testCase(t,text(dir+'dispatcher.fen'));
  c.run();
  const d=c.record(), effects=Object.fromEntries(d.functions);
  assert.deepEqual(d.substitutions[0].effects,['Audit']);
  assert.deepEqual(effects.audit,['Audit']);
  assert.deepEqual(effects.silent,[]);
  assert.deepEqual(effects.main,['Emit']);
  assert.deepEqual(Object.fromEntries(d.rules),{'T-Apply':'1','T-Handle':'2'});
});
test('one-shot resumption cannot escape into the callback',t=>{
  reject(t,'(effect Stop (stop Unit --> Unit))\n'+simple(
    '(do (handle Stop ((stop u k) -> (Q.each '+empty+' (lambda (x : I64) (resume k unit)))) (perform Stop stop unit)) n)'),
    /resumption|resume|lambda/);
});
test('a callback which logs cannot enter a transaction requiring purity',t=>{
  const tx='(define transaction {(Unit --> Unit) --> Unit} f -> (f unit))\n';
  const action=body=>tx+simple('(do (transaction (lambda (u : Unit) (Q.each '+empty+' (lambda (x : I64) '+body+')))) n)');
  testCase(t,action('unit')).run();
  reject(t,action('(emit "job" x)'),/Emit/);
});
test('unused instances disappear, expansion limit remains unknown',t=>{
  const c=testCase(t,'(use R Queue Bool)\n'+simple('(do '+empty+' n)'));
  c.run();
  assert.deepEqual(c.record().instances.map(i=>i.alias),['Q']);
  reject(t,simple('(do '+('(Q.each '+empty+' (lambda (x : I64) unit)) ').repeat(17)+'n)'),/UNKNOWN.*16 traversals/,list,4);
});
