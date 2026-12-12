"""Black-box native mutation and reduction campaign, run at the repository root."""
import argparse
import hashlib
import itertools
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
CLI = ROOT / 'bin/fenrir'
BASE = '656c5c6199bca9ea53cba5749f20af70b36b1c62'


def invoke(*args, expect=(0,), timeout=150):
    p = subprocess.run(args, text=True, capture_output=True, timeout=timeout, stdin=subprocess.DEVNULL,
                       env={**os.environ, 'FENRIR_MEMORY': 'rc', 'FENRIR_RC_CHECK': '0',
                            'FENRIR_REQUIRE_SHEN_TYPING': '1', 'FENRIR_NATIVE_BACKEND': 'shen'})
    if p.returncode not in expect:
        raise RuntimeError(f'{args} exited {p.returncode}\n{p.stdout[-500:]}\n{p.stderr[-800:]}')
    return p.stdout.strip()


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def candidate(work, defect):
    # The compiler and profile are held fixed. Swap only the C runtime.
    tree = work / defect
    tree.mkdir()
    for part in ['bin', 'frontend', 'models', 'harness', 'tools', 'typing', 'backends', 'spec']:
        (tree / part).symlink_to(ROOT / part, target_is_directory=True)
    runtime = tree / 'runtime/native'
    if defect == 'channel':
        files = invoke('git','-C',ROOT,'ls-tree', '-r', '--name-only', BASE, 'runtime/native').splitlines()
        for file in files:
            path = tree / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(subprocess.check_output(['git','-C',ROOT,'show', BASE+':'+file], timeout=30))
    else:
        shutil.copytree(ROOT / 'runtime/native', runtime)
        path = runtime / 'scheduler.c'
        text = path.read_text()
        line = '    cancel_children(scope);\n    reschedule(scheduler);'
        if text.count(line) != 1:
            raise ValueError('scope abort mutation site changed')
        path.write_text(text.replace(line, '    reschedule(scheduler);'))
    return tree / 'bin/fenrir'


def channels(capacity, first, early, child, both=True, blocked=False):
    second = 'a' if first == 'b' else 'b'
    actions = ['(send a 11)', '(send b 22)']
    if blocked:
        actions.extend(['(send a 33)'] * capacity)
    if early:
        actions.append('(close a)')
    if child:
        actions.append('(await (spawn (lambda (_ : Unit) (do yield 7))))')
    if both:
        end = f'(match (receive {second}) ((Item y) -> x) (End -> -2))'
    else:
        end = f'(do (close {second}) x)'
    actions.append(f'(match (receive {first}) ((Item x) -> {end}) (End -> -1))')
    return (f'(define main {{I64 --> I64}}\n  n -> (let a (channel I64 {capacity})\n'
            f'            b (channel I64 {capacity})\n         (do ' + '\n             '.join(actions) + ')))\n')


