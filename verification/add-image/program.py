"""Bind the exact source and dual-validated artifact to the checked TC1 driver."""
import argparse
from copy import deepcopy
from pathlib import Path
import shutil

from native import HERE, ROOT, SOURCE, read, require, sha, write
from source_data import data
from toolchain import container


def check(base, name, driver, replay):
    require(all(n.isascii() and n.isidentifier() for n in (name,driver)), "bad directory name")
    src = base/driver
    require(read(src/"driver.json")==read(HERE/"driver.json"),"wrong driver receipt")
    for n,h in read(src/"driver.json")["inputFiles"].items():
        require(sha(src/n)==h,"changed driver input "+n)
    artifact = base/"pair/artifact"
    require(sha(artifact)==read(HERE/"native.json")["files"]["artifact"],"wrong artifact")
    require(sha(ROOT/SOURCE)==read(HERE/"native.json")["sources"][SOURCE],"wrong source")
    raw=(ROOT/SOURCE).read_bytes()
    tree=read(artifact)
    out=base/name
    out.mkdir()
    (out/"SourceData.v").write_text(data(raw,tree))
    for n in ("Source.v","Program.v"):
        shutil.copyfile(HERE/n,out/n)
    for n in ("source","artifact","column"):
        (out/n).mkdir()
        alt=deepcopy(tree)
        source=raw
        if n=="source":
            source=raw.replace(b"(+ a b)",b"(+ b a)")
        elif n=="artifact":
            alt["functions"][0]["body"][4][3][3]="0"
        else:
            next(o for o in alt["source_map"] if o["id"]=="10")["column"]="11"
        (out/n/"SourceData.v").write_text(data(source,alt))
    result=container(base,f"""
cd /proof/{name}
cp ../{driver}/*.vo .
compile() {{ /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }}
compile SourceData
compile Source
compile Program
for c in source artifact column; do
  cp *.vo Source.v "$c/"
  (cd "$c"
   compile SourceData
   if compile Source > failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Program Capture
""",name+"/proof.log",timeout=3000)
    require(result.splitlines()==["Closed under the global context"]*3,"unexpected assumptions")
    failures={}
    for n in ("source","artifact","column"):
        failure=(out/n/"failure.log").read_text()
        require('File "./Source.v"' in failure and "Unable to unify" in failure,"unrelated failure "+n)
        failures[n]=failure.splitlines()[0]
    receipt=dict(format="fenrir-local-program/1",driver=sha(src/"driver.json"),
                 closed=3,coqchk=["Program","Capture"],controls=failures,
                 source=sha(ROOT/SOURCE),artifact=sha(artifact),
                 tools={n:sha(HERE/n) for n in ["source_data.py","program.py"]},
                 inputs={n:sha(out/n) for n in ["SourceData.v","Source.v","Program.v"]},
                 scope="exact pair schema through dm.run to local application summaries")
    if replay:
        require(receipt==read(HERE/"program.json"),"different source proof")
    write(out/"program.json",receipt)
    print("Checked exact source, artifact, driver and local application result")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from",dest="base",type=Path,required=True)
    p.add_argument("--name",default="program")
    p.add_argument("--driver",default="driver_check")
    p.add_argument("--replay",action="store_true")
    args=p.parse_args()
    check(args.base.resolve(),args.name,args.driver,args.replay)
