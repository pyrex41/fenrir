"""Pair ordinary and checked Fenrir routing on the existing HTTP corpus."""
import hashlib
import json
import os
from pathlib import Path
import platform
import random
import re
import runpy
import statistics
import subprocess
import sys
import time

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
HTTP = ROOT/'benchmarks/http'
NATIVE = ROOT/'runtime/native'
SOLO = 'solo5-arm64-spt'
MAC = 'macos-arm64'
ENV = dict(os.environ,FENRIR_NATIVE_BACKEND='shen',FENRIR_NATIVE_BUILD='1',FENRIR_REQUIRE_SHEN_TYPING='1')
BASE = ENV.get('FENRIR_SOLO5_IMAGE','fenrir-track1-solo5:38e0c348be23-arm64')
ROUNDS = 500
HELPERS = runpy.run_path(str(ROOT/'benchmarks/solo5-build-inputs.py'))
CPU = HELPERS['benchmark_cpu']()


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def command(*args, env=ENV, cwd=ROOT):
    p = subprocess.run(args,cwd=cwd,capture_output=True,text=True,env=env,stdin=subprocess.DEVNULL,timeout=240)
    if p.returncode:
        raise RuntimeError(f'{args[0]} failed at {cwd} with {p.returncode}\n{p.stderr[-1200:]}')
    return p.stdout.strip(),p.stderr


def bootstrap(ratios):
    rng = random.Random(1147)
    samples = sorted(statistics.median(rng.choices(ratios,k=len(ratios))) for _ in range(10000))
    return dict(paired_median=statistics.median(ratios),bootstrap95=[samples[249],samples[9749]])


def inputs():
    return {**HELPERS['shared_inputs'](),**{str(p.relative_to(ROOT)):sha(p) for p in [
        Path(__file__).resolve(),ROOT/'tools/aarch64/link-spt.sh',ROOT/'benchmarks/prover/timed-spt.c',
        *[HTTP/name for name in ['router.fen','service.fen','build-service.mjs','router-loop.h',
                                   'router-mac.c','check-router.py','measure-router-spt.py']]]}}


