"""Compare short-span fusion against ordinary RC, the last composition, and C."""
import json
import os
from pathlib import Path
import shutil
import sys

sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"path"))
from combined import TARGET, SUM, measure, command, sha, api, root, jit, stream, inputs


def main(parent,combined,d):
    manifest=combined/"report.json"
    previous=json.loads(manifest.read_bytes())
    profile=json.loads((parent/"report.json").read_bytes())
    image=command("docker","image","inspect","--format","{{.Id}}",os.environ["FENRIR_SOLO5_IMAGE"]).decode().strip()
    if (profile["image"]!=image or previous["image"]!=image or profile["sources"]!=inputs()
            or previous["base"]!=sha(parent/"report.json") or profile["jit"]!=sha(jit/"bin/shen-jit")
            or profile["cpu"]!=api["SHARED"]["benchmark_cpu"]()):
        raise ValueError("stale composition")
    for name,digest in previous["files"].items():
        if sha(combined/name)!=digest:
            raise ValueError("changed input "+name)
    for name,digest in previous["sources"].items():
        if sha(root/name)!=digest:
            raise ValueError("changed source "+name)
    d.mkdir(parents=True)
    path=parent/TARGET
    command("node",HERE.parent/"path/check.mjs","replay",path)
    command("node",SUM/"check.mjs","replay",combined/"fold")
    for name in ("artifact","ordinary.s","leaves.json"):
        shutil.copyfile(path/name,d/name)
    shutil.copyfile(path/"proposal.json",d/"path.json")
    shutil.copyfile(combined/"fold/proposal.json",d/"sum.json")
    for name in ("mixed.expected","mixed.input","reference"):
        shutil.copy2(combined/name,d/name)
    command(jit/"bin/shen-jit","script",HERE/"propose.shen",jit/"lib",d/"artifact",
            d/"sum.json",d/"path.json",d/"proposal.json")
    command("node",HERE/"check.mjs","select",d,TARGET,"required")
    command("node",HERE/"check.mjs","replay",d)
    env=dict(os.environ,FENRIR_MEMORY="rc",FENRIR_RC_CHECK="0",FENRIR_SOLO5_IMAGE=image)
    command("sh",HERE.parent/"path/link.sh",d,TARGET,image,env=env)
    if sha(d/"ordinary.s")!=previous["files"]["ordinary.s"]:
        raise ValueError("ordinary baseline changed")
    for name in api["MODES"]:
        if api["guest"](d,image,[name+"-probe"],False)!=b"PASS\n":
            raise ValueError("failed ownership probe")
    print("ownership probes passed",flush=True)
    print(command(sys.executable,stream/"check-spt.py",d/"selected-stream-main",env=env).decode().strip(),flush=True)
    def hashes():
        return {p.name:sha(p) for p in sorted(d.iterdir()) if p.is_file()}
    files=hashes()
    report=measure(d,image)
    if files!=hashes():
        raise ValueError("changed during timing")
    report.update(base=sha(manifest),files=files,image=image,driver=sha(Path(__file__)))
    print(report["ratios"],flush=True)
    (d/"report.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")


if __name__=="__main__":
    main(*(Path(n).resolve() for n in sys.argv[1:]))
