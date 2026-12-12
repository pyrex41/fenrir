// Project only the language's visible events, terminal result or trap, and
// deadlock graph. A native trap must also carry a source location.
function show([kind,...xs]){
  switch(kind){
    case 'unit':return 'unit';
    case 'bool':case 'int':return String(xs[0]);
    case 'bytes':return '#x'+xs[0];
    case 'tuple':return '(tuple '+xs.map(show).join(' ')+')';
    case 'data':return xs.length===2?xs[1]:'('+xs[1]+' '+xs.slice(2).map(show).join(' ')+')';
    default:throw Error('unsupported model value '+kind);
  }
}
function wait(w){
  for(const [key,phrase] of Object.entries({await:'awaits task',join:'joins scope',send:'sends on channel',receive:'receives on channel'}))
    if(Object.hasOwn(w,key))return ['task',w.task,phrase,w[key]].join(' ');
  throw Error('unsupported wait graph');
}
export function visible({events,execution,detail},tasks){
  const lines=events.filter(e=>e.kind==='Emit').map(e=>'emit '+JSON.stringify(e.label)+': '+show(e.value)+
    (tasks===false?'':' (task '+e.task+')'));
  if(execution==='Deadlock')return {exit:'1',lines:[...lines,'deadlock: '+detail.map(wait).join(', ')]};
  if(execution!=='Completed')throw Error('incomplete trace');
  const [tag,value]=detail;
  if(tag==='Trap')return {exit:'1',lines:[...lines,'trap: '+value]};
  if(tag!=='Ok')throw Error('unsupported root outcome '+tag);
  return {exit:'0',lines:[...lines,value[0]==='bool'?String(Number(value[1])):show(value)]};
}
export function observed(receipt){
  const text=new TextDecoder('utf-8',{fatal:true}).decode(Buffer.from(receipt.observations,'base64'));
  if(!text.endsWith('\n'))throw Error('incomplete native output');
  const lines=text.slice(0,-1).split('\n');
  if(receipt.exit_status===1&&lines.at(-2)?.startsWith('trap: ')&&/^trap at: .+:[1-9]\d*:[1-9]\d*$/.test(lines.at(-1)))lines.pop();
  return {lines,exit:String(receipt.exit_status)};
}
export function compare(result,actual){
  // The first point where no permitted prefix survives, not the first
  // difference against an arbitrary representative schedule.
  let remaining=result.witnesses;
  for(let i=0;i<=actual.lines.length;i++){
    const token=(o)=>i<o.lines.length?o.lines[i]:{exit:o.exit};
    const wanted=token(actual);
    const next=remaining.filter(w=>JSON.stringify(token(w.observation))===JSON.stringify(wanted));
    if(!next.length){
      if(!result.complete)return {verdict:'UNKNOWN',reason:'unexplored schedules or fuel limit'};
      return {verdict:'DIVERGENCE',first:{index:String(i),actual:wanted,
        permitted:[...new Set(remaining.map(w=>JSON.stringify(token(w.observation))))].map(s=>JSON.parse(s))}};
    }
    remaining=next;
  }
  return {verdict:'MATCH',witness:remaining[0].choices};
}
