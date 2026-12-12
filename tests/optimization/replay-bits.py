"""Replay the experimental bitset decisions without invoking the optimizer."""
import hashlib
import itertools
import json
from pathlib import Path
import random
import runpy
import statistics
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/"verification/solo5-speed/bits"
unpack=runpy.run_path(str(ROOT/"verification/extensions/replay-benchmarks.py"))["unpack"]


def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def replay(d):
    builds=json.loads((HERE/"builds.json").read_bytes())
    times=json.loads((HERE/"times.json").read_bytes())
    base=HERE.parent/"prover.json"
    if builds["base"]!=digest(base) or times["builds"]!=digest(HERE/"builds.json"):
        raise ValueError("mismatched reports")
    original=json.loads(base.read_bytes())["builds"]
    keys={"/".join(triple) for triple in itertools.product(
        ("macos-arm64","solo5-arm64-spt"),("search","check"),("rc","gc"))}
    if set(builds["builds"])!=keys or set(times["measurements"])!=keys:
        raise ValueError("missing campaign")
    files=("artifact.json","ordinary.s","proposal.json","decision.json","selected.s")
    unpack(HERE/"code.tar.gz",d,[key+"/"+name for key in keys for name in files])
    for key in sorted(keys):
        target,lane,mode=key.split("/")
        work=d/key
        record=builds["builds"][key]
        for name in files:
            if digest(work/name)!=record["files"][name]:
                raise ValueError("changed input "+name)
        source=original[lane]["files"]
        name=mode+(".darwin.s" if target=="macos-arm64" else ".s")
        if digest(work/"ordinary.s")!=source[name][0] or digest(work/"artifact.json")!=source["artifact"][0]:
            raise ValueError("different ordinary build")
        result=json.loads((work/"decision.json").read_bytes())
        if [result[k] for k in ("target","memory","mode","verdict")]!=[target,mode,"required","checked"]:
            raise ValueError("unexpected decision")
        subprocess.run(["node",ROOT/"tools/aarch64/check-bitset.mjs","replay",work],timeout=30,check=True)
        row=times["measurements"][key]
        samples=row["samples"]
        modes=["ordinary","selected"]
        counts=[]
        if lane=="check":
            counts.extend((m,0,18) for m in modes)
        pairs=[]
        for i in range(25):
            order=modes[::-1] if i%2 else modes
            counts.extend((m,5000,50000 if lane=="search" else 30000) for m in order)
        for (m,n,count),r in zip(counts,samples,strict=True):
            if [r["mode"],r["rounds"],r["result"]]!=[m,n,count] or type(r["ns"]) is not int or r["ns"]<=0:
                raise ValueError("invalid sample")
        for i in range(len(samples)-48,len(samples),2):
            ns={r["mode"]:r["ns"] for r in samples[i:i+2]}
            pairs.append(ns["selected"]/ns["ordinary"])
        rng=random.Random(1147)
        draws=sorted(statistics.median(rng.choices(pairs,k=24)) for _ in range(10000))
        if row["ratio"]!=[statistics.median(pairs),draws[249],draws[9749]]:
            raise ValueError("different timing summary")


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as d:
        replay(Path(d))
