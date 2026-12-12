"""Combine the independently checked parent and sum passes in a stock guest."""
from pathlib import Path
import itertools
import json
import os
import random
import shutil
import statistics
import sys

sys.dont_write_bytecode=True
from run import HERE, api, root, stream, sha, command, jit, inputs

SUM=HERE.parent/"sum"
TARGET=api["SPT"]
NAMES=("ordinary-stream-main","selected-stream-main","reference")


def measure(d,image):
    orders=list(itertools.permutations(NAMES))*4
    random.Random(1147).shuffle(orders)
    orders.insert(0,NAMES)
    lines=iter(api["guest"](d,image,[n for order in orders for n in order],True).splitlines())
    expected=(d/"mixed.expected").read_bytes().splitlines()
    rows=[]
    for order in orders:
        times={}
        for name in order:
            if [next(lines) for _ in expected]!=expected:
                raise ValueError("wrong guest output")
            field,value=next(lines).split()
            if field!=b"elapsed_ns" or int(value)<=0:
                raise ValueError("invalid guest time")
            times[name]=int(value)
        rows.append(dict(order=order,ns=times))
    if next(lines,None) is not None:
        raise ValueError("trailing guest output")
    ratios={}
    for name in (NAMES[0],NAMES[2]):
        pairs=[row["ns"][NAMES[1]]/row["ns"][name] for row in rows[1:]]
        rng=random.Random(1147)
        boot=sorted(statistics.median(rng.choices(pairs,k=24)) for _ in range(10000))
        ratios[name]=[statistics.median(pairs),boot[249],boot[9749]]
    return dict(samples=rows,ratios=ratios)


def main(base,d):
    manifest=base/"report.json"
    profile=json.loads(manifest.read_bytes())
    image=command("docker","image","inspect","--format","{{.Id}}",os.environ["FENRIR_SOLO5_IMAGE"]).decode().strip()
    if (profile["image"]!=image or profile["sources"]!=inputs() or profile["jit"]!=sha(jit/"bin/shen-jit")
            or profile["cpu"]!=api["SHARED"]["benchmark_cpu"]()):
        raise ValueError("stale profile")
    path=base/TARGET
    for name,digest in profile["builds"][TARGET]["files"].items():
        if sha(path/name)!=digest:
            raise ValueError("changed input "+name)
    command("node",HERE/"check.mjs","replay",path)
    d.mkdir(parents=True)
    fold=d/"fold"
    fold.mkdir()
    shutil.copyfile(path/"artifact",fold/"artifact.json")
    shutil.copyfile(path/"selected.s",fold/"ordinary.s")
    command(jit/"bin/shen-jit","script",SUM/"propose.shen",jit/"lib",fold/"artifact.json","rc",fold/"proposal.json")
    command("node",SUM/"check.mjs","select",fold,TARGET,"rc","required")
    command("node",SUM/"check.mjs","replay",fold)
    shutil.copyfile(fold/"selected.s",d/"selected.s")
    shutil.copyfile(path/"ordinary.s",d/"ordinary.s")
    api["workload"](d,"mixed")
    env=dict(os.environ,FENRIR_MEMORY="rc",FENRIR_RC_CHECK="0",FENRIR_SOLO5_IMAGE=image)
    command("sh",HERE/"link.sh",d,TARGET,image,env=env)
    command("sh",stream/"build-spt.sh",d/"reference","c",env=env)
    for name in api["MODES"]:
        if api["guest"](d,image,[name+"-probe"],False)!=b"PASS\n":
            raise ValueError("failed ownership probe")
    extra=[Path(__file__).resolve(),stream/"build-spt.sh",stream/"reference.c",stream/"check-spt.py"]
    sources={str(p.relative_to(root)):sha(p) for p in extra}
    for name in NAMES:
        command(sys.executable,stream/"check-spt.py",d/name,env=env)
        print(name,"passed stream checks",flush=True)
    def hashes():
        return {str(p.relative_to(d)):sha(p) for p in sorted(d.rglob("*")) if p.is_file()}
    files=hashes()
    report=measure(d,image)
    if files!=hashes() or profile["sources"]!=inputs() or any(sha(root/n)!=h for n,h in sources.items()):
        raise ValueError("changed during timing")
    report.update(sources=sources,base=sha(manifest),files=files,image=image)
    print(report["ratios"],flush=True)
    (d/"report.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")


if __name__=="__main__":
    main(Path(sys.argv[1]).resolve(),Path(sys.argv[2]).resolve())
