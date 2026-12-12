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
    final=inputs("369c9f7",work/"final")
    before=HERE.parent/"extensions/kernels/solo5-arm64-spt/reports.tar.gz"
    api["API"]["unpack"](before,work/"before",api["NAMES"])
    baseline=[json.loads((work/"before"/n).read_bytes()) for n in api["NAMES"]]
    if any(r["guest_cpu"]!=str(recomputed["chosen"]) for r in final):
        raise ValueError("changed final placement")
    def references(reports):
        prover,http,stream=reports
        return [prover["lanes"][k]["sha256"]["reference.spt"] for k in ("search","check")]+[
            http["sha256"]["c.spt"],stream["guest_sha256"]["c"]]
    for reports in (baseline,measured,final):
        if any(r["container"]!=control["image"] for r in reports) or references(reports)!=references(baseline):
            raise ValueError("changed image or C guest")
    if (measured[1]["sha256"]["fenrir.spt"]!=final[1]["sha256"]["fenrir.spt"] or
            measured[2]["guest_sha256"]["fenrir"]!=final[2]["guest_sha256"]["fenrir"]):
        raise ValueError("application changed during compaction experiment")
    trial=json.loads((HERE/"compact/times.json").read_bytes())
    for lane in ("search","check"):
        timed=trial["rows"]["solo5-arm64-spt/"+lane]["files"]
        for campaign,name in [(measured,"selected.spt"),(final,"compact.spt")]:
            if campaign[0]["lanes"][lane]["sha256"]["program.spt"]!=timed[name]:
                raise ValueError("different timed prover guest")
    print(recomputed)


if __name__=="__main__":
    with TemporaryDirectory() as tmp:
        replay(Path(tmp))
