"""Exhaust both finite labeled graphs, compare all edges, retain shortest controls."""
from collections import deque
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
JIT = Path(os.environ['FENRIR_SHEN_JIT']).resolve()
MAUDE = os.environ.get('MAUDE') or shutil.which('maude')
START = ('cold', 'none', 'cold', 'none', 'empty', 'empty')
CASES = {'same': 'same', 'changed': 'changedDigest', 'foreign': 'changedTenant'}


def run(command, stdin=''):
    with tempfile.TemporaryFile() as log:
        subprocess.run(command, cwd=ROOT, input=stdin, text=True, stdout=log,
                       stderr=subprocess.STDOUT, timeout=90, check=True)
        if log.tell() > 4*1024*1024:
            raise ValueError('graph output too large')
        log.seek(0)
        text = log.read().decode()
    if 'Warning:' in text or 'uncaught error' in text:
        raise ValueError(text[-500:])
    return text


def insert(graph, before, event, after):
    key = tuple(before), event
    if len(before) != 6 or len(after) != 6 or key in graph:
        raise ValueError(f'malformed or duplicate edge {key}')
    graph[key] = tuple(after)


def shen(case, mode):
    log = run([JIT/'bin/shen-jit', 'script', HERE/'wait-graph.shen', JIT/'lib', ROOT, mode, case])
    if not log.rstrip().endswith('COMPLETE'):
        raise ValueError('incomplete Shen enumeration')
    result = {}
    for line in log.splitlines():
        if line.startswith('EDGE '):
            insert(result, *json.loads(line[5:]))
    answer, = [json.loads(line[6:]) for line in log.splitlines() if line.startswith('QUERY ')]
    return result, answer


def maude(case):
    k = CASES[case]
    query = f'search initial({k}) =>* via({k},S:State,E:Action,I:Nat,T:State) .\nquit\n'
    log = run([MAUDE, '-no-banner', '-no-advise', '-batch', HERE/'wait.maude'], query)
    if 'No more solutions.' not in log:
        raise ValueError('incomplete Maude enumeration')
    result = {}
    for block in re.split(r'\nSolution \d+ \(state \d+\)\n', log)[1:]:
        before, after = re.findall(r'^[ST] --> st\(([^)]*)\)', block, re.M)
        event, actor = re.findall(r'^[EI] --> (\w+)$', block, re.M)
        if (actor == '2') != (event == 'restart'):
            raise ValueError('wrong actor')
        label = event if actor == '2' else event+actor
        insert(result, re.split(r',\s*', before), label, re.split(r',\s*', after))
    if len(result) != log.count('\nSolution '):
        raise ValueError('unparsed solution')
    return result


def paths(graph):
    outgoing = {}
    for (s, e), t in graph.items():
        outgoing.setdefault(s, []).append((e, t))
    reached = {START: []}
    work = deque([START])
    while work:
        state = work.popleft()
        for event, successor in sorted(outgoing.get(state, [])):
            if successor not in reached:
                reached[successor] = reached[state]+[event]
                work.append(successor)
    if not graph or not outgoing.keys() <= reached.keys():
        raise ValueError('unreachable rows or empty graph')
    return reached


def difference(spec, candidate):
    reached = paths(spec)
    rows = [key for key in spec.keys() | candidate.keys()
            if key[0] in reached and spec.get(key) != candidate.get(key)]
    if not rows:
        raise ValueError('mutant survived')
    key = min(rows, key=lambda p: (len(reached[p[0]]), reached[p[0]]+[p[1]]))
    return dict(schedule=reached[key[0]]+[key[1]], before=key[0], expected=spec.get(key), actual=candidate.get(key))


def walk(graph, seq):
    state = START
    history = [state]
    for event in seq:
        state = graph[state, event]
        history.append(state)
    return dict(schedule=seq, states=history)


def shortest_after(graph,cut):
    reached = {cut}
    queue = deque([(cut,0)])
    while queue:
        state, distance = queue.popleft()
        if state[4] == 'twice':
            return distance
        for (s,_), t in graph.items():
            if s == state and t not in reached:
                reached.add(t)
                queue.append((t,distance+1))
    raise ValueError('no duplicate reachable')


def sha(b):
    return hashlib.sha256(b).hexdigest()


def main():
    report = dict(contract='fenrir-wait/1', jit=sha((JIT/'bin/shen-jit').read_bytes()),
                  maude=run([MAUDE, '--version']).strip(), graphs={}, controls={},
                  sources={str(path.relative_to(ROOT)):sha(path.read_bytes()) for path in [
                      ROOT/'models/service/accepted-job.shen',ROOT/'models/service/wait.shen',
                      HERE/'wait-graph.shen', HERE/'wait.maude', Path(__file__).resolve()]})
    for case in CASES:
        graph, answer = shen(case, 'correct')
        if answer != ['UNKNOWN']:
            raise ValueError('unexpected duplicate-job history')
        other = maude(case)
        if graph != other:
            raise ValueError(difference(graph, other))
        states = paths(graph)
        for s in states:
            if s[4] == 'twice' or s[5] == 'twice' or 'leaked' in s or 'premature' in s:
                raise ValueError('invariant failed')
        history = walk(graph,['register0','dispatch0','commit0','restart',
                              'register1','dispatch1','commit1','reply1','duplicate1'])
        outcome = history['states'][-1]
        if outcome[:4] != ('lost','none','sealed','conflict' if case == 'changed' else 'accepted') or \
                outcome[4:] != ('original','original' if case == 'foreign' else 'empty'):
            raise ValueError('wrong response or store on retry')
        canonical = json.dumps(sorted(graph.items()), separators=(',',':')).encode()
        report['graphs'][case] = dict(states=len(states), edges=len(graph), sha256=sha(canonical), history=history)
        if case == 'same':
            for mode in ('repeat','leak','early'):
                mutant, query = shen(case,mode)
                report['controls'][mode] = difference(graph,mutant)
                if mode == 'repeat':
                    if query[0] != 'WITNESS':
                        raise ValueError('failed to synthesize lost receipt counterexample')
                    witness = walk(mutant,query[1])
                    cut = ('lost','none','cold','none','original','empty')
                    if cut not in witness['states'] or witness['states'][-1][4] != 'twice':
                        raise ValueError('false retry witness')
                    # Independently verify shortest distance via the required state.
                    remaining = shortest_after(mutant,cut)
                    if len(query[1]) != len(paths(mutant)[cut]) + remaining:
                        raise ValueError('non-minimal retry witness')
                    fixed = walk(other,query[1])
                    if fixed['states'][-1][4:] != ('original','empty'):
                        raise ValueError('wrong durable result on replay')
                    report['retry_query'] = dict(correct=answer,mutant=witness,repaired=fixed)
            for key, seq in {
                'before_dispatch':['register0','cancel0'],
                'cancel_first':['register0','dispatch0','cancel0','commit0'],
                'commit_first':['register0','dispatch0','commit0','cancel0'],
                'worker_kill':['register0','dispatch0','commit0','kill0'],
                'reply_first':['register0','dispatch0','commit0','reply0'],
            }.items():
                suffix = ['register1','dispatch1','commit1']
                if key in ('cancel_first','commit_first'):
                    suffix.append('reply0')
                h = walk(graph,seq+suffix+['reply1'])
                if h['states'][-1][2:] != ('answered','accepted','original','empty'):
                    raise ValueError('lost or duplicated retry')
                report['graphs'][case][key] = h
    print(json.dumps(report,indent=2,sort_keys=True))


if __name__ == '__main__':
    main()
