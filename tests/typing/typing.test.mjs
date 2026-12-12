import {probes} from './probes.mjs';
import test from 'node:test';
import assert from 'node:assert/strict';
import {existsSync,mkdtempSync,readFileSync,rmSync,writeFileSync} from 'node:fs';
import {spawnSync} from 'node:child_process';
import {tmpdir} from 'node:os';
import {join,resolve} from 'node:path';
import {encode} from '../../tools/tc0/canonical.mjs';
import {PureCallValidationLimit,validateFrontendArtifact,validatePureCallArtifact} from '../../tools/tc0/pure-call-artifact.mjs';
import {cases as calls} from '../../fixtures/tc0/pure-call-hand-cases.mjs';
import {cases as data} from '../../fixtures/tc0/pure-data-hand-cases.mjs';
import {cases as handlers,resumptionCases} from '../../fixtures/tc1/handler-hand-cases.mjs';
import {cases as tasks} from '../../fixtures/tc1/task-hand-cases.mjs';
import {enumerateTasks} from '../../tools/tc1/task-enumerate.mjs';

const root=resolve(import.meta.dirname,'../..');
const jit=process.env.FENRIR_SHEN_JIT??spawnSync('sh',['-c','. ./harness/jit.sh; printf %s "$jit"','harness/x'],{cwd:root,encoding:'utf8'}).stdout;
const bin=join(jit,'bin/shen-jit');
assert.ok(existsSync(bin) && existsSync(join(jit,'lib/shen-process.so')), 'typing tests require Shen/JIT with the process adapter');
const zero=['int','0'];
const text=p=>encode(p).toString();
const canonical=p=>JSON.parse(text(p));
const acceptedJob='host/service/artifacts/accepted-job.json';

