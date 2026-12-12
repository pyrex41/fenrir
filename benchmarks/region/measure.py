"""Diagnostic scalar-returning region experiments with independent work-count checks."""
import argparse
import itertools
import json
import os
from pathlib import Path
import platform
import random
import re
import shutil
import statistics
import sys
import time

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0,str(ROOT/"benchmarks/attribution"))
from prover import command, sha, docker, interval, sources, SHARED
from blocks import instrument, summarize

JIT = Path(os.environ["FENRIR_SHEN_JIT"])/"bin/shen-jit"
TARGETS = {"spt":"fenrir_entry","mac":"_fenrir_entry"}
NAMES = ("ordinary","region","reference")


def linux(d,image,script,*args):
    return command("docker","run","--rm","--network","none","--platform","linux/arm64",
                   "--user",f"{os.getuid()}:{os.getgid()}","--cpuset-cpus",SHARED["benchmark_cpu"](),
                   "-v",f"{ROOT}:/src:ro","-v",f"{d}:/work","-w","/work",
                   "--entrypoint","sh",image,"-ec",script,"sh",*args)


def emit(d,entry):
    start=time.monotonic_ns()
    command(JIT,"script",ROOT/"backends/arm64/bitset.shen",JIT.parents[1]/"lib",
            d/"artifact",d/"bits.json")
    command(JIT,"script",ROOT/"backends/arm64/region.shen",JIT.parents[1]/"lib",ROOT/"backends/arm64",
            d/"artifact",d/"part.s",entry,d/"bits.json")
    target="macos-arm64" if entry.startswith("_") else "solo5-arm64-spt"
    command("node",ROOT/"tools/aarch64/check-region.mjs","select",d,target,"required")
    elapsed=time.monotonic_ns()-start
    code=(d/"part.s").read_text().replace("Lstatic","LregionStatic").replace("Lbytes","LregionBytes")
    base=(d/"ordinary.s").read_text()
    label="\n"+entry+":\n"
    if (base.count(label)!=1 or "Lregion" in base or code.count("b LregionOrdinary\n")!=1
            or code.count("mov x27, sp\n")!=1):
        raise ValueError("region entry mismatch")
    for name, part in [
        ("region",code),
        ("required",code.replace("b LregionOrdinary\n","brk #0\n")),
        ("fallback",code.replace("mov x27, sp\n","mov x27, x28\n")),
    ]:
        text=base.replace(label,label+part+"\n.text\nLregionOrdinary:\n")
        if name=="region" and text.encode()!=(d/"selected.s").read_bytes():
            raise ValueError("region checker disagreed")
        (d/(name+".s")).write_text(text)
    return elapsed


def link(d,image,target,cases):
    if target=="mac":
        for kind in ["region","required","fallback"]:
            command("clang","-arch","arm64","-O2","-DFEN_MEM_RC",ROOT/"benchmarks/attribution/timed.c",
                    kind+".s",ROOT/"runtime/native/heap.c",ROOT/"runtime/native/managed.c",
                    "-o",kind+".mac",cwd=d)
        return {}
    names={f["id"]:f["name"] for f in json.loads((d/"artifact").read_bytes())["functions"]}
    # Count only the experimental path. A bailout must fail this control.
    raw=(d/"part.s").read_text().replace("LregionFn","Lfn").replace("b LregionOrdinary\n","brk #0\n")
    code,table=instrument(".text\n.globl fenrir_entry\nfenrir_entry:\n"+raw,names)
    (d/"count.s").write_text(code)
    linux(d,image,'''
export PATH=/opt/solo5-install/bin:$PATH FENRIR_MEMORY=rc FENRIR_SOLO5_MAIN=/src/benchmarks/prover/timed-spt.c
for kind in region required fallback; do
  sh /src/tools/aarch64/link-spt.sh "$kind.s" "$kind.spt"
done
cc -no-pie -O2 -DFEN_MEM_RC -DBLOCKS="$1" /src/benchmarks/attribution/timed.c count.s \
   /src/runtime/native/heap.c /src/runtime/native/managed.c -o count
./count 1 >hits
objdump -d region.spt >region.dis
''',str(len(table)))
    result,*hits=(d/"hits").read_text().splitlines()
    if int(result.split()[0])!=cases:
        raise ValueError("counted work mismatch")
    return summarize(table,list(map(int,hits)))


