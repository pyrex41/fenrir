"""Estimate stock SPT timing dispersion with C against itself before choosing a guest CPU."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import random
import re
import statistics
import subprocess

CASES={"search":10,"check":6}
ROUNDS=5000


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def order(n):
    # Sample the start, middle, and end of the virtual CPU set plus CPU 1.
    # Shuffle within blocks to distribute slow host periods across placements.
    if not 1<=n<=4096:
        raise ValueError("invalid CPU count")
    cpus=sorted({0,min(n-1,1),n//2,n-1})
    rng=random.Random(1147)
    for i in range(13):
        block=[(i,cpu,lane) for cpu in cpus for lane in CASES]
        rng.shuffle(block)
        yield from block


def score(n,rows):
    groups={}
    for row,(i,cpu,lane) in zip(rows,order(n),strict=True):
        if row["block"]!=i or row["cpu"]!=cpu or row["lane"]!=lane:
            raise ValueError("different schedule")
        pair=row["pair"]
        if len(pair)!=2 or any(r["work"]!=CASES[lane]*ROUNDS or
              any(type(r[k])!=int or r[k]<=0 for k in ("ns","peak_kib")) for r in pair):
            raise ValueError("invalid completed work")
        if i:
            a,b=(r["ns"] for r in pair)
            groups.setdefault(cpu,[]).append(max(a,b)/min(a,b))
    # Nearest-rank 75th percentile over 24 pairs. Break ties by median,
    # then by logical CPU number. Absolute throughput never enters selection.
    summary={str(cpu):[sorted(vals)[17],statistics.median(vals)] for cpu,vals in groups.items()}
    chosen=min(groups,key=lambda cpu:(summary[str(cpu)],cpu))
    return dict(dispersion=summary,chosen=chosen)


def run(*args):
    return subprocess.check_output(args,text=True,timeout=60).strip()


def measure(prover):
    source=json.loads((prover/"report.json").read_bytes())
    image=source["container"]
    if (not re.fullmatch(r"sha256:[0-9a-f]{64}",image) or source["target"]!="solo5-arm64-spt"
            or source["rounds"]!=ROUNDS):
        raise ValueError("incompatible campaign")
    guests={lane:sha(prover/lane/"reference.spt") for lane in CASES}
    if any(guests[lane]!=source["lanes"][lane]["sha256"]["reference.spt"] for lane in CASES):
        raise ValueError("different C guest")
    common=["docker","run","--rm","--network","none","--platform","linux/arm64",
            "--user",f"{os.getuid()}:{os.getgid()}","--entrypoint","sh"]
    n=int(run(*common,image,"-ec","nproc"))
    rows=[]
    for i,cpu,lane in order(n):
        console=run(*common,"--cpuset-cpus",str(cpu),"-v",f"{prover}:/work:ro",
            image,"-ec",'''cd "/work/$1"
for guest in reference reference; do
    /usr/bin/time -o /tmp/rss -f %M /opt/solo5-install/bin/solo5-spt "$guest.spt" --solo5:quiet 5000
    cat /tmp/rss
done''',"sh",lane)
        lines=console.splitlines()
        if len(lines)!=4:
            raise ValueError("unexpected guest output")
        pair=[]
        for j in (0,2):
            count,ns=map(int,lines[j].split())
            pair.append(dict(work=count,ns=ns,peak_kib=int(lines[j+1])))
        rows.append(dict(block=i,cpu=cpu,lane=lane,pair=pair))
    if guests!={lane:sha(prover/lane/"reference.spt") for lane in CASES}:
        raise ValueError("changed guest")
    return dict(source=sha(prover/"report.json"),image=image,script=sha(Path(__file__)),guests=guests,
                n=n,rows=rows,result=score(n,rows))


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prover",type=Path,help="installed Solo5 prover output directory")
    parser.add_argument("out",type=Path)
    args=parser.parse_args()
    data=measure(args.prover.resolve())
    with args.out.open("x") as f:
        json.dump(data,f,indent=2,sort_keys=True)
        f.write("\n")
    print(data["result"])
