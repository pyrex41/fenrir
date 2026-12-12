"""Rebuild four local guard lemmas with the checked-add lane's locked Coq packages."""
import argparse
import json
from pathlib import Path
import shutil
import sys

HERE=Path(__file__).resolve().parent
sys.dont_write_bytecode=True
sys.path.insert(0,str(HERE.parent/"contracts"))
from toolchain import BURI, IMAGE, require, container, sha

LOCK="aea2c03806eabb1576fe031dda189747ed632f831a430877f16173544b62b8d8"
LAUNCHER="bee31190ab7bae968abc20ff98e1f8176fd15719b4c653034dc493e4dcded907"


def stage(base,out):
    out.mkdir(parents=True)
    (out/"buri/scripts").mkdir(parents=True)
    (out/"debs").mkdir()
    lock=out/"buri/rocq-packages.lock"
    launcher=out/"buri/scripts/rocq"
    for dest,expected in [(lock,LOCK),(launcher,LAUNCHER)]:
        shutil.copy2(base/dest.relative_to(out),dest)
        require(sha(dest)==expected,"unexpected Búri tool input")
    for line in lock.read_text().splitlines():
        expected,path=line.split()
        dest=out/"debs"/Path(path).name
        shutil.copyfile(base/"debs"/dest.name,dest)
        require(sha(dest)==expected,"invalid tool package")


def prove(base,out):
    stage(base,out)
    src=HERE/"prefix/Prefix.v"
    shutil.copyfile(src,out/"Prefix.v")
    # Alter the upper comparison and demand that the last capital still folds.
    text=src.read_text().split("Lemma window")[0]
    require(text.count("<=? 25")==1,"window control unavailable")
    (out/"Bad.v").write_text(text.replace("<=? 25","<=? 24")+
        "Example last_capital : fold_word word 90 = 122. Proof. reflexivity. Qed.\n")
    result=container(out,"""
mkdir -p .tools/rocq
for f in /proof/debs/*.deb; do dpkg-deb -x "$f" .tools/rocq; done
cd /proof
buri/scripts/rocq coqc -q Prefix.v
buri/scripts/rocq coqchk -silent Prefix
if buri/scripts/rocq coqc -q Bad.v >bad.log 2>&1; then exit 1; else test "$?" = 1; fi
""","proof.log",timeout=420)
    require(result.splitlines()==["Closed under the global context"]*4,"assumption audit")
    require('Unable to unify "122" with "fold_word word 90".' in (out/"bad.log").read_text(),
            "unexpected negative control")
    # Coq adds an extra empty line to errors. Normalize only trailing
    # newlines in the retained text after checking the expected diagnostic.
    log=out/"bad.log"
    log.write_bytes(log.read_bytes().rstrip(b"\n")+b"\n")
    require(sha(src)==sha(out/"Prefix.v"),"changed theorem source")
    receipt=dict(buri=BURI,image=IMAGE,lock=LOCK,launcher=LAUNCHER,proof=sha(src),closed=4,
                 coqchk="Prefix",negative=sha(out/"Bad.v"),failure=sha(out/"bad.log"))
    (out/"proof.json").write_text(json.dumps(receipt,indent=2,sort_keys=True)+"\n")
    return receipt


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("checked_add",type=Path,help="tool cache from fenrir prove-add")
    parser.add_argument("work",type=Path,help="new scratch directory")
    parser.add_argument("--replay",action="store_true")
    args=parser.parse_args()
    receipt=prove(args.checked_add.resolve(),args.work.resolve())
    if args.replay:
        require(receipt==json.loads((HERE/"prefix/proof.json").read_bytes()),"changed evidence")
    print("Four closed local lemmas, coqchk and changed-window control passed")
