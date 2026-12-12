"""Compare a checked owned-record update against ordinary RC in the mixed stream."""
import json
import os
from pathlib import Path
import runpy
import sys

sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
api=runpy.run_path(str(HERE.parent/"sum/run.py"))
command,sha,stream,jit,root=(api[n] for n in ("command","sha","STREAM","JIT","ROOT"))
exports=api["EXPORTS"][:-1]+[["update-group","path_under_test"]]


def inputs():
    paths=[HERE.parent/"fields"/name for name in ("check.mjs","propose.shen")]+[HERE/n for n in ("propose.shen","check.mjs","probe.c","link.sh","run.py")]
    return {**api["inputs"](),**{str(p.relative_to(root)):sha(p) for p in paths}}


def prepare(d,target,image):
    d.mkdir(parents=True)
    env=dict(os.environ,FENRIR_MEMORY="rc",FENRIR_NATIVE_BUILD="1",FENRIR_NATIVE_BACKEND="shen",
             FENRIR_REQUIRE_SHEN_TYPING="1",FENRIR_SCAN="checked",FENRIR_REUSE="legacy",FENRIR_RC_CHECK="0")
    command("sh",root/"frontend/fenrir.sh","emit","stream.fen",d/"artifact",cwd=stream,env=env)
    command("sh","harness/emit-arm64.sh",target,d/"artifact",d/"ordinary.s","--application",
            json.dumps(exports),env=env)
    command(jit/"bin/shen-jit","script",HERE.parent/"fields/propose.shen",jit/"lib",d/"artifact",d/"leaves.json")
    command(jit/"bin/shen-jit","script",HERE/"propose.shen",jit/"lib",d/"artifact",d/"leaves.json",d/"proposal.json")
    command("node",HERE/"check.mjs","select",d,target,"required")
    command("node",HERE/"check.mjs","replay",d)
    api["workload"](d,"mixed")
    command("sh",HERE/"link.sh",d,target,image,env=env)
    for name in api["MODES"]:
        probe=name+"-probe"
        result=command(d/probe) if target==api["MAC"] else api["guest"](d,image,[probe],False)
        if result!=b"PASS\n":
            raise ValueError("ownership probe failed")
        print(target,name,"320 ownership cases passed",flush=True)
    files=["leaves.json","artifact","ordinary.s","proposal.json","selected.s","decision.json","mixed.input","mixed.expected",
           *(n+"-"+suffix for n in api["MODES"] for suffix in ("probe","stream-main"))]
    return {n:sha(d/n) for n in files}


def main(out):
    image=command("docker","image","inspect","--format","{{.Id}}",os.environ["FENRIR_SOLO5_IMAGE"]).decode().strip()
    report=dict(image=image,jit=sha(jit/"bin/shen-jit"),cpu=api["SHARED"]["benchmark_cpu"](),sources=inputs(),builds={})
    for target in (api["SPT"],api["MAC"]):
        d=out/target
        files=prepare(d,target,image)
        result=api["measure"](d,target,image,files,"mixed")
        report["builds"][target]=dict(files=files,times=result)
        print(target,result["median"],result["bootstrap95"],flush=True)
    if inputs()!=report["sources"]:
        raise ValueError("changed source")
    (out/"report.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n")


if __name__=="__main__":
    main(Path(sys.argv[1]).resolve())
