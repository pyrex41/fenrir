"""Extend a locally built checked-add workspace with local proofs."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from side import ROOT, assembly, render
from toolchain import container, require, sha

HERE = Path(__file__).resolve().parent
JIT = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
PROOFS = ["Branches.v","Storage.v","AddFlag.v","Fragment.v","Derive.v","Transport.v"]
INPUTS = ["typing/checker.shen","backends/arm64/perceus.shen","runtime/native/heap.h",
          "backends/arm64/scalar.shen","backends/arm64/handlers.shen","backends/arm64/rc-emit.shen"]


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
    files = [ROOT/path for path in INPUTS] + [HERE/path for path in [*PROOFS,"side.py","verify.py","capture.shen","emit.shen"]]
    inputs = {str(p.relative_to(ROOT)):sha(p) for p in files}
    with (out/"capture.log").open("w") as f:
        subprocess.run([JIT/"bin/shen-jit","script",HERE/"capture.shen",JIT/"lib",out/"side.json"],
                       cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, check=True, timeout=90)
    (out/"SideTerms.v").write_text(render(out/"side.json"))
    for name in PROOFS:
        shutil.copy(HERE/name,out)
    with (out/"emit.log").open("w") as f:
        subprocess.run([JIT/"bin/shen-jit","script",HERE/"emit.shen",out],
                       cwd=ROOT, stdout=f, stderr=subprocess.STDOUT, check=True, timeout=90)
    emitted = assembly(out)
    (out/"Assembly.v").write_text(emitted)
    (out/"invert").mkdir()
    require(emitted.count('"b.vc 1f"') == 3, "missing overflow branches")
    (out/"invert/Assembly.v").write_text(emitted.replace('"b.vc 1f"', '"b.vs 1f"'))
    # A fresh set of objects in this directory. Recheck the full transitive
    # dependencies of the side theorems including the signed addition proof.
    result = container(base, """
cd /proof/"""+out.name+"""
cp ../*.vo .
for name in SideTerms Branches Storage AddFlag Assembly Fragment Derive Transport; do
  /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$name.v"
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Branches Storage AddFlag Fragment Transport
cp *.vo Fragment.v invert/
cd invert
/proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri Assembly.v
if /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri Fragment.v > failure.log 2>&1; then
    exit 1
else
    test "$?" = 1
fi
""",out.name+"/proof.log",timeout=900)
    require(result.splitlines()==["Closed under the global context"]*8,"assumption audit")
    failure = out/"invert/failure.log"
    why = failure.read_text().rstrip()
    require('Unable to unify "on_overflow Expr" with "Continue (low_signed (x + y))".' in why,
            "wrong branch control")
    failure.write_text(why+"\n")
    require(cap==check_base(base) and inputs=={str(p.relative_to(ROOT)):sha(p) for p in files},
            "input drift")
    report = dict(format="fenrir-side-lemmas-v1",base=cap,sources=inputs,
                  outputs={n:sha(out/n) for n in ["side.json","SideTerms.v","Assembly.v",
                           "expression.s","standalone.s","managed.s","invert/Assembly.v","invert/failure.log"]},
                  coqchk=["Branches","Storage","AddFlag","Fragment","Transport"],closed=8,
                  carryLowering="proper digits, carry 0 or 1, unbounded stack and heap",
                  obligations={"dynamicUse":"OPEN","ownership":"OPEN","arm64Preservation":"OPEN"})
    if args.replay:
        require(json.loads((args.replay/"sides.json").read_text()) == report, "stale proof report")
        for name,h in report["outputs"].items():
            require(sha(args.replay/name)==h,"changed "+name)
    (out/"sides.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
    print("PASS carry lowering, branch counts, storage capacity and register-add paths")


if __name__ == "__main__":
    main()
