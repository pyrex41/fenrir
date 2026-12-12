"""Paired RC construction benchmark. Run the native control campaign first."""
import json
import os
from pathlib import Path
import platform
import re
import sys
import time

from scan import BASE, CPU, ENV, HELPERS, MAC, NATIVE, ROOT, SOLO, bootstrap, command, require, sha

HERE = Path(__file__).resolve().parent
SOURCE = ROOT/'examples/optimization/rebuild.fen'
ROUNDS = 2000000


def sources():
    paths = [SOURCE, HERE/'reuse.c', HERE/'reuse.py', HERE/'scan.py',
             ROOT/'tools/aarch64/link-spt.sh', ROOT/'benchmarks/solo5-build-inputs.py']
    return {**HELPERS['shared_inputs'](), **{str(p.relative_to(ROOT)): sha(p) for p in paths}}


def measure(out, target, image):
    d = out/target
    d.mkdir()
    su = ['docker','run','--rm','--network','none','--platform','linux/arm64','--cpuset-cpus',CPU,
          '--user',f'{os.getuid()}:{os.getgid()}','-v',f'{ROOT}:/src:ro','-v',f'{d}:/work','-w','/work',
          '-e','FENRIR_MEMORY=rc','--entrypoint','sh',image,'-ec']
    command('sh',ROOT/'frontend/fenrir.sh','emit',SOURCE.relative_to(ROOT),d/'artifact')
    builds = {}
    for mode in ['ordinary','required']:
        proof = d/'proof'
        asm = d/(mode+'.s')
        env = dict(ENV,FENRIR_MEMORY='rc',FENRIR_REUSE=mode,FENRIR_REUSE_EVIDENCE=str(proof))
        t = time.monotonic_ns()
        command('sh',ROOT/'harness/emit-arm64.sh',target,d/'artifact',asm,'--application',env=env)
        lowering = time.monotonic_ns()-t
        if mode == 'required':
            command(ROOT/'bin/fenrir','verify-reuse',proof)
            record = json.loads((proof/'decision.json').read_text())
            require([f['name'] for f in record['functions']] == ['bump'], 'missing bump')
            require(sha(asm) == record['selected'] and sha(d/'ordinary.s') == record['ordinary'],
                    'unstable lowering')
        if target == MAC:
            command('clang','-O2','-DFEN_MEM_RC','-arch','arm64',asm,HERE/'reuse.c',
                    NATIVE/'heap.c',NATIVE/'managed.c','-o',d/mode)
        else:
            command(*su,'export PATH=/opt/solo5-install/bin:$PATH '
                        'FENRIR_SOLO5_MAIN=/src/benchmarks/optimization/reuse.c; '
                        'sh /src/tools/aarch64/link-spt.sh "$1.s" "$1"','sh',mode)
        builds[mode] = dict(assembly=sha(asm),image=sha(d/mode),lowering_ns=lowering)
    samples = []
    for i in range(13):
        order = ['ordinary','required'] if i%2 else ['required','ordinary']
        row = dict(order=order,ns={},peak_rss_bytes={})
        for mode in order:
            if target == MAC:
                output,err = command('/usr/bin/time','-l',d/mode,str(ROUNDS),cwd=d)
                valid,elapsed = map(int,output.split())
                peak = int(re.search(r'(\d+)\s+maximum resident set size',err)[1])
            else:
                output,_ = command(*su,'/usr/bin/time -f %M -o /tmp/rss /opt/solo5-install/bin/solo5-spt "$1" '
                                   '--solo5:quiet "$2"; cat /tmp/rss','sh',mode,str(ROUNDS))
                valid,elapsed,kib = map(int,output.split())
                peak = kib*1024
            require(valid == ROUNDS and min(elapsed,peak)>0,'incomplete or incorrect benchmark')
            row['ns'][mode] = elapsed
            row['peak_rss_bytes'][mode] = peak
        samples.append(row)
    warmup = samples.pop(0)
    stats = {k:bootstrap([s[k]['required']/s[k]['ordinary'] for s in samples])
             for k in ['ns','peak_rss_bytes']}
    print(target,stats['ns'],flush=True)
    return dict(target=target,mode='rc',rounds=ROUNDS,cpu=CPU if target==SOLO else 'host scheduler',
                check_ms=json.loads((proof/'time.json').read_text())['check_ms'],builds=builds,
                artifact=sha(d/'artifact'),warmup=warmup,samples=samples,checked_over_ordinary=stats)


def main():
    require(platform.system()=='Darwin' and platform.machine()=='arm64','Apple Silicon host required')
    os.environ['FENRIR_NATIVE_BACKEND'] = 'shen'
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True)
    initial = sources()
    image = command('docker','image','inspect','--format','{{.Id}}',BASE)[0]
    report = dict(os=platform.platform(),hardware=command('sysctl','-n','hw.model')[0],image=image,inputs=initial,
                  jit=sha(Path(ENV['FENRIR_SHEN_JIT'])/'bin/shen-jit'),clang=command('clang','--version')[0].splitlines()[0],
                  runs=[measure(out,target,image) for target in (MAC,SOLO)])
    require(initial==sources(),'sources changed during run')
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':
    main()
