"""Bind the C/C placement decision to the actual installed inputs and rescore every pair."""
import json
from pathlib import Path
import runpy
from tempfile import TemporaryDirectory

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/"verification/solo5-speed"
script=ROOT/"benchmarks/attribution/placement.py"
placement=runpy.run_path(str(script))
sha=placement["sha"]
api=runpy.run_path(str(HERE/"kernels.py"))


def inputs(campaign,d):
    source=HERE/"kernels"/campaign/"solo5-arm64-spt"
    api["API"]["unpack"](source/"reports.tar.gz",d,api["NAMES"])
    return [json.loads((d/n).read_bytes()) for n in api["NAMES"]]


def replay(work):
    control=json.loads((HERE/"placement.json").read_bytes())
    if control["script"]!=sha(script):
        raise ValueError("changed placement driver")
    original=inputs("929a883-2",work/"base")[0]
    if control["source"]!=sha(work/"base/prover/report.json") or control["image"]!=original["container"]:
        raise ValueError("different original measurement")
    expected={lane:original["lanes"][lane]["sha256"]["reference.spt"] for lane in ("search","check")}
    if control["guests"]!=expected:
        raise ValueError("different C builds")
    recomputed=placement["score"](control["n"],control["rows"])
    if recomputed!=control["result"]:
        raise ValueError("different placement result")
    measured=inputs("929a883-3",work/"measured")
    if any(r["guest_cpu"]!=str(recomputed["chosen"]) or r["container"]!=control["image"] for r in measured):
        raise ValueError("different qualification placement")
    for lane,reference in expected.items():
        if measured[0]["lanes"][lane]["sha256"]["reference.spt"]!=reference:
            raise ValueError("changed C reference")
    print(recomputed)


if __name__=="__main__":
    with TemporaryDirectory() as tmp:
        replay(Path(tmp))
