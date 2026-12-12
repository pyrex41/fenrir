"""Reconstruct the compact regions from the independently replayed installed inputs."""
import hashlib
import json
from pathlib import Path
import random
import runpy
import shutil
import statistics
import subprocess
import tempfile

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/"verification/solo5-speed"
TOOLS=ROOT/"benchmarks/optimization/compact"
BASE=runpy.run_path(str(ROOT/"tests/optimization/replay-installed-kernels.py"))


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def timings(r):
    values=[]
    for i,(row,_) in enumerate(zip(r["samples"],range(25),strict=True)):
        names=["selected","compact"]
        if i%2:
            names.reverse()
        ns=row["ns"]
        if row["order"]!=names or set(ns)!=set(names) or any(type(t)!=int or t<=0 for t in ns.values()):
            raise ValueError("invalid pair")
        if i:
            values.append(ns["compact"]/ns["selected"])
    rng=random.Random(1147)
    boot=sorted(statistics.median(rng.choices(values,k=24)) for _ in range(10000))
    if r["rounds"]!=100000 or [statistics.median(values),boot[249],boot[9749]]!=r["ratio"]:
        raise ValueError("different ratio")


def replay(work):
    BASE["replay"](HERE/"kernels/929a883-3",work)
    src=HERE/"compact"
    report=json.loads((src/"times.json").read_bytes())
    cases=json.loads((src/"cases.json").read_bytes())
    if (report["base"]!=sha(HERE/"installed/report.json") or report["cpu"]!="1"
            or report["image"]!=cases["image"] or report["jit"]!=cases["jit"]
            or cases["cases"]!=69 or len(cases["builds"])!=7
            or len({v["output"] for v in cases["builds"].values()})!=1):
        raise ValueError("wrong campaign")
    for name in ("propose.shen","check.mjs","run.py"):
        if report["sources"][name]!=sha(TOOLS/name):
            raise ValueError("different tool "+name)
    for target in ("solo5-arm64-spt","macos-arm64"):
        for lane in ("search","check"):
            d=work/target/lane
            r=report["rows"][target+"/"+lane]
            shutil.copyfile(src/(target+"-"+lane+".json"),d/"compact.json")
            subprocess.run(["node",TOOLS/"check.mjs","select",d],timeout=60,check=True)
            for name in ("selected.s","compact.s","compact.json"):
                if sha(d/name)!=r["files"][name]:
                    raise ValueError("different measured code")
            timings(r)
            if target=="solo5-arm64-spt":
                for kind in ("selected","compact"):
                    count=r["counts"][kind]
                    if sum(count["opcodes"].values())!=count["instructions"]:
                        raise ValueError("inconsistent dynamic counts")
                subprocess.run(["node",ROOT/"tests/optimization/compact-controls.mjs",d],timeout=120,check=True)


if __name__=="__main__":
    with tempfile.TemporaryDirectory() as tmp:
        replay(Path(tmp))
