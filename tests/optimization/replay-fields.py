"""Recheck both RC proposals and recalculate the paired mixed-stream observations."""
from pathlib import Path
import hashlib
import itertools
import json
import random
import runpy
import statistics
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
unpack=runpy.run_path(str(ROOT/"verification/extensions/replay-benchmarks.py"))["unpack"]
BASE_FILES=["artifact","proposal.json","ordinary.s","selected.s","decision.json"]


def replay(d,experiment):
    here=ROOT/"verification/solo5-speed"/experiment
    tools=ROOT/"benchmarks/optimization"/experiment
    files=BASE_FILES+(["leaves.json"] if experiment=="path" else [])
    report=json.loads((here/"report.json").read_bytes())
    targets=["macos-arm64","solo5-arm64-spt"]
    if set(report["builds"])!=set(targets):
        raise ValueError("missing target")
    unpack(here/"code.tar.gz",d,["/".join(x) for x in itertools.product(targets,files)])
    for t in targets:
        record=report["builds"][t]
        work=d/t
        for name in files:
            if hashlib.sha256((work/name).read_bytes()).hexdigest()!=record["files"][name]:
                raise ValueError("changed "+name)
        decision=json.loads((work/"decision.json").read_bytes())
        if [decision[k] for k in ("target","memory","mode","verdict")]!=[t,"rc","required","checked"]:
            raise ValueError("unexpected decision")
        subprocess.run(["node",tools/"check.mjs","replay",work],check=True,timeout=90)
        subprocess.run(["node",tools/"controls.mjs",work],check=True,timeout=270)
        times=record["times"]
        pairs=[]
        for i,(row,_) in enumerate(zip([times["warmup"],*times["samples"]],range(25),strict=True)):
            order=["ordinary","selected"]
            ns=row["ns"]
            if (row["order"]!=(order[::-1] if i%2 else order) or set(ns)!=set(order)
                    or any(type(n)!=int or n<=0 for n in ns.values())):
                raise ValueError("invalid sample")
            if i:
                pairs.append(ns["selected"]/ns["ordinary"])
        rng=random.Random(1147)
        boot=sorted(statistics.median(rng.choices(pairs,k=24)) for _ in range(10000))
        if times["median"]!=statistics.median(pairs) or times["bootstrap95"]!=[boot[249],boot[9749]]:
            raise ValueError("wrong median or interval")


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as d:
        for experiment in ("fields","path"):
            replay(Path(d)/experiment,experiment)
