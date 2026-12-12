"""Replay RC prefix decisions, adversarial controls and shuffled Solo5 pairs."""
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
HERE=ROOT/"verification/solo5-speed/prefix"
api=runpy.run_path(str(HERE.parent/"kernels.py"))
unpack=api["API"]["unpack"]


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def samples(report,source):
    names=("fenrir","selected","c")
    orders=list(itertools.permutations(names))*4
    random.Random(1147).shuffle(orders)
    times=[]
    rows=iter(report["samples"])
    for order in [names,*orders]:
        group={}
        for expected in order:
            row=next(rows)
            if (row["name"]!=expected or row["rounds"]!=source["rounds"]
                    or row["result"]!=source["rounds"]*source["heads_per_round"]
                    or type(row["ns"])!=int or row["ns"]<=0):
                raise ValueError("invalid sample")
            group[expected]=row["ns"]
        times.append(group)
    if next(rows,None) is not None:
        raise ValueError("extra sample")
    ratios={}
    for m in ("fenrir","c"):
        values=[t["selected"]/t[m] for t in times[1:]]
        rng=random.Random(1147)
        draws=sorted(statistics.median(rng.choices(values,k=24)) for _ in range(10000))
        ratios[m]=[statistics.median(values),draws[249],draws[9749]]
    if report["ratios"]!=ratios:
        raise ValueError("different ratios")
    print(ratios)


def replay(work):
    targets=api["API"]["TARGETS"]
    keys=["artifact","proposal.json","decision.json","ordinary.s","selected.s"]
    unpack(HERE/"code.tar.gz",work,[t+"/"+k for t in targets for k in keys])
    report=json.loads((HERE/"times.json").read_bytes())
    counts=json.loads((HERE/"counts.json").read_bytes())
    cases=json.loads((HERE/"cases.json").read_bytes())
    if (report["script"]!=sha(ROOT/"benchmarks/region/prefix.py") or
            any(sha(ROOT/p)!=v for p,v in counts["files"].items())):
        raise ValueError("changed diagnostic source")
    if (cases["cases"]!=278 or cases["image"]!=report["image"] or cases["jit"]!=report["jit"]
            or set(cases["builds"])!={t+"/"+v for t in ("mac","spt") for v in ("ordinary","gc","selected")}
            or len({b["output"] for b in cases["builds"].values()})!=1):
        raise ValueError("different native results")
    for target in targets:
        d=work/target
        unpack(HERE.parent/"kernels/4574c4b"/target/"reports.tar.gz",d,api["NAMES"])
        decision=json.loads((d/"decision.json").read_bytes())
        base=d/"router/report.json"
        source=json.loads(base.read_bytes())
        if (decision["target"]!=target or decision["verdict"]!="checked"
                or sha(d/"ordinary.s")!=source["sha256"]["router.s"]
                or sha(d/"artifact")!=source["sha256"]["artifact"]):
            raise ValueError("different application")
        subprocess.run(["node",ROOT/"tools/aarch64/check-prefix.mjs","replay",d],check=True,timeout=60)
        subprocess.run(["node",ROOT/"tests/optimization/prefix-controls.mjs",d],check=True,timeout=90)
        if target=="solo5-arm64-spt":
            if (sha(base)!=report["base"] or sha(base)!=counts["base"]
                    or source["container"]!=report["image"] or source["guest_cpu"]!=report["cpu"]
                    or any(sha(d/k)!=report["files"][k] for k in keys)
                    or any(source["sha256"][n]!=report["files"][n] for n in
                           ("fenrir.spt","c.spt","corpus.h","router-loop.h","main.c"))):
                raise ValueError("different benchmark inputs")
            samples(report,source)


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as temp:
        replay(Path(temp))