def checked(d,image,target,lane,commands):
    if target=="mac":
        lines=[command(d/(variant+".mac"),str(n)) for variant,n in commands]
    else:
        args=[str(x) for cmd in commands for x in cmd]
        lines=docker(d,image,"run","spt",*args).splitlines()
    rows=[]
    for (variant,n),line in zip(commands,lines,strict=True):
        count,ns=map(int,line.split())
        expected=(18 if lane=="check" else 0) if not n else n*(6 if lane=="check" else 10)
        if count!=expected or ns<0 or (n and not ns):
            raise ValueError((target,lane,variant,n,line))
        rows.append(dict(name=variant,rounds=n,ns=ns,result=count))
    return rows


def prepare(d,src,profile,lane,image,target):
    d.mkdir(parents=True)
    original=profile["builds"][lane]
    for source,name in [("artifact","artifact"),("rc.s" if target=="spt" else "rc.darwin.s","ordinary.s"),
                        ("rc."+target,"ordinary."+target),("c."+target,"reference."+target)]:
        shutil.copy2(src/lane/source,d/name)
        if sha(d/name)!=original["files"][source][0]:
            raise ValueError("stale input "+name)
    elapsed=emit(d,TARGETS[target])
    counts=link(d,image,target,original["cases"])
    controls=checked(d,image,target,lane,[(m,n) for m in (*NAMES,"required","fallback") for n in (0,1,5000)])
    return dict(controls=controls,counts=counts,emission_ns=elapsed,
                files={p.name:[sha(p),p.stat().st_size] for p in sorted(d.iterdir()) if p.is_file()})


def measure(d,image,target,lane,rounds):
    orders=list(itertools.permutations(NAMES))*4
    random.Random(1147).shuffle(orders)
    rows=checked(d,image,target,lane,[(m,rounds) for order in [NAMES,*orders] for m in order])
    pairs=[{r["name"]:r["ns"] for r in rows[i:i+3]} for i in range(3,len(rows),3)]
    return dict(samples=rows,median_ns={m:statistics.median(p[m] for p in pairs) for m in NAMES},
                ratios={m:interval([p["region"]/p[m] for p in pairs]) for m in ("ordinary","reference")})


def identity():
    return {**sources(),**{str(p.relative_to(ROOT)):sha(p) for p in (ROOT/"backends/arm64/bitset.shen",ROOT/"backends/arm64/region.shen",ROOT/"tools/aarch64/check-region.mjs",ROOT/"tools/aarch64/check-bitset.mjs",Path(__file__).resolve())}}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage",choices=("prepare","time"))
    parser.add_argument("base",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--rounds",type=int,default=20000,choices=(5000,20000,50000))
    args=parser.parse_args()
    base=args.base.resolve()
    d=args.out.resolve()
    profile=json.loads((base/"report.json").read_bytes())
    image=profile["image"]
    inputs=identity()
    if (sha(JIT)!=profile["jit"] or platform.platform()!=profile["host"] or SHARED["benchmark_cpu"]()!=profile["cpu"]
            or any(inputs.get(k)!=v for k,v in profile["sources"].items())
            or not re.fullmatch(r"sha256:[0-9a-f]{64}",image)):
        raise ValueError("profile identities changed")
    stamp=dict(base=sha(base/"report.json"),sources=inputs,compiler=command("clang","--version").splitlines()[0])
    building=args.stage=="prepare"
    if building:
        d.mkdir(parents=True)
        report=dict(stamp=stamp,builds={})
    else:
        prepared=json.loads((d/"builds.json").read_bytes())
        if prepared["stamp"]!=stamp:
            raise ValueError("stale build")
        report=dict(base=sha(d/"builds.json"),rounds=args.rounds,measurements={})
    for target in TARGETS:
        for lane in ("search","check"):
            key=target+"/"+lane
            work=d/key
            if building:
                result=prepare(work,base,profile,lane,image,target)
                report["builds"][key]=result
                print(key,"controls passed",result["counts"].get("instructions"),flush=True)
            else:
                for name,(digest,size) in prepared["builds"][key]["files"].items():
                    if sha(work/name)!=digest:
                        raise ValueError("changed file "+name)
                result=measure(work,image,target,lane,args.rounds)
                report["measurements"][key]=result
                print(key,result["ratios"],flush=True)
    if identity()!=inputs:
        raise ValueError("changed sources")
    with (d/("builds.json" if building else f"times-{args.rounds}.json")).open("x") as f:
        json.dump(report,f,sort_keys=True,indent=2)
        f.write("\n")


if __name__=="__main__":
    main()
