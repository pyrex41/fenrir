"""Extend a locally built checked-add workspace with three local proofs."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from side import ROOT, render
from toolchain import container, require, sha

HERE = Path(__file__).resolve().parent
JIT = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
PROOFS = ["Branches.v","Storage.v","AddFlag.v"]
INPUTS = ["typing/checker.shen","backends/arm64/perceus.shen","runtime/native/heap.h",
          "backends/arm64/scalar.shen","backends/arm64/rc-emit.shen"]


def check_base(base):
    full = json.loads((base/"checked-add.json").read_text())
    require(full["baseReport"] == sha(base/"report.json"), "unmatched base proof")
    carry = json.loads((base/"report.json").read_text())
    for folder, data in [(ROOT,carry["sources"]),(JIT,carry["jit"]),
                         (ROOT/"verification/decimal",full["sources"]),
                         (base,carry["outputs"]),(base,full["outputs"]),
                         (base/"buri",carry["buriSources"])]:
        for name, expected in data.items():
            require(sha(folder/name) == expected, "changed dependency "+name)
    require(full["coqchk"] == "CheckedAdd", "missing checked-add proof")
    return sha(base/"checked-add.json")


def main():
    parser = argparse.ArgumentParser(description=__doc__,prog="fenrir prove-sides")
    parser.add_argument("--from", dest="base", required=True, type=Path,
                        help="local working directory built by fenrir prove-add")
    parser.add_argument("--replay", type=Path, help="expected evidence directory")
    parser.add_argument("-o", required=True, type=Path, help="new subdirectory of --from")
    args = parser.parse_args()
    base, out = args.base.resolve(), args.o.resolve()
    require(out.parent == base and out.name.isidentifier() and out.name.isascii(),
            "output must be an immediate subdirectory of --from with a simple identifier")
    cap = check_base(base)
    out.mkdir()
    files = [ROOT/path for path in INPUTS] + [HERE/path for path in [*PROOFS,"side.py","verify.py","capture.shen"]]
    inputs = {str(p.relative_to(ROOT)):sha(p) for p in files}
    with (out/"capture.log").open("w") as f:
        subprocess.run([JIT/"bin/shen-jit","script",HERE/"capture.shen",JIT/"lib",out/"side.json"],
                       cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, check=True, timeout=90)
    (out/"SideTerms.v").write_text(render(out/"side.json"))
    for name in PROOFS:
        shutil.copy(HERE/name,out)
    # A fresh set of objects in this directory. Recheck the full transitive
    # dependencies of the side theorems including the signed addition proof.
    result = container(base, """
cd /proof/"""+out.name+"""
cp ../*.vo .
for name in SideTerms Branches Storage AddFlag; do
  /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$name.v"
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Branches Storage AddFlag
""",out.name+"/proof.log",timeout=900)
    require(result.splitlines()==["Closed under the global context"]*5,"assumption audit")
    require(cap==check_base(base) and inputs=={str(p.relative_to(ROOT)):sha(p) for p in files},
            "input drift")
    report = dict(format="fenrir-side-lemmas-v1",base=cap,sources=inputs,
                  outputs={n:sha(out/n) for n in ["side.json","SideTerms.v"]},
                  coqchk=["Branches","Storage","AddFlag"],closed=5,
                  obligations={"dynamicUse":"OPEN","ownership":"OPEN","arm64Preservation":"OPEN"})
    if args.replay:
        require(json.loads((args.replay/"sides.json").read_text()) == report, "stale proof report")
        for name,h in report["outputs"].items():
            require(sha(args.replay/name)==h,"changed "+name)
    (out/"sides.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print("PASS branch counts, storage capacity and mathematical signed overflow bit")


if __name__ == "__main__":
    main()
