import test from 'node:test';
import assert from 'node:assert/strict';
import {compare,visible,observed} from '../../frontend/observations.mjs';
const obs=(...lines)=>({lines,exit:'0'});
const result={complete:true,witnesses:[
  {observation:obs('a','b','42'),choices:['0','1']},
  {observation:obs('b','a','42'),choices:['1','0']}]};
test('first impossible prefix across histories, including order and exit',()=>{
  assert.deepEqual(compare(result,obs('b','a','42')),{verdict:'MATCH',witness:['1','0']});
  assert.equal(compare(result,obs('b','b','42')).first.index,'1');
  assert.equal(compare(result,obs('a')).first.index,'1');
  assert.equal(compare(result,{lines:['a','b','42'],exit:'1'}).first.index,'3');
  assert.equal(compare(result,obs('a','b','42','extra')).first.index,'3');
  const incomplete={...result,complete:false};
  assert.equal(compare(incomplete,obs('a','wrong')).verdict,'UNKNOWN');
  assert.equal(compare(incomplete,obs('a','b','42')).verdict,'MATCH');
});
test('task identity is visible only on task emissions, trap and graph are outcomes',()=>{
  const trace={execution:'Completed',events:[{kind:'Emit',label:'n',task:'0',value:['int','5']}],detail:['Trap','Overflow']};
  assert.deepEqual(visible(trace,true),{exit:'1',lines:['emit "n": 5 (task 0)','trap: Overflow']});
  const observations=Buffer.from('emit "n": 5\ntrap: Overflow\ntrap at: x:2:3\n').toString('base64');
  assert.deepEqual(visible(trace,false),observed({observations,exit_status:1}));
  assert.deepEqual(visible({execution:'Deadlock',events:[],detail:[{task:'1',receive:'2'}]},true),
    {lines:['deadlock: task 1 receives on channel 2'],exit:'1'});
  assert.throws(()=>observed({observations:'',exit_status:0}));
});

test('two raccoons, two possible winners, exactly one doughnut',async()=>{
  const {execFileSync}=await import('node:child_process');
  const run=(...args)=>execFileSync('bin/fenrir',['explore','examples/raccoons/last-doughnut.fen',...args],
    {timeout:60000,encoding:'utf8',input:''});
  const result=run();
  assert.match(result,/^COMPLETE production/);
  const endings=result.trim().split('\n').filter(line=>line.startsWith('{')).map(line=>JSON.parse(line).observation.lines.at(-1));
  assert.deepEqual(endings.sort(),['(tuple Crumbs Doughnut)','(tuple Doughnut Crumbs)']);
  assert.throws(()=>run('--paths','1'),e=>e.status===4&&e.stdout.startsWith('UNKNOWN'));
});

test('one slot feeds both raccoons when the first consumer starts early',async()=>{
  const {execFileSync}=await import('node:child_process');
  const result=execFileSync('bin/fenrir',['explore','examples/raccoons/seconds.fen','--paths','256','--budget','50000'],
    {timeout:60000,encoding:'utf8',input:''});
  assert.match(result,/^COMPLETE production .*completed 110 cutoffs 0/);
  const endings=result.trim().split('\n').filter(line=>line.startsWith('{')).map(line=>JSON.parse(line).observation);
  assert.deepEqual(endings,[obs('emit "Bandit": Doughnut (task 0)','emit "Waffles": Doughnut (task 0)','(tuple Doughnut Doughnut)')]);
});
