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
    intervals(report)
    spans(work/"span",report)


def spans(work,previous):
    here=HERE.parent/"span"
    tools=ROOT/"benchmarks/optimization/span-loop"
    timing=json.loads((here/"spt.json").read_bytes())
    cases=json.loads((here/"cases.json").read_bytes())
    if (timing["base"]!=sha(HERE/"combined.json") or timing["image"]!=cases["image"]
            or timing["image"]!=previous["image"] or timing["driver"]!=sha(tools/"run.py")
            or cases["seed"]!=4835 or cases["cases"]!=12):
        raise ValueError("different short-loop campaign")
    for n in ("ordinary.s","mixed.input","mixed.expected","reference"):
        if timing["files"][n]!=previous["files"][n]:
            raise ValueError("different comparator input "+n)
    names=("artifact","ordinary.s","leaves.json","path.json","sum.json","proposal.json","selected.s","decision.json")
    targets={"solo5-arm64-spt":"span1","macos-arm64":"macos-arm64"}
    api["unpack"](here/"code.tar.gz",work,[t+"/"+n for t in targets for n in names])
    for t,label in targets.items():
        d=work/t
        for name in names:
            if t=="solo5-arm64-spt" and timing["files"][name]!=sha(d/name):
                raise ValueError("changed SPT input "+name)
            if name in ("artifact","ordinary.s","selected.s","decision.json") and cases["files"][label+"/"+name]!=sha(d/name):
                raise ValueError("different checked build "+name)
        decision=json.loads((d/"decision.json").read_bytes())
        if [decision[k] for k in ("target","memory","mode","verdict")]!=[t,"rc","required","checked"]:
            raise ValueError("different short-loop decision")
        subprocess.run(["node",tools/"check.mjs","replay",d],timeout=90,check=True)
        subprocess.run(["node",tools/"controls.mjs",d],timeout=270,check=True)
    intervals(timing)


def intervals(report):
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