function runCases(t,cases) {
  const dir=mkdtempSync(join(tmpdir(),'fenrir-typing-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const file=join(dir,'cases.jsonl');
  writeFileSync(file,cases.map(c=>JSON.stringify(c)).join('\n')+'\n');
  const r=spawnSync(bin,['script',join(root,'tests/typing/cases.shen'),join(jit,'lib'),root,file],{cwd:root,encoding:'utf8',input:'',timeout:60_000});
  rmSync(file);
  assert.equal(r.status,0,r.error??r.stderr+r.stdout.slice(-2000));
  assert.deepEqual(JSON.parse(r.stdout.trim().split('\n').at(-1)),{cases:String(cases.length),failures:[]});
}

const program={contract_version:'0.2',schema_version:'tc0-a-pure-call-demo/1',slice:'TC0-A',module:'hand',datatypes:[],effects:[],
  functions:[{id:'0',name:'main',parameter_id:'1',argument_type:'I64',result_type:'I64',effects:[],body:['prim','2','add',['var','3','1'],['int','4','1']]}],
  entry:'main',input_schema:{type:'I64'},source_map:['0','2','3','4'].map(id=>({id,file:'hand',line:'0',column:'0'}))};
const proof=(p,body,input=zero,plain=[])=>['Program',['well-typed',canonical(p),input],[
  ...plain,['Function',['function',canonical(p.functions[0])],[body]],
  ['P-Base',['plain',[],'I64'],[]],['P-Base',['plain',[],'I64'],[]]]];
const g=[['1','I64']];
const v=['T-Var',['expr',g,['var','3','1'],'I64',[],[]],[]];
const sound=['T-Prim',['expr',g,program.functions[0].body,'I64',[],[]],[
  v,['T-Int',['expr',g,['int','4','1'],'I64',[],[]],[]]]];
const badInt={...program,functions:[{...program.functions[0],body:['bool','2',true]}],source_map:program.source_map.slice(0,2)};
const d1={...program,contract_version:'tc1-draft-1',schema_version:'tc1-durable-demo/1',slice:'TC1-D1',
  effects:[{name:'Store',class:'durable',operations:[{name:'put',argument_type:'I64',result_type:'I64'}]}],
  functions:[{...program.functions[0],effects:['Store'],body:['perform','2','Store','put',['var','3','1']]}],
  source_map:program.source_map.slice(0,3)};
const perform=effects=>['T-Perform',['expr',g,d1.functions[0].body,'I64',effects,[]],[v]];
const opPremises=Array.from({length:2},()=>['P-Base',['plain',[],'I64'],[]]);
const caseOf=(name,p,expect,more={})=>({name,text:text(p),expect,...more});
const c1=(body,effects,result='I64',nodes=['2','3','4','5'])=>({...program,
  contract_version:'tc1-draft-1',schema_version:'tc1-task-demo/1',slice:'TC1-C1',
  functions:[{...program.functions[0],body,effects,result_type:result}],
  input_schema:{...program.input_schema},
  source_map:['0',...nodes].map(id=>({id,file:'hand',line:'0',column:'0'}))});

test('bounded agreement and derivation round trips: all old hand fixtures and accepted-job',t=>{
  const cases=[...calls,...data,...handlers,...resumptionCases].map(({name,program})=>caseOf(name,program,'accept'));
  const bytes=readFileSync(join(root,acceptedJob));
  const {artifact,input}=validateFrontendArtifact(bytes);
  assert.equal(input[0],'data');
  assert.equal(input[1],'Command');
  cases.push(caseOf('service: typed probe',artifact,'accept',{input}),caseOf('service: wrong input',artifact,'reject'));
  for(const c of cases.filter(c=>c.expect==='accept'))validatePureCallArtifact(Buffer.from(c.text),c.input??zero);
  for(const c of cases.filter(c=>c.expect==='accept')) {
    const p=JSON.parse(c.text);
    p.source_map.pop();
    assert.throws(()=>validatePureCallArtifact(encode(p),c.input??zero),/Source map incomplete/);
    cases.push(caseOf(c.name+': missing source map row',p,'reject',{input:c.input??zero}));
  }
  runCases(t,cases);
});

test('fixed checker rejects forged derivations and an unsound search result',t=>{
  const dropped=structuredClone(sound);dropped[2].pop();
  const swapped=structuredClone(sound);swapped[2].reverse();
  const cases=[
    caseOf('hand proof',program,'accept',{derivation:proof(program,sound)}),
    caseOf('unknown rule',program,'reject',{derivation:proof(program,['T-Add',...sound.slice(1)])}),
    caseOf('missing premise',program,'reject',{derivation:proof(program,dropped)}),
    caseOf('swapped premises',program,'reject',{derivation:proof(program,swapped)}),
    caseOf('transplanted proof',{...program,module:'other'},'reject',{derivation:proof(program,sound)}),
    caseOf('unsound search',badInt,'forgery-rejected',{unsound:true}),
    caseOf('same ill-typed program under normal search',badInt,'reject'),
    caseOf('proof search out of budget',program,'unknown',{low_budget:true}),
    caseOf('durable hand proof',d1,'accept',{derivation:proof(d1,perform(['Store']),zero,opPremises)}),
    caseOf('forgotten durable effect',d1,'reject',{derivation:proof(d1,perform([]),zero,opPremises)}),
    caseOf('ordinary effect cannot be residual',{...d1,effects:[{...d1.effects[0],class:'ordinary'}]},'reject'),
    caseOf('remote class is not valid in D1',{...d1,effects:[{...d1.effects[0],class:'remote'}]},'reject'),
    caseOf('D1 has no task forms',{...d1,functions:[{...d1.functions[0],body:['yield','2']}],source_map:program.source_map.slice(0,2)},'reject'),
    caseOf('D1 input value cap',{...d1,functions:[{...d1.functions[0],argument_type:'Bytes'}],input_schema:{type:'Bytes'}},'limit',{input:['bytes','00'.repeat(257)]}),
  ];
  runCases(t,cases);
});

test('bounded C1 validation: 18 hand fixtures, all 3600 grammar cases, and schema/typing negatives',t=>{
  const grammar=enumerateTasks().cases;
  assert.equal(grammar.length,3600);
  assert.equal(tasks.length,18);
  const positives=[...tasks,...grammar].map(({name,program})=>caseOf(name,program,'accept'));
  const escaped=c1(['let','2','7',['scope','3',['channel','4','I64','1']],['int','5','0']],['Channel','Task']);
  const spent=c1(['let','2','7',['yield','3'],['int','4','0']],['Task'],'I64',['2','3','4']);
  const resultInput=c1(['var','2','1'],[],'SendResult',['2']);
  resultInput.functions[0].argument_type='SendResult';
  resultInput.input_schema.type='SendResult';
  const badType={...resultInput,datatypes:[{name:'SendResult',constructors:[{name:'Sent',fields:[]}]}]};
  const input=['data','SendResult','Sent'];
  positives.push(caseOf('C1 result value input',resultInput,'accept',{input}));
  const negatives=[
    caseOf('scope result escapes',escaped,'reject'),
    caseOf('channel capacity exceeds bound',c1(['let','2','7',['channel','3','I64','9'],['int','4','0']],['Channel'],'I64',['2','3','4']),'reject'),
    caseOf('task effect not in row',{...spent,functions:[{...spent.functions[0],effects:[]}]},'reject'),
    caseOf('C1 form in H2',{...spent,schema_version:'tc1-handler-demo/2',slice:'TC1-H2',functions:[{...spent.functions[0],effects:[]}]},'reject'),
    caseOf('C1 form in D1',{...spent,schema_version:'tc1-durable-demo/1',slice:'TC1-D1',functions:[{...spent.functions[0],effects:[]}]},'reject'),
    caseOf('H2 slice with C1 schema',{...spent,slice:'TC1-H2'},'reject'),
    caseOf('durable declaration in C1',{...spent,effects:d1.effects},'reject'),
    caseOf('peer store effect in C1',{...spent,functions:[{...spent.functions[0],effects:['StoreWrite','Task']}]},'reject'),
    caseOf('reserved C1 result name',badType,'reject',{input}),
    caseOf('invalid C1 result input constructor',resultInput,'reject',{input:['data','SendResult','MadeUp']}),
  ];
  for(const c of positives)validatePureCallArtifact(Buffer.from(c.text),c.input??zero);
  for(const c of negatives)assert.throws(()=>validatePureCallArtifact(Buffer.from(c.text),c.input??zero),undefined,c.name);
  for(let i=0;i<positives.length;i+=240)runCases(t,positives.slice(i,i+240));
  runCases(t,[...negatives,
    caseOf('unsound scope search still rejected by fixed checker',escaped,'forgery-rejected',{unsound:'scope'}),
    caseOf('C1 proof search out of budget',spent,'unknown',{low_budget:true}),
  ]);
});

function fenrir(strict,...args){
  return spawnSync('sh',['frontend/fenrir.sh',...args],{cwd:root,encoding:'utf8',timeout:30_000,
    env:{...process.env,FENRIR_SHEN_JIT:jit,FENRIR_REQUIRE_SHEN_TYPING:strict?'1':'0'}});
}
function status(r,n){assert.equal(r.status,n,r.error??r.stdout+r.stderr);}

test('strict frontend preserves D1, R1 and P1 bytes and rejects future schemas',t=>{
  const dir=mkdtempSync(join(tmpdir(),'fenrir-typing-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const out=join(dir,'out.json');
  status(fenrir(true,'emit','examples/service/accepted-job.fen',out),0);
  assert.deepEqual(readFileSync(out),readFileSync(join(root,acceptedJob)));
  status(fenrir(true,'check','tests/frontend/durable/durable-datatype-field-effect.fen'),0);
  status(fenrir(true,'check','tests/frontend/durable/request-after-resume.fen'),0);
  status(fenrir(true,'run-artifact','fixtures/tc0/pure-call-forward.json'),0);
  const cases=[];
  for(const family of ['ledger','rates'])for(const role of ['caller','peer']){
    const source='examples/remote/'+family+'-'+role+'.fen';
    status(fenrir(false,'emit',source,out),0);
    const bytes=readFileSync(out);
    const {artifact,input}=validateFrontendArtifact(bytes);
    assert.equal(artifact.schema_version,'tc1-handler-demo/'+(role==='caller'?'3':'4'));
    status(fenrir(true,'emit',source,out),0);
    assert.deepEqual(readFileSync(out),bytes);
    cases.push(caseOf(source,artifact,'accept',{input}));
    const run=fenrir(true,'run-artifact',out);
    status(run,2);
    assert.match(run.stderr,/cannot be run alone/);
    assert.equal(run.stdout,'');
  }
  const future={...program,schema_version:'future/1',slice:'Future',contract_version:'tc1-draft-1'};
  cases.push(caseOf('relabelled proof',future,'reject',{direct:true,derivation:proof(future,sound)}));
  cases.push(caseOf('future schema',future,'unsupported'));
  runCases(t,cases);
});

test('C1 frontend: strict mode checks exact bytes; explicit schedules fail closed',t=>{
  const dir=mkdtempSync(join(tmpdir(),'fenrir-c1-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const source='tests/frontend/programs/task-handler-inside-task.fen',artifact=join(dir,'task.json');
  status(fenrir(false,'emit',source,artifact),0);
  const bytes=readFileSync(artifact);
  assert.equal(JSON.parse(bytes).schema_version,'tc1-task-demo/1');
  status(fenrir(true,'emit',source,artifact),0);
  assert.deepEqual(readFileSync(artifact),bytes);
  const normal=fenrir(true,'run-artifact',artifact,'fifo');
  status(normal,0);
  assert.match(normal.stdout,/outcome: Ok 22[\s\S]*schedule: policy fifo, a production schedule/);
  for(const [file,expected,diagnostic] of [
    ['["1"]',1,/not Runnable/],['["0"]',1,/the schedule ended/],
    ['["00"]',2,/JSON list of task IDs/],['{"task":"0"}',2,/JSON list of task IDs/],
  ]) {
    const schedule=join(dir,'schedule.json');
    writeFileSync(schedule,file);
    const r=fenrir(true,'run-artifact',artifact,schedule);
    status(r,expected);
    assert.equal(r.stdout,'');
    assert.match(r.stderr,diagnostic);
  }
  const unused=join(dir,'unused.json');
  writeFileSync(unused,JSON.stringify(Array(Number(normal.stdout.match(/steps: (\d+)/)[1])+1).fill('0')));
  // Use a program with a single runnable task to isolate the unused-suffix test.
  const one=join(dir,'one.json');
  writeFileSync(one,text(c1(['let','2','7',['yield','3'],['int','4','0']],['Task'],'I64',['2','3','4'])));
  const oneDefault=fenrir(true,'run-artifact',one);
  status(oneDefault,0);
  const exact=join(dir,'exact.json'), steps=Number(oneDefault.stdout.match(/steps: (\d+)/)[1]);
  writeFileSync(exact,JSON.stringify(Array(steps).fill('0')));
  const fileRun=fenrir(true,'run-artifact',one,exact);
  status(fileRun,0);
  assert.match(fileRun.stdout,/outcome: Ok 0[\s\S]*schedule: file /);
  const extra=fenrir(true,'run-artifact',one,unused);
  status(extra,1);
  assert.match(extra.stderr,/unused choices/);
  const notTask=fenrir(false,'run-artifact','fixtures/tc0/pure-call-forward.json','fifo');
  status(notTask,2);
  assert.match(notTask.stderr,/only to TC1-C1/);
  status(fenrir(true,'emit','tests/frontend/programs/task-words-in-h2.fen',artifact),0);
  assert.equal(JSON.parse(readFileSync(artifact)).schema_version,'tc1-handler-demo/2');
});

test('T1 checks time operations, operand effects and schema isolation', t=>{
  const timed=(body,type,nodes,effects=['Time'])=>({
    ...c1(body,effects,type,nodes),schema_version:'tc1-time-demo/1',slice:'TC1-T1'
  });
  const now=timed(['now','2'],'I64',['2']);
  const sleep=timed(['sleep','2',['int','3','-1']],'Unit',['2','3']);
  const nested=timed(['sleep','2',['let','3','7',['yield','4'],['now','5']]],'Unit',
                     ['2','3','4','5'],['Task','Time']);
  const cases=[
    caseOf('now',now,'accept'),
    caseOf('negative duration typechecks and traps at runtime',sleep,'accept'),
    caseOf('sleep includes operand effects',nested,'accept'),
    caseOf('clock in C1',c1(['now','2'],['Time'],'I64',['2']),'reject'),
    caseOf('wrong sleep type',timed(['sleep','2',['bool','3',true]],'Unit',['2','3']),'reject'),
    caseOf('missing Time',timed(['now','2'],'I64',['2'],[]),'reject'),
    caseOf('wrong clock result',timed(['now','2'],'Bool',['2']),'reject'),
    caseOf('wrong slice',{...now,slice:'TC1-C1'},'reject'),
    caseOf('dropped sleep operand effect',timed(nested.functions[0].body,'Unit',['2','3','4','5']),'reject')
  ];
  for (const c of cases) {
    const validate=()=>validatePureCallArtifact(Buffer.from(c.text),zero);
    if(c.expect==='accept') validate();
    else assert.throws(validate,undefined,c.name);
  }
  runCases(t,cases);
});

test('node budget follows the selected profile, independent of depth and byte caps',t=>{
  const cases=[];
  function sized(n,chain=false){
    let next=2;
    function tree(size){
      const id=String(next++);
      if(size===1)return ['var',id,'1'];
      if(chain||size%2===0)return ['prim',id,'neg',tree(size-1)];
      return ['prim',id,'add',tree((size-1)/2),tree((size-1)/2)];
    }
    return c1(tree(n),[],'I64',Array.from({length:n},(_,i)=>String(i+2)));
  }
  for(const [profile,maxNodes] of [['portable',200],['fenrir-native-standalone/1',2000]]){
    for(const n of [maxNodes-1,maxNodes,maxNodes+1])
      cases.push(caseOf(profile+' nodes '+n,sized(n),n>maxNodes?'limit':'accept',{profile}));
  }
  cases.push(caseOf('portable after native',sized(201),'limit'));
  for(const depth of [64,65])
    cases.push(caseOf('depth '+depth,sized(depth+1,true),depth>64?'limit':'accept'));
  for(const size of [256,257])
    cases.push(caseOf('bytes '+size,c1(['bytes','2','ff'.repeat(size)],[],'Bytes',['2']),size>256?'limit':'accept'));
  for(const c of cases){
    const maxNodes=c.profile==='fenrir-native-standalone/1'?2000:200;
    const validate=()=>validatePureCallArtifact(Buffer.from(c.text),zero,{maxNodes});
    if(c.expect==='limit')assert.throws(validate,/cap/i,c.name);
    else validate();
  }
  cases.push({name:'unknown profile',text:text(program),profile:'unregistered',expect:'reject'});
  for(const c of cases)runCases(t,[c]);
});

test('historical boundary probes against current contracts',t=>{
  const cases=probes().map(({name,program,input=zero,contract,text:raw})=>{
    const c={name,text:raw??text(program),expect:({valid:'accept',invalid:'reject',limit:'limit'})[contract],input};
    let verdict='accept';
    try {validatePureCallArtifact(Buffer.from(c.text),input);}
    catch(e){verdict=e instanceof PureCallValidationLimit?'limit':'reject';}
    assert.equal(verdict,c.expect,name);
    return c;
  });
  runCases(t,cases);
});

test('R1 must-use and P1 read-only obligations survive checking a proposed tree',t=>{
  const effect={name:'Lookup',class:'remote',operations:[{name:'get',read_only:true,argument_type:'I64',result_type:'I64'}]};
  const perform=['perform','3','Lookup','get',['var','4','1']];
  const arms=[['reply',['5'],['var','6','5']],['not_delivered',[],['int','7','-1']],['timed_out',[],['int','8','-2']]];
  const caller=(body,ids)=>({...c1(body,['Lookup'],'I64',ids),effects:[effect],schema_version:'tc1-handler-demo/3',slice:'TC1-R1'});
  const ok=caller(['match','2',perform,...arms],['2','3','4','6','7','8']);
  const unused=caller(['let','2','5',perform,['int','6','1']],['2','3','4','6']);
  const missing=caller(['match','2',perform,...arms.slice(0,2)],['2','3','4','6','7']);
  const peer={...program,contract_version:'tc1-draft-1',schema_version:'tc1-handler-demo/4',slice:'TC1-P1',
    effects:[effect],serves:[{effect:'Lookup',operations:[{name:'get',function:'main'}]}]};
  delete peer.entry;
  delete peer.input_schema;
  const indirect={...peer,functions:[
    {...program.functions[0],body:['call','2','write',['var','3','1']],effects:['StoreWrite']},
    {...program.functions[0],name:'write',id:'4',parameter_id:'5',effects:['StoreWrite'],
     body:['let','6','7',['perform','8','StoreWrite','put',['tuple','9',['var','10','5'],['int','11','0']]],['int','12','0']]}],
    source_map:['0','2','3','4','6','8','9','10','11','12'].map(id=>({...program.source_map[0],id}))};
  const cases=[];
  function check(name,p,expect,reason){
    const input=p.serves?null:zero;
    const validate=()=>validatePureCallArtifact(encode(p),input);
    if(expect==='accept')validate();
    else assert.throws(validate,reason,name);
    cases.push(caseOf(name,p,expect,{input}));
  }
  check('exhaustive',ok,'accept');
  check('discard in let',unused,'reject',/must be matched/);
  check('missing outcome',missing,'reject',/match/i);
  check('key absent',{...ok,effects:[{...effect,operations:[{...effect.operations[0],read_only:false}]}]},'reject',/Perform argument/);
  check('read-only',peer,'accept');
  check('read-only via helper',indirect,'reject',/read-only operation/);
  check('duplicate serving binding',{...peer,serves:[...peer.serves,...peer.serves]},'reject',/Served effect/);
  check('wrong served operation',{...peer,serves:[{effect:'Lookup',operations:[]}]},'reject',/Served operations/);
  check('wrong served signature',{...peer,effects:[{...effect,operations:[{...effect.operations[0],read_only:false}]}]},'reject',/Served function type/);
  check('invalid class flag',{...peer,effects:[{...effect,operations:[{...effect.operations[0],read_only:'true'}]}]},'reject',/read_only/);
  cases.push(caseOf('peer with stale input',peer,'reject'));
  const discarded=['T-Let',['expr',g,unused.functions[0].body,'I64',['Lookup'],[]],[
    ['T-Perform',['expr',g,perform,['Remote','I64'],['Lookup'],[]],[['T-Var',['expr',g,perform[4],'I64',[],[]],[]]]],
    ['T-Int',['expr',[['5',['Remote','I64']],...g],['int','6','1'],'I64',[],[]],[]]]];
  cases.push(caseOf('forged use',unused,'reject',{derivation:proof(unused,discarded,zero,opPremises)}));
  runCases(t,cases);
});

test('malformed transport cannot enter the checker or execute',t=>{
  const dir=mkdtempSync(join(tmpdir(),'fenrir-transport-'));
  t.after(()=>rmSync(dir,{recursive:true,force:true}));
  const bytes=text(program);
  const cases=[bytes.slice(0,-1),bytes.replace('"0.2"','0.2'),bytes.replace('{','{"module":"extra",'),bytes+'{}'];
  for(const bad of cases)assert.throws(()=>validatePureCallArtifact(Buffer.from(bad),zero));
  runCases(t,cases.map((text,i)=>({name:'malformed '+i,text,expect:'reject'})));
  const raw=Buffer.from(bytes);
  raw[raw.indexOf('hand')]=255;
  assert.throws(()=>validatePureCallArtifact(raw,zero));
  const file=join(dir,'raw.json');
  writeFileSync(file,raw);
  const r=fenrir(true,'run-artifact',file);
  assert.notEqual(r.status,null);
  assert.ok([1,2].includes(r.status),r.stderr);
  assert.equal(r.stdout,'');
});
