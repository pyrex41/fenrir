"""Check an installed run against the profiled inputs and timed application assembly."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
HERE=ROOT/"verification/solo5-speed"


def sha(data):
    return hashlib.sha256(data).hexdigest()


def check(package,work):
    builds=json.loads((HERE/"region2/builds.json").read_bytes())["builds"]
    original=json.loads((HERE/"prover.json").read_bytes())["builds"]
    rows={}
    for arch,target,section in (("mac","macos-arm64",b"__TEXT,__fenrir_profile,regular,no_dead_strip"),
                                ("spt","solo5-arm64-spt",b'.fenrir.profile,"aR",%progbits')):
        for lane,n in (("search",10),("check",6)):
            key=arch+"/"+lane
            path=work/(target+"-"+lane)
            evidence=path/"evidence"
            result=path.joinpath("result").read_bytes()
            if result!=f"{n}\n".encode() or sha((path/"benchmark.fen").read_bytes())!=original[lane]["files"]["benchmark.fen"][0]:
                raise ValueError("different program or result")
            replay=subprocess.check_output([package/"bin/fenrir","verify-region",evidence],timeout=120)
            if replay!=(path/"replay").read_bytes() or not replay.startswith(f"checked {target} ".encode()):
                raise ValueError("changed decision")
            decision=json.loads((evidence/"decision.json").read_bytes())
            if decision["mode"]!="required" or decision["memory"]!="rc":
                raise ValueError("unexpected mode")
            files=builds[key]["files"]
            for name in ("artifact","bits.json","part.s"):
                if sha((evidence/name).read_bytes())!=files[name][0]:
                    raise ValueError("different proposal "+name)
            stamps=[]
            for name,old in (("ordinary.s","ordinary.s"),("selected.s","region.s")):
                code=(evidence/name).read_bytes()
                digest,size=files[old]
                if sha(code[:size])!=digest:
                    raise ValueError("different assembly")
                stamps.append(code[size:])
            if stamps[0]!=stamps[1] or not stamps[0].startswith(b"\n.section "+section+b"\n.byte "):
                raise ValueError("profile changed")
            rows[key]=dict(result=n,stamp=sha(stamps[0]),decision=decision)
    print(json.dumps(dict(package=str(package),builds=rows),sort_keys=True,indent=2))


if __name__=="__main__":
    check(Path(sys.argv[1]).resolve(),Path(sys.argv[2]).resolve())
