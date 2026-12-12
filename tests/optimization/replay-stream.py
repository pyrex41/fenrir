"""Replay the composition and resample its stock guest measurements."""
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
HERE=ROOT/"verification/solo5-speed/path"
api=runpy.run_path(str(ROOT/"tests/optimization/replay-fields.py"))


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def replay(work):
    report=json.loads((HERE/"combined.json").read_bytes())
    profile=json.loads((HERE/"report.json").read_bytes())
    if report["image"]!=profile["image"] or sha(HERE/"report.json")!=report["base"]:
        raise ValueError("different base profile")
    api["replay"](work/"path","path")
    d=work/"fold"
    base=work/"path/solo5-arm64-spt"
    api["unpack"](HERE/"sum.tar.gz",d,["proposal.json","selected.s","decision.json"])
    (d/"artifact.json").write_bytes((base/"artifact").read_bytes())
    (d/"ordinary.s").write_bytes((base/"selected.s").read_bytes())
    for p in d.iterdir():
        if sha(p)!=report["files"]["fold/"+p.name]:
            raise ValueError("changed fold input")
    if (sha(d/"selected.s")!=report["files"]["selected.s"]
            or sha(base/"ordinary.s")!=report["files"]["ordinary.s"]):
        raise ValueError("different timed input")
    decision=json.loads((d/"decision.json").read_bytes())
    if [decision[k] for k in ("target","memory","mode","verdict")]!=["solo5-arm64-spt","rc","required","checked"]:
        raise ValueError("unexpected decision")
    subprocess.run(["node",ROOT/"benchmarks/optimization/sum/check.mjs","replay",d],timeout=90,check=True)
    modes=["ordinary-stream-main","selected-stream-main","reference"]
    orders=list(itertools.permutations(modes))*4
    random.Random(1147).shuffle(orders)
    for row,order in zip(report["samples"],[modes,*orders],strict=True):
        if (row["order"]!=list(order) or set(row["ns"])!=set(modes)
                or any(type(v)!=int or v<=0 for v in row["ns"].values())):
            raise ValueError("wrong guest order or time")
    for name in (modes[0],modes[2]):
        values=[r["ns"][modes[1]]/r["ns"][name] for r in report["samples"][1:]]
        rng=random.Random(1147)
        draws=sorted(statistics.median(rng.choices(values,k=24)) for _ in range(10000))
        if report["ratios"][name]!=[statistics.median(values),draws[249],draws[9749]]:
            raise ValueError("wrong ratio or interval")
        print(name,report["ratios"][name])


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as tmp:
        replay(Path(tmp))
