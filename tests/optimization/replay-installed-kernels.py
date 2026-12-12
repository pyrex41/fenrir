"""Replay every required-pass bundle and match its recorded comparison to a campaign."""
import hashlib
import json
from pathlib import Path
import runpy
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/"verification/solo5-speed"
API=runpy.run_path(str(HERE/"kernels.py"))
unpack=API["API"]["unpack"]
LANES={"search":"region","check":"region","router":"prefix","stream":"span"}


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replay(campaign,work):
    bundle=HERE/("installed-compact" if campaign.name=="369c9f7" else "installed")
    pinned=json.loads((bundle/"report.json").read_bytes())
    if pinned["package"]!=json.loads((campaign/"build.json").read_bytes())["package"]:
        raise ValueError("different installation")
    bundles=pinned["kernels"]
    expected={target+"/"+lane for target in API["API"]["TARGETS"] for lane in LANES}
    if set(bundles)!=expected:
        raise ValueError("incomplete selection records")
    names=[]
    for key,record in bundles.items():
        for name in record["files"]:
            if not name or name in (".","..") or Path(name).name!=name:
                raise ValueError("invalid file name")
            names.append(key+"/"+name)
    unpack(bundle/"code.tar.gz",work,names)
    for target in API["API"]["TARGETS"]:
        d=work/target
        unpack(campaign/target/"reports.tar.gz",d/"reports",API["NAMES"])
        reports={Path(n).parent.name:json.loads((d/"reports"/n).read_bytes()) for n in API["NAMES"]}
        spt=target=="solo5-arm64-spt"
        for lane,mode in LANES.items():
            item=bundles[target+"/"+lane]
            evidence=d/lane
            if item["pass_name"]!=mode or any(sha(evidence/n)!=h for n,h in item["files"].items()):
                raise ValueError("different replay inputs")
            result=json.loads((evidence/"decision.json").read_bytes())
            if [result[k] for k in ("mode","target","verdict")]!=["required",target,"checked"]:
                raise ValueError("unverified selection")
            if bundle.name=="installed-compact" and spt and mode=="region":
                if result["policy"]!="required" or result["outcome"]!="checked":
                    raise ValueError("missing mandatory compaction")
                timed=json.loads((HERE/"compact/times.json").read_bytes())["rows"][target+"/"+lane]["files"]
                for name,original in [("compact.s","selected.s"),("compact.json","compact.json")]:
                    if sha(evidence/original)!=timed[name]:
                        raise ValueError("different timed region")
            subprocess.run([ROOT/"bin/fenrir","verify-"+mode,evidence],check=True,timeout=90)
            kind="assembly"
            if lane=="router":
                expected=reports["router"]["sha256"]["router.s"]
            elif lane=="stream":
                if spt:
                    kind="guest"
                    expected=reports["stream"]["guest_sha256"]["fenrir"]
                else:
                    # The Mac stream report does not include an image hash.
                    # Only the original local build checked its executable.
                    if item["kind"]!="local executable":
                        raise ValueError("unavailable Mac stream identity")
                    continue
            elif spt:
                expected=reports["prover"]["lanes"][lane]["sha256"]["program.s"]
            else:
                kind="executable"
                expected=reports["prover"]["images"][lane]["image_sha256"]
            if (kind!=item["kind"] or item["sha256"]!=expected or
                    (kind=="assembly" and sha(evidence/"selected.s")!=expected)):
                raise ValueError("different installed "+target+"/"+lane)


if __name__=="__main__":
    with TemporaryDirectory() as tmp:
        replay(HERE/"kernels"/(sys.argv[1] if len(sys.argv)>1 else "929a883-2"),Path(tmp))