def measure(out,target,memory,image,pairs):
    d = out/target/memory
    d.mkdir(parents=True)
    cases = runpy.run_path(str(HTTP/'check-router.py'))['corpus']()
    header = runpy.run_path(str(HTTP/'measure-router-spt.py'))['corpus_header'](cases)
    # Static image objects have an immortal zero count. Mirror literal tags
    # and flag bytes in each layout rather than truncating a GC tag under RC.
    live = '11' if memory=='rc' else 'FEN_IMAGE_OBJECT'
    (d/'corpus.h').write_text(header.replace('UINT32_MAX','FEN_BYTE_LEAF_TAG').replace('FEN_IMAGE_OBJECT',live))
    (d/'router-loop.h').write_text((HTTP/'router-loop.h').read_text().replace('FEN_IMAGE_OBJECT',live))
    (d/'main.c').write_text('''#include "/src/runtime/native/heap.h"
#define fenrir_entry http_benchmark_entry
#include "/src/benchmarks/prover/timed-spt.c"
#include "router-loop.h"
''')
    su = ['docker','run','--rm','--network','none','--platform','linux/arm64','--cpuset-cpus',CPU,
          '--user',f'{os.getuid()}:{os.getgid()}','-v',f'{ROOT}:/src:ro','-v',f'{d}:/work','-w','/work',
          '-e','FENRIR_MEMORY='+memory,'--entrypoint','sh',image,'-ec']
    t = time.monotonic_ns()
    command('sh',ROOT/'frontend/fenrir.sh','emit','service.fen',d/'artifact',cwd=HTTP)
    frontend_ns = time.monotonic_ns()-t
    builds = {}
    for name in ['ordinary','required']:
        proof = d/(name+'-proof')
        env = dict(ENV,FENRIR_MEMORY=memory,FENRIR_SCAN=name,FENRIR_SCAN_EVIDENCE=str(proof))
        t = time.monotonic_ns()
        command('node',HTTP/'build-service.mjs',d/'artifact',d/(name+'.s'),target,env=env)
        lowering = time.monotonic_ns()-t
        if name=='required':
            command(ROOT/'bin/fenrir','verify-scan',proof)
            cert = json.loads((proof/'decision.json').read_bytes())
            require({s['name'] for s in cert['scans']}=={'path-end','value-end'},'missing specialization')
            require((proof/'ordinary.s').read_bytes()==(d/'ordinary.s').read_bytes(),'unmatched ordinary builds')
        require((proof/'selected.s').read_bytes()==(d/(name+'.s')).read_bytes(),'changed chosen assembly')
        t = time.monotonic_ns()
        if target==MAC:
            flags = ['-DFEN_MEM_RC'] if memory=='rc' else []
            # Use the layout-specific loop header from the generated corpus.
            (d/'main-mac.c').write_bytes((HTTP/'router-mac.c').read_bytes())
            command('clang','-O2','-arch','arm64',*flags,'-I',NATIVE,name+'.s','main-mac.c',
                    NATIVE/'heap.c',NATIVE/'managed.c','-o',name,cwd=d)
        else:
            command(*su,'export PATH=/opt/solo5-install/bin:$PATH FENRIR_SOLO5_MAIN=/work/main.c; '
                        'sh /src/tools/aarch64/link-spt.sh "$1.s" "$1"','sh',name)
        builds[name]=dict(lowering_including_check_ns=lowering,
                          validation_ms=float((proof/'validation-ms.txt').read_text()),
                          link_ns=time.monotonic_ns()-t,image=sha(d/name),assembly=sha(d/(name+'.s')))
    samples=[]
    for i in range(1+pairs):
        order=['ordinary','required'] if i%2 else ['required','ordinary']
        sample=dict(order=order,ns={},peak_rss_bytes={})
        for name in order:
            if target==MAC:
                output,stderr=command('/usr/bin/time','-l',d/name,str(ROUNDS),cwd=d)
                valid,elapsed=map(int,output.split())
                peak=int(re.search(r'(\d+)\s+maximum resident set size',stderr)[1])
            else:
                output,_=command(*su,'/usr/bin/time -f %M -o /tmp/rss /opt/solo5-install/bin/solo5-spt "$1" '
                                    '--solo5:quiet "$2"; cat /tmp/rss','sh',name,str(ROUNDS))
                valid,elapsed,kib=map(int,output.split())
                peak=kib*1024
            require(valid==len(cases)*ROUNDS and elapsed>0 and peak>0,'incorrect guest work or measurement')
            sample['ns'][name]=elapsed
            sample['peak_rss_bytes'][name]=peak
        if i==0:
            warmup=sample
        else:
            samples.append(sample)
    stats={key:bootstrap([s[key]['required']/s[key]['ordinary'] for s in samples])
           for key in ['ns','peak_rss_bytes']}
    result=dict(target=target,mode=memory,cpu=CPU if target==SOLO else 'host scheduler',
        rounds=ROUNDS,heads=len(cases),bytes_per_round=sum(len(x) for x,_ in cases),frontend_ns=frontend_ns,
        scope='internal monotonic time through four output checks per call, process peak RSS including tender on Solo5',
        builds=builds,artifact_sha256=sha(d/'artifact'),corpus_header_sha256=sha(d/'corpus.h'),
        warmup=warmup,samples=samples,checked_over_ordinary=stats)
    (d/'report.json').write_text(json.dumps(result,indent=2)+'\n')
    print(target,memory,stats['ns'],flush=True)
    return result


def main():
    out=Path(sys.argv[1]).resolve()
    pairs=int(sys.argv[2]) if len(sys.argv)>2 else 12
    require(10<=pairs<=100 and pairs%2==0,'choose an even 10..100 pairs')
    require(platform.system()=='Darwin' and platform.machine()=='arm64','Apple Silicon host required')
    out.mkdir(parents=True)
    os.environ['FENRIR_NATIVE_BACKEND']='shen'
    initial=inputs()
    image=command('docker','image','inspect','--format','{{.Id}}',BASE)[0]
    report=dict(os=platform.platform(),hardware=command('sysctl','-n','hw.model')[0],image=image,inputs=initial,
        jit=sha(Path(ENV['FENRIR_SHEN_JIT'])/'bin/shen-jit'),clang=command('clang','--version')[0].splitlines()[0],
        runs=[measure(out,target,mode,image,pairs) for target in (MAC,SOLO) for mode in ('rc','gc')])
    require(initial==inputs(),'sources changed during run')
    (out/'report.json').write_text(json.dumps(report,indent=2)+'\n')


if __name__=='__main__':
    main()
