"""Paired guarded arithmetic experiment on an authenticated attribution build."""
import argparse
import json
import os
from pathlib import Path
import platform
import re
import shutil
import sys
import time

sys.dont_write_bytecode = True
from prover import ROOT, HERE, ROUNDS, SHARED, command, docker, sha, interval, sources

CHECK = ROOT/"tools/aarch64/check-bitset.mjs"
PROPOSE = ROOT/"backends/arm64/bitset.shen"
PROBE = HERE/"bit-probe.c"
NAMES = ("ordinary","selected")
JIT = Path(os.environ["FENRIR_SHEN_JIT"])/"bin/shen-jit"


def link(d, image, mode, target):
    env = dict(os.environ,FENRIR_MEMORY=mode)
    if target == "macos-arm64":
        flags = ["-DFEN_MEM_RC"] if mode=="rc" else []
        for name in NAMES:
            for suffix, timer in [("mac", HERE/"timed.c"), ("probe", PROBE)]:
                command("clang","-arch","arm64","-O2",*flags,timer,
                        name+(".s" if suffix=="mac" else ".alias.s"),
                        ROOT/"runtime/native/heap.c", ROOT/"runtime/native/managed.c",
                        "-o",name+"."+suffix, cwd=d)
        return [command(d/(name+".probe")) for name in NAMES]
    command("docker","run","--rm","--network","none","--platform","linux/arm64",
            "--user",f"{os.getuid()}:{os.getgid()}","-e","FENRIR_MEMORY","-v",f"{ROOT}:/src:ro",
            "-v",f"{d}:/work","-w","/work","--entrypoint","sh",image,"-ec",'''
export PATH=/opt/solo5-install/bin:$PATH
for name in ordinary selected; do
    FENRIR_SOLO5_MAIN=/src/benchmarks/prover/timed-spt.c sh /src/tools/aarch64/link-spt.sh "$name.s" "$name.spt"
    FENRIR_SOLO5_MAIN=/src/benchmarks/attribution/bit-probe.c sh /src/tools/aarch64/link-spt.sh "$name.alias.s" "$name-test.spt"
done''',env=env)
    return docker(d,image,"run","spt","ordinary-test","0","selected-test","0").splitlines(keepends=True)


def prepare(src, d, image, lane, mode, target, info):
    d.mkdir(parents=True)
    suffix = ".darwin.s" if target=="macos-arm64" else ".s"
    for source, name in [("artifact","artifact.json"),(mode+suffix,"ordinary.s")]:
        shutil.copyfile(src/source,d/name)
        if sha(d/name) != info["files"][source][0]:
            raise ValueError("changed build input")
    start=time.monotonic_ns()
    command(JIT,"script",PROPOSE,JIT.parents[1]/"lib",d/"artifact.json",d/"proposal.json")
    proposed=time.monotonic_ns()
    command("node",CHECK,"select",d,target,mode,"required")
    checked=time.monotonic_ns()
    command("node",CHECK,"replay",d)
    plans=json.loads((d/"proposal.json").read_bytes())
    if [p["kind"] for p in plans]!=["test","insert"]:
        raise ValueError("expected one test and one insertion")
    # Probe only. Export ordinary boxed functions without altering either timed image.
    for name in NAMES:
        alias=(d/(name+".s")).read_text()
        for p in plans:
            symbol=("_" if target=="macos-arm64" else "")+"probe_"+p["kind"]
            label="Lfn"+p["id"]+":"
            alias=alias.replace("\n"+label+"\n",f"\n.globl {symbol}\n{symbol}:\n{label}\n")
        (d/(name+".alias.s")).write_text(alias)
    probes=link(d,image,mode,target)
    if len(probes)!=2 or probes[0]!=probes[1] or not re.fullmatch(r"[0-9a-f]{16}\n",probes[0]):
        raise ValueError(probes)
    return dict(probe=probes[0].strip(),proposal_ns=proposed-start,check_ns=checked-proposed,
                files={p.name:sha(p) for p in sorted(d.iterdir()) if p.is_file()})


def measure(d,image,cases,lane,target):
    orders = [NAMES if i%2==0 else NAMES[::-1] for i in range(25)]
    invocations = [(name,0) for name in NAMES] if lane=="check" else []
    invocations += [(name,ROUNDS) for order in orders for name in order]
    if target=="macos-arm64":
        lines = [command(d/(name+".mac"),str(n)) for name,n in invocations]
    else:
        lines = docker(d,image,"run","spt",*(str(arg) for cmd in invocations for arg in cmd)).splitlines()
    rows = []
    for (name,n), line in zip(invocations, lines, strict=True):
        count, elapsed = map(int,line.split())
        if count != (n or 3)*cases or elapsed<=0:
            raise ValueError((d,name,line))
        rows.append(dict(mode=name, rounds=n, result=count, ns=elapsed))
    values=rows[-48:]
    pairs=[{r["mode"]:r["ns"] for r in values[i:i+2]} for i in range(0,len(values),2)]
    return dict(samples=rows, ratio=interval([p["selected"]/p["ordinary"] for p in pairs]))


def identity():
    return {**sources(),**{str(p.relative_to(ROOT)):sha(p) for p in (CHECK,PROPOSE,PROBE)}}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage",choices=["prepare","time"])
    parser.add_argument("base",type=Path)
    parser.add_argument("out",type=Path)
    args=parser.parse_args()
    out=args.out.resolve()
    base=args.base.resolve()
    report=json.loads((base/"report.json").read_bytes())
    image=report["image"]
    current=sources()
    if (sha(JIT)!=report["jit"] or platform.platform()!=report["host"] or SHARED["benchmark_cpu"]()!=report["cpu"]
            or any(current.get(k)!=v for k,v in report["sources"].items())
            or not re.fullmatch(r"sha256:[0-9a-f]{64}",image)):
        raise ValueError("profile identity changed")
    preparing=args.stage=="prepare"
    identity_before=identity()
    if preparing:
        out.mkdir(parents=True)
        builds={}
    else:
        previous=json.loads((out/"builds.json").read_bytes())
        if previous["base"]!=sha(base/"report.json") or previous["sources"]!=identity_before:
            raise ValueError("changed input")
        builds=previous["builds"]
        measurements={}
    for target in ("solo5-arm64-spt","macos-arm64"):
        for lane,info in report["builds"].items():
            for mode in ("rc","gc"):
                key=f"{target}/{lane}/{mode}"
                d=out/key
                if preparing:
                    builds[key]=prepare(base/lane,d,image,lane,mode,target,info)
                    print(key, builds[key]["probe"], flush=True)
                else:
                    for name,expected in builds[key]["files"].items():
                        if sha(d/name)!=expected:
                            raise ValueError("changed "+name)
                    measurements[key]=measure(d,image,info["cases"],lane,target)
                    print(key,measurements[key]["ratio"],flush=True)
    if identity()!=identity_before:
        raise ValueError("source drift")
    if preparing:
        result=dict(base=sha(base/"report.json"),sources=identity_before,builds=builds)
    else:
        result=dict(builds=sha(out/"builds.json"),measurements=measurements)
    with (out/("builds.json" if preparing else "times.json")).open("x") as f:
        json.dump(result,f,indent=2,sort_keys=True)
        f.write("\n")


if __name__=="__main__":
    main()
