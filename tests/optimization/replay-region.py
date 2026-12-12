"""Bind region proposals and their validated output to the timed binaries' assembly."""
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
HERE=ROOT/"verification/solo5-speed/region2"
unpack=runpy.run_path(str(ROOT/"verification/extensions/replay-benchmarks.py"))["unpack"]
MODES=("ordinary","region","reference")


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def samples(rows,lane,plan):
    for row,(name,n) in zip(rows,plan,strict=True):
        result=n*(6 if lane=="check" else 10) if n else (18 if lane=="check" else 0)
        if (row["name"],row["rounds"],row["result"])!=(name,n,result) or type(row["ns"])!=int or row["ns"]<=0:
            raise ValueError("wrong variant, duration or result")


def replay(d):
    builds=json.loads((HERE/"builds.json").read_bytes())
    times=json.loads((HERE/"times-20000.json").read_bytes())
    base=HERE.parent/"prover.json"
    if builds["stamp"]["base"]!=digest(base) or times["base"]!=digest(HERE/"builds.json") or times["rounds"]!=20000:
        raise ValueError("mismatched reports")
    original=json.loads(base.read_bytes())["builds"]
    targets={"spt":"solo5-arm64-spt","mac":"macos-arm64"}
    keys={"/".join(pair) for pair in itertools.product(targets,("search","check"))}
    if set(builds["builds"])!=keys or set(times["measurements"])!=keys:
        raise ValueError("missing campaign")
    files=("artifact","ordinary.s","part.s","bits.json","decision.json","selected.s")
    unpack(HERE/"code.tar.gz",d,[key+"/"+name for key in keys for name in files])
    orders=list(itertools.permutations(MODES))*4
    random.Random(1147).shuffle(orders)
    for key in sorted(keys):
        arch,lane=key.split("/")
        work=d/key
        record=builds["builds"][key]
        for name in files:
            if name=="decision.json":
                continue
            expected=record["files"]["region.s" if name=="selected.s" else name]
            if [digest(work/name),(work/name).stat().st_size]!=expected:
                raise ValueError("changed input "+name)
        source=original[lane]["files"]
        for initial,current in (("rc.darwin.s" if arch=="mac" else "rc.s","ordinary.s"),
                                ("artifact","artifact"),("c."+arch,"reference."+arch),("rc."+arch,"ordinary."+arch)):
            if record["files"][current]!=source[initial]:
                raise ValueError("different original build")
        result=json.loads((work/"decision.json").read_bytes())
        if [result[k] for k in ("target","memory","mode","verdict")]!=[targets[arch],"rc","required","checked"]:
            raise ValueError("unexpected decision")
        subprocess.run(["node",ROOT/"tools/aarch64/check-region.mjs","replay",work],timeout=30,check=True)
        samples(record["controls"],lane,itertools.product((*MODES,"required","fallback"),(0,1,5000)))
        row=times["measurements"][key]
        rows=row["samples"]
        samples(rows,lane,((m,20000) for order in [MODES,*orders] for m in order))
        pairs=[{s["name"]:s["ns"] for s in rows[i:i+3]} for i in range(3,len(rows),3)]
        if row["median_ns"]!={m:statistics.median(p[m] for p in pairs) for m in MODES}:
            raise ValueError("wrong time medians")
        for mode in ("ordinary","reference"):
            ratios=[p["region"]/p[mode] for p in pairs]
            rng=random.Random(1147)
            draws=sorted(statistics.median(rng.choices(ratios,k=24)) for _ in range(10000))
            if row["ratios"][mode]!=[statistics.median(ratios),draws[249],draws[9749]]:
                raise ValueError("different timing summary")


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as d:
        replay(Path(d))
        subprocess.run(["node",ROOT/"tests/optimization/region-controls.mjs",d],timeout=150,check=True)
