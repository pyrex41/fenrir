import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFileSync,writeFileSync} from 'node:fs';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {verify} from '../../../tools/aarch64/check-region.mjs';

const eq=assert.deepEqual;
const digest=b=>createHash('sha256').update(b).digest('hex');

// The only new flag writer is CMP in the register select. Require the
// previous flags dead by the next writer or a direct exit from the region.
function flagsDead(lines,start) {
  for(const line of lines.slice(start,start+24)) {
    const op=line.split(' ')[0];
    if(['cmp','tst','adds','subs','cmn','negs','ret'].includes(op)) return true;
    if(['cbz','cbnz','tbnz','tbz'].includes(op) && line.endsWith(', LregionExit')) continue;
    if(!['mov','ldr','ldp','ldrh','add','sub','eor','orr','adrp'].includes(op)) return false;
  }
  return false;
}

export function rewrite(part,plans,target) {
  const lines=part.toString().split('\n'),out=[];
  let pos=0;
  assert(Array.isArray(plans) && plans.length && plans.length<=lines.length);
  for(const p of plans) {
    const [i,op,...code]=p;
    assert(Number.isInteger(i) && i>=pos && i<lines.length);
    out.push(...lines.slice(pos,i));
    const line=lines[i];
    if(op==='address') {
      const [,r,label]=/^adrp (x\d+), (Lbytes\d+)(?:@PAGE)?$/.exec(line);
      const mac=target==='macos-arm64';
      eq(line,'adrp '+r+', '+label+(mac?'@PAGE':''));
      eq(lines[i+1],'add '+r+', '+r+', '+(mac?label+'@PAGEOFF':':lo12:'+label));
      // Only inline byte literals precede the first section switch.
      // Constructor images can be in rodata or DATA_CONST, outside ADR reach.
      const end=lines.findIndex(x=>x.startsWith('.section'));
      assert(end===-1 || lines.indexOf(label+':')<end);
      assert(lines.length<=8000 && lines.includes(label+':'));
      eq(code,['adr '+r+', '+label]);
      pos=i+2;
    } else if(op==='pair') {
      const load=/^ldr (x\d+), \[(x\d+), #(\d+)\]$/;
      const [,a,base,n]=load.exec(line);
      const [,b,other,m]=load.exec(lines[i+1]);
      assert(a!==b && a!==base && base===other && +n>=8 && +n%8===0 && +m===+n+8 && +m<=64);
      eq(code,['ldp '+a+', '+b+', ['+base+', #'+n+']']);
      pos=i+2;
    } else if(op==='select') {
      const [,flag,id]=/^cbz (x\d+), LregionElse(\d+)$/.exec(line);
      const move=/^mov (x\d+), (x\d+|#[01])$/;
      const [,dest,a]=move.exec(lines[i+1]), [,other,b]=move.exec(lines[i+4]);
      const join='LregionJoin'+id, alt='LregionElse'+id;
      assert(dest===other && flagsDead(lines,i+7));
      eq(lines.slice(i+2,i+4),['b '+join,alt+':']);
      eq(lines.slice(i+5,i+7),['b '+join,join+':']);
      eq(lines.filter(x=>x.endsWith(' '+alt)),[line]);
      let selected;
      if(a==='#0' && b==='#1') selected='cset '+dest+', eq';
      else if(a==='#1' && b==='#0') selected='cset '+dest+', ne';
      else {
        assert(a.startsWith('x') && b.startsWith('x'));
        selected='csel '+dest+', '+a+', '+b+', ne';
      }
      eq(code,['cmp '+flag+', #0',selected,join+':']);
      pos=i+7;
    } else {
      eq(op,'fall');
      const [,label]=/^b (Lregion\w+)$/.exec(line);
      eq(lines[i+1],label+':');
      eq(code,[lines[i+1]]);
      pos=i+2;
    }
    out.push(...code);
  }
  return Buffer.from(out.concat(lines.slice(pos)).join('\n'));
}

function main([op,d,...rest]) {
  const read=f=>readFileSync(join(d,f));
  const put=(f,data)=>writeFileSync(join(d,f),data,{flag:'wx'});
  const part=read('part.s');
  if(op==='tokens') {
    put('tokens.json',JSON.stringify(part.toString().split('\n').map(line=>line.match(/[a-zA-Z0-9_]+/g)??[])));
    return;
  }
  const {target}=JSON.parse(read('decision.json'));
  const base=verify(read('artifact'),read('ordinary.s'),part,JSON.parse(read('bits.json')),target);
  assert(base.equals(read('selected.s')));
  const plans=JSON.parse(read('compact.json'));
  const candidate=rewrite(part,plans,target);
  const rename=b=>b.toString().replaceAll('Lstatic','LregionStatic').replaceAll('Lbytes','LregionBytes');
  const chunks=base.toString().split(rename(part));
  eq(chunks.length,2);
  const selected=Buffer.from(chunks.join(rename(candidate)));
  put('compact.s',selected);
  console.log(target,plans.length,digest(selected));
}
if(process.argv[1]===fileURLToPath(import.meta.url)) main(process.argv.slice(2));
