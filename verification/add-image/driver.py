"""Recheck Búri arithmetic and the local agreement theorem with the live TC1 driver."""
import argparse
from pathlib import Path
import shutil
import subprocess
import tarfile

from native import HERE, JIT, ROOT, read, require, sha, write
from driver_terms import generate
from toolchain import KERNEL, container

ARITH = ["Strings","DigitMap","TextIO","CheckedAdd"]
LOCAL = ["Request","Loaded","Application","Run","Agreement","Capture"]
GENERATED = ["Driver","Link","Raw"]
ALL = GENERATED + ARITH + ["AddFlag","Image","Call","Packed"] + LOCAL


def check(base, kernel, name, replay):
    require(name.isascii() and name.isidentifier(), "bad proof directory name")
    require(sha(kernel) == KERNEL, "wrong kernel")
    out = base/name
    out.mkdir()
    for sub, key in [("pair","call"), ("app","application")]:
        require(read(base/sub/(key+".json")) == read(HERE/(key+".json")), "wrong "+key)
    for n, digest in read(HERE/"call.json")["inputs"].items():
        require(sha(base/"pair"/n) == digest,"changed "+n)
    require(sha(base/"app/Packed.v") == read(HERE/"application.json")["packed"], "different ELF")
    require(sha(base/"pair/artifact") == read(HERE/"native.json")["files"]["artifact"], "wrong artifact")
    require(sha(JIT/"bin/shen-jit") == read(HERE/"native.json")["jit"], "wrong JIT")
    require(sha(base/"checked-add.json") == sha(HERE.parent/"extensions/checked-add/checked-add.json"),
            "wrong arithmetic proof")
    for r in ["checked-add.json","report.json"]:
        for n,h in read(base/r)["outputs"].items():
            require(sha(base/n) == h, "changed "+n)
    with (out/"capture.log").open("wb") as log:
        subprocess.run([JIT/"bin/shen-jit","script","verification/add-image/capture.shen",
                        ROOT/"models/tc0/i64.shen",base/"pair/artifact",out,JIT/"lib"],
                       cwd=ROOT,check=True,stdin=subprocess.DEVNULL,stdout=log,
                       stderr=subprocess.STDOUT,timeout=60)
    with tarfile.open(kernel) as archive:
        archive.extractall(out,filter="data")
    generate(out,out/"ShenOSKernel-43.7")
    for n in ARITH:
        shutil.copyfile(base/(n+".v"),out/(n+".v"))
    for n in LOCAL:
        shutil.copyfile(HERE/(n+".v"),out/(n+".v"))
    for n in ("Call","AddFlag","Image"):
        shutil.copyfile(base/"pair"/(n+".v"),out/(n+".v"))
    shutil.copyfile(base/"app/Packed.v",out/"Packed.v")
    # Deliberately change the rendered bound occurrence, keeping the PS data fixed.
    bad=out/"binder"
    bad.mkdir()
    src=(out/"Driver.v").read_text()
    require("(EVar " in src, "missing variable")
    (bad/"Driver.v").write_text(src.replace("(EVar ","(ESym ",1))
    result=container(base, f"""
cd /proof/{name}
cp ../*.vo .
compile() {{ /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }}
for f in {' '.join(ALL)}; do compile "$f"; done
cp *.vo Link.v Capture.v binder/
(cd binder
 compile Driver
 compile Link
 if compile Capture > failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Capture Agreement
""", name+"/proof.log",timeout=3000)
    require(result.splitlines()==["Closed under the global context"]*29,"unexpected assumptions")
    failure=(bad/"failure.log").read_text()
    require('File "./Capture.v"' in failure and "in proof capture_exact" in failure, "wrong failure")
    files=[n+".v" for n in ALL]+["installed.json","initial.json"]
    sources=["models/tc0/i64.shen","models/tc1/handler-machine.shen","models/tc1/durable-machine.shen",
             "harness/common.shen","harness/tc1-durable-common.shen","verification/decimal/terms.py"]
    receipt=dict(format="fenrir-add-driver/1",application=sha(HERE/"application.json"),
                 closed=29,coqchk=["Capture","Agreement"],kernel=KERNEL,
                 inputFiles={n:sha(out/n) for n in files},source={n:sha(ROOT/n) for n in sources},
                 tools={n:sha(HERE/n) for n in ["driver.py","driver_terms.py","capture.shen"]},
                 controls={"bound-variable-as-symbol":"rejected by capture_exact"},
                 scope="resolved dm.run through local application summaries")
    if replay:
        require(receipt==read(HERE/"driver.json"),"different driver evidence")
    write(out/"driver.json",receipt)
    print("Checked KLambda resolution, both TC1 traces and application agreement")


if __name__ == "__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from",dest="base",required=True,type=Path)
    p.add_argument("--kernel",required=True,type=Path)
    p.add_argument("--name",default="driver_check")
    p.add_argument("--replay",action="store_true")
    args=p.parse_args()
    check(args.base.resolve(),args.kernel,args.name,args.replay)
