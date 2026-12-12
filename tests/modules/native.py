"""Re-elaborate, run the Shen model, build fresh workers, record and replay."""
import base64
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
LIB = ROOT/'examples/modules'
PROVER = ROOT/'benchmarks/prover'
CLI = ROOT/'bin/fenrir'
CORPUS = (PROVER/'corpus-v1.txt').read_text().splitlines()
INPUTS = {'dispatcher':['0','9223372036854775807'],'laws':['0'],'prover':list(map(str,range(len(CORPUS))))}
TARGETS = ('macos-arm64','solo5-arm64-spt')


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def invoke(cwd,*args,env=None,stdin=''):
    p = subprocess.run(args,cwd=cwd,capture_output=True,text=True,input=stdin,env=env,timeout=360)
    if p.returncode:
        raise RuntimeError(f'{args} exited {p.returncode}\n{p.stdout[-700:]}\n{p.stderr[-700:]}')
    return p.stdout


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check(client, rows):
    require([r['input'] for r in rows]==INPUTS[client],'model input coverage')
    observed = [r['observation'] for r in rows]
    if client=='laws':
        require(observed==[dict(exit='0',lines=['emit "order": 22','emit "order": 33',
                '(tuple 11 11 22 33 -1)'])],'FIFO or persistence law violated')
    elif client=='dispatcher':
        ready = [f'emit "ready": {i}' for i in (41,43,44)]
        jobs = [f'emit "dispatch": (tuple {t} {i})' for t,i in ((0,41),(1,43),(0,44))]
        require(observed==[dict(exit='0',lines=ready+jobs+['3']),
                           dict(exit='1',lines=ready+jobs[:1]+['trap: Overflow'])],'job order or trap')
    else:
        results = []
        for case, obs in zip(CORPUS,observed,strict=True):
            name, kind, budget, *_ = case.split()
            require(obs['exit']=='0','prover trap')
            *events, answer = obs['lines']
            expected = ['emit "polarity": false']
            if kind=='exhausted':
                require(answer=='Exhausted',name)
                witness, left = '-',0
            elif kind=='proof':
                expected += ['emit "verified": true','emit "extended": false']
                tape,left = re.fullmatch(r'\(Proof #x([0-9a-f]+) (\d+)\)',answer).groups()
                witness = bytes.fromhex(tape).decode('ascii')
            else:
                witness,left = re.fullmatch(r'\(Model (\d+) (\d+)\)',answer).groups()
            require(events==expected,name+' events')
            results.append(f'{name} {kind} {int(budget)-int(left)} {witness}')
        invoke(ROOT,sys.executable,PROVER/'verify.py',PROVER/'corpus-v1.txt',stdin='\n'.join(results)+'\n')
    return observed


def model(folder,client,impl):
    params = [CLI,'elaborate',LIB/'queue.fni',LIB/(impl+'.fnm'),LIB/(client+'.fen')]
    if not folder.exists():
        invoke(ROOT,*params,'-o',folder)
    invoke(ROOT,*params,'--replay',folder)
    data = json.loads(invoke(folder,'node',ROOT/'tests/modules/model.mjs',*INPUTS[client]))
    observed = check(client,data['results'])
    print('MODEL',client,impl,[r['steps'] for r in data['results']],flush=True)
    return data,observed


def exercise(folder,target,mode,model):
    env = dict(os.environ,FENRIR_REQUIRE_SHEN_TYPING='1',FENRIR_NATIVE_BACKEND='shen',
               FENRIR_MEMORY=mode,FENRIR_RC_CHECK='1' if mode=='rc' else '0')
    def run(*args):
        return invoke(folder,CLI,*args,env=env)
    work = folder/target/mode
    work.mkdir(parents=True)
    image = work/'image'
    built = run('build','--target',target,'solution.fen','-o',image)
    claim = json.loads((folder/'module.json').read_bytes())['claim']
    require(image.stat().st_size>0 and 'artifact sha256 '+claim['artifact_sha256'] in built,'different artifact')
    for row in model['results']:
        x = row['input']
        f = work/(x+'.json')
        run('record',target,image,x,f)
        data=json.loads(f.read_bytes())
        require(data['image_sha256']==sha(image) and data['target']==target and data['input']==x,'receipt identity')
        lines = base64.b64decode(data['observations'],validate=True).decode().splitlines()
        obs = row['observation']
        if obs['exit']=='1':
            require(re.fullmatch(r'trap at: .+:[1-9]\d*:[1-9]\d*',lines[-1]),'missing trap location')
            lines.pop()
        require(obs==dict(exit=str(data['exit_status']),lines=lines),f'{f} diverged {lines} vs {obs}')
        run('replay',image,f)
    print('MATCH',folder.name,target,mode,len(model['results']),flush=True)


def main():
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True,exist_ok=True)
    targets = sys.argv[2:] or TARGETS
    require(all(t in TARGETS for t in targets),'unknown platform')
    for client in INPUTS:
        previous = None
        for impl in ('list','banked'):
            folder = out/(impl+'-'+client)
            data,observed = model(folder,client,impl)
            require(previous is None or previous==observed,'implementations disagree')
            previous = observed
            data.update(runner=sha(Path(__file__)),corpus=sha(PROVER/'corpus-v1.txt'),
                        verifier=sha(PROVER/'verify.py'),fuel='100000')
            (folder/'model.json').write_text(json.dumps(data,sort_keys=True,indent=2)+'\n')
            for target in targets:
                for mode in ('rc','gc'):
                    exercise(folder,target,mode,data)


if __name__=='__main__':
    main()
