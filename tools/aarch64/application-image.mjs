import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync} from 'node:fs';
import {validatePureCallArtifact} from '../tc0/pure-call-artifact.mjs';

export function shenApplication(input, output, target, exports, operations = []) {
  execFileSync('sh', [fileURLToPath(new URL('../../harness/emit-arm64.sh', import.meta.url)),
    target, input, output, '--application', JSON.stringify([...exports]), JSON.stringify(operations)], {stdio: 'inherit'});
}

export async function buildApplication(input, output, target, exports) {
  const raw=readFileSync(input);
  const {artifact, codes} = validatePureCallArtifact(raw, ['int', '0'], {maxNodes: 2000});
  for (const [name, symbol] of exports) {
    if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(symbol) || !artifact.functions.some(f => f.name === name))
      throw Error('invalid native export ' + name);
  }
  switch (process.env.FENRIR_NATIVE_BACKEND ?? 'shen') {
    case 'shen': {
      // The cheap shape test only avoids starting the proposers for
      // unrelated programs. Every selected loop is independently checked.
      const passes=[];
      if (process.env.FENRIR_SPAN_EVIDENCE || process.env.FENRIR_SPAN_LOOP ||
          artifact.functions.some(({argument_type:t})=>Array.isArray(t) &&
            t[0]==='Tuple' && t[1]==='I64' && t[2]==='Bytes' && t[3]==='I64' && t[4]?.[0]==='Data'))
        passes.push('span-loop');
      if (process.env.FENRIR_PREFIX_EVIDENCE || process.env.FENRIR_PREFIX ||
          artifact.functions.some(({argument_type:t})=>Array.isArray(t) &&
            t.length===6 && t[0]==='Tuple' && t[1]==='Bytes' && t[2]==='I64' &&
            t[3]==='Bytes' && t[4]==='I64' && t[5]==='Bool'))
        passes.push('prefix');
      if (passes.length) {
        const stage=mkdtempSync(output+'.loop.');
        try {
          const privateInput=stage+'/artifact', temporary=stage+'/program.s';
          writeFileSync(privateInput,raw);
          shenApplication(privateInput,temporary,target,exports);
          for (const pass of passes) {
            execFileSync('sh',[fileURLToPath(new URL('../../harness/'+pass+'.sh',import.meta.url)),
              target,privateInput,temporary],{stdio:'inherit'});
          }
          renameSync(temporary,output);
        } finally {
          rmSync(stage,{recursive:true,force:true});
        }
      } else shenApplication(input,output,target,exports);
      break;
    }
    case 'javascript': {
      if (process.env.FENRIR_PREFIX==='required' || process.env.FENRIR_PREFIX_EVIDENCE)
        throw Error('prefix validation requires the Shen backend');
      if (process.env.FENRIR_SPAN_LOOP==='required' || process.env.FENRIR_SPAN_EVIDENCE)
        throw Error('span validation requires the Shen backend');
      const {managedImage} = await import('./managed-image.mjs');
      writeFileSync(output, managedImage(artifact, target === 'solo5-arm64-spt' ? '' : '_', codes, exports));
      break;
    }
    default: throw Error('unknown native backend ' + process.env.FENRIR_NATIVE_BACKEND);
  }
}