def run(args, work):
    out = args.output
    out.mkdir(parents=True)
    jit = Path(os.environ['FENRIR_SHEN_JIT'])
    proposals = work / 'proposals.json'
    invoke(jit/'bin/shen-jit', 'script', ROOT/'harness/counterexample.shen', jit/'lib', ROOT, proposals, timeout=10)
    generated = json.loads(proposals.read_text())
    forward = generated.pop('forward')
    directed = generated.pop('backward')
    if any(int(v) > 2000 for v in generated.values()) or len(forward) != 64:
        raise ValueError('generator budget exceeded')
    forward = [row for row in forward if int(row['nodes']) <= 40]
    if any(row['program']['slice'] != 'TC1-H2' for row in forward):
        raise ValueError('re-evaluate forward reachability')
    report = dict(revision=invoke('git','-C',ROOT,'rev-parse', 'HEAD'), target=args.target, memory='rc',
                  jit=digest(jit/'bin/shen-jit'), node=invoke('node', '--version'), original_runtime=BASE,
                  generator=dict(**generated, max_cases=64, max_nodes=40, max_ms=2000, inverse_depth=5,
                                 forward_in_budget=len(forward), forward_C1=0, directed=len(directed)),
                  trials=[], witnesses={})
    rows = report['trials']

    def save():
        (out/'report.json').write_text(json.dumps(report, indent=2)+'\n')

    def check(source, label, compiler=None):
        start = time.monotonic()
        src = work / 'case.fen'
        src.write_text(source)
        folder = work / 'trial'
        if folder.exists():
            shutil.rmtree(folder)
        command = [CLI, 'compare', '--target', args.target, src.name, '-o', folder, '--paths', '256']
        image = folder/'image'
        if compiler:
            image = work/'control'
            invoke(compiler, 'build', '--target', args.target, src.name, '-o', image)
            command.extend(['--image', image])
        invoke(*command, expect=(0, 1))
        data = json.loads((folder/'comparison.json').read_text())
        result = data['verdict']
        exp = data['exploration']
        if not exp['complete']:
            raise ValueError('incomplete campaign exploration')
        artifact = data['bundle']['artifact']
        nodes = len(artifact['source_map']) - len(artifact['functions'])
        row = dict(label=label, nodes=nodes, source=digest(src), artifact=exp['artifact_sha256'], image=digest(image),
                   paths=exp['completed_paths'], coverage={k:v['paths'] for k,v in exp['coverage'].items()},
                   elapsed_ms=round(1000*(time.monotonic()-start)),
                   verdict=result['verdict'], first=result.get('first'))
        rows.append(row)
        print(label, nodes, row['verdict'], row['first'], flush=True)
        save()
        return row, exp, image

    def retain(label, source, image, status):
        dest = out/label
        dest.mkdir()
        (dest/'case.fen').write_text(source)
        for name in ['comparison.json', 'receipt.json']:
            shutil.copyfile(work/'trial'/name, dest/name)
        replay = invoke(CLI, 'compare', '--replay', dest, '--image', image, expect=(status,))
        if 'Reproduced model and native' not in replay:
            raise ValueError('replay did not complete')

    for defect in ['channel','cancel']:
        mutant = candidate(work, defect)
        start = time.monotonic()
        initial = channels(2, 'b', True, True) if defect=='channel' else directed[0]
        # Add a removable pure context to the backwards-generated candidate.
        if defect=='cancel':
            initial = initial.replace('n -> (let', 'n -> (do (+ n 1) (let').rstrip()+')\n'
        row, exp, image = check(initial, defect+'-seed', mutant)
        first = row['first']
        if defect == 'channel':
            if first != dict(index='0', actual='11', permitted=['22']):
                raise ValueError('no cross-handle observation')
            proposals = [channels(2,'b',True,False),channels(2,'b',False,False),
                         channels(2,'b',False,False,False),channels(1,'b',False,False,False)]
        else:
            if not first or not first['actual'].startswith('deadlock:') or not any('after' in line for line in first['permitted']):
                raise ValueError('did not detect the lost cancellation')
            proposals = directed + [directed[-1].replace('(do yield (perform Stop stop n))','(perform Stop stop n)')]
        if row['nodes']>40:
            raise ValueError('seed outside size bound')
        info = dict(first_ms=round(1000*(time.monotonic()-start)), initial_nodes=row['nodes'])
        report['witnesses'][defect] = info
        best, size = initial, row['nodes']
        for i, source in enumerate(proposals):
            row, exp, image = check(source, defect+'-reduce-'+str(i), mutant)
            if row['first']!=first or row['nodes']>size:
                continue
            if defect=='channel' and source.count('(channel I64')!=2:
                continue
            if defect=='cancel' and 'receive_removed_before_abandon' not in exp['coverage']:
                continue
            best, size = source, row['nodes']
        info['reduced_nodes']=size
        if size>=info['initial_nodes']:
            raise ValueError('reduction failed')
        row, exp, image = check(best, defect+'-red', mutant)
        if row['first']!=first:
            raise ValueError('unstable counterexample')
        retain(defect+'-red',best,image,1)
        row, exp, image = check(best, defect+'-fixed')
        if row['verdict']!='MATCH':
            raise ValueError('repair does not match')
        retain(defect+'-fixed',best,image,0)
    if args.family:
        for cap,first,early,child in itertools.product([1,2],'ab',[False,True],[False,True]):
            row,exp,_=check(channels(cap,first,early,child),f'cap{cap}-{first}-close{int(early)}-child{int(child)}')
            if row['verdict']!='MATCH' or exp['witnesses'][0]['observation']['lines']!=[{'a':'11','b':'22'}[first]]:
                raise ValueError('channel family failure')
        for cap in (1,2):
            row,exp,_=check(channels(cap,'a',False,False,blocked=True),f'blocked-{cap}')
            if row['verdict']!='MATCH' or not exp['witnesses'][0]['observation']['lines'][0].startswith('deadlock:'):
                raise ValueError('expected blocked sender')
    report['status']='PASS'
    save()


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('target',choices=['macos-arm64','solo5-arm64-spt'])
    parser.add_argument('output',type=Path)
    parser.add_argument('--family',action='store_true')
    args=parser.parse_args()
    args.output=args.output.resolve()
    os.chdir(ROOT)
    with tempfile.TemporaryDirectory() as temp:
        # The module and source-map filename should remain stable across runs.
        work=Path(temp)
        (work/'case.fen').touch()
        os.chdir(work)
        run(args,work)
