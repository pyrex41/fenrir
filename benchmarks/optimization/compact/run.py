"""Measure checked region compaction against the same installed region before rewriting."""
from pathlib import Path
import json
import os
import runpy
import sys

sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[2]
sys.path.insert(0,str(ROOT/"benchmarks/region"))
from measure import linux, docker, sha, command, interval, JIT, SHARED, instrument, summarize

BASE=ROOT/"verification/solo5-speed/installed"
NAMES=("selected","compact")
TARGETS=("solo5-arm64-spt","macos-arm64")


def prepare(d,target,lane,image):
    command("node",HERE/"check.mjs","tokens",d)
    command(JIT,"script",HERE/"propose.shen",JIT.parents[1]/"lib",d/"tokens.json",d/"compact.json")
    command("node",HERE/"check.mjs","select",d)
    counts={}
    if target=="solo5-arm64-spt":
        linux(d,image,'''
export PATH=/opt/solo5-install/bin:$PATH FENRIR_MEMORY=rc FENRIR_SOLO5_MAIN=/src/benchmarks/prover/timed-spt.c
for n in selected compact; do sh /src/tools/aarch64/link-spt.sh "$n.s" "$n.spt"; done
''')
        names={f["id"]:f["name"] for f in json.loads((d/"artifact").read_bytes())["functions"]}
        if lane=="check":
            controls=docker(d,image,"run","spt","selected","0","compact","0").splitlines()
            if len(controls)!=2 or any(int(line.split()[0])!=18 for line in controls):
                raise ValueError("checker mutation control")
        for n in NAMES:
            asm=(d/(n+".s")).read_text().split("\nfenrir_entry:\n")[1].split("LregionOrdinary:")[0]
            code,blocks=instrument(".text\n.globl fenrir_entry\nfenrir_entry:\n"+
                 asm.replace("LregionFn","Lfn").replace("b LregionOrdinary\n","brk #0\n"),names)
            (d/"count.s").write_text(code)
            linux(d,image,'''
cc -O2 -no-pie -DFEN_MEM_RC -DBLOCKS="$1" /src/benchmarks/attribution/timed.c count.s \\
  /src/runtime/native/heap.c /src/runtime/native/managed.c -o count
./count 1 >hits
''',str(len(blocks)))
            first,*hits=(d/"hits").read_text().splitlines()
            if int(first.split()[0])!=(6 if lane=="check" else 10):
                raise ValueError(first)
            counts[n]=summarize(blocks,list(map(int,hits)))
    else:
        runtime=ROOT/"runtime/native"
        for n in NAMES:
            command("clang","-arch","arm64","-O2","-DFEN_MEM_RC",ROOT/"benchmarks/attribution/timed.c",
                    n+".s",runtime/"heap.c",runtime/"managed.c","-o",n+".mac",cwd=d)
    return counts


def measure(d,target,lane,image):
    rounds=100000
    orders=[NAMES if i%2==0 else NAMES[::-1] for i in range(25)]
    if target=="solo5-arm64-spt":
        lines=docker(d,image,"run","spt",*(v for order in orders for m in order for v in (m,str(rounds)))).splitlines()
    else:
        lines=[command(d/(m+".mac"),str(rounds)) for order in orders for m in order]
    samples=[]
    for i,order in enumerate(orders):
        times={}
        for j,m in enumerate(order):
            count,ns=map(int,lines[2*i+j].split())
            if count!=rounds*(6 if lane=="check" else 10) or ns<=0:
                raise ValueError((count,ns))
            times[m]=ns
        samples.append(dict(order=order,ns=times))
    ratio=interval([r["ns"]["compact"]/r["ns"]["selected"] for r in samples[1:]])
    return dict(rounds=rounds,samples=samples,ratio=ratio)


def main(out):
    api=runpy.run_path(str(ROOT/"verification/extensions/replay-benchmarks.py"))
    info=json.loads((BASE/"report.json").read_bytes())
    files={k+"/"+n:h for k,b in info["kernels"].items() for n,h in b["files"].items()}
    api["unpack"](BASE/"code.tar.gz",out,files)
    if any(sha(out/n)!=h for n,h in files.items()):
        raise ValueError("changed input")
    image=os.environ["FENRIR_SOLO5_IMAGE"]
    report=dict(base=sha(BASE/"report.json"),jit=sha(JIT),image=image,cpu=SHARED["benchmark_cpu"](),
                sources={p:sha(HERE/p) for p in ("run.py","check.mjs","propose.shen")},rows={})
    for target in TARGETS:
        for lane in ("search","check"):
            key=target+"/"+lane
            d=out/key
            counts=prepare(d,target,lane,image)
            suffix=".mac" if target=="macos-arm64" else ".spt"
            names=[n+s for n in NAMES for s in (".s",suffix)]+["compact.json"]
            report["rows"][key]=dict(counts=counts,files={p:sha(d/p) for p in names})
            print(key,[v["instructions"] for v in counts.values()],flush=True)
    for key,row in report["rows"].items():
        row.update(measure(out/key,*key.split("/"),image))
        print(key,row["ratio"],flush=True)
    (out/"times.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n")


if __name__=="__main__":
    main(Path(sys.argv[1]).resolve())
