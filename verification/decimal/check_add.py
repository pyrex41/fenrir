"""Build the checked-add theorem after the pinned carry and Búri audit."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import sys

import link
import terms
from check import JIT, MODEL, ROOT, run_shen
from signed.terms import render
from toolchain import container, require, sha

HERE = Path(__file__).resolve().parent
BASE = HERE.parent/"contracts"
GROUPS = {"CompareTerms": "compare", "SumTerms": "sum", "TextTerms": "io", "KernelTerms": "kernel"}
PROOFS = ["Lists", "Order", "Compare", "Magnitudes", "Signed", "Strings", "DigitMap", "TextIO", "CheckedAdd"]


def inputs(out):
    base = json.loads((out/"report.json").read_text())
    for files, root in [("sources",ROOT), ("jit",JIT), ("outputs",out)]:
        for name, digest in base[files].items():
            require(sha(root/name) == digest, "changed carry dependency "+name)
    return {p.name:sha(p) for p in sorted(HERE.iterdir()) if p.suffix in (".py",".v")}


def adversarial(out):
    folder = out/"limit"
    folder.mkdir()
    src = MODEL.read_text()
    prefix = "(define tc0.i64.max-mag -> [7 0"
    require(src.count(prefix) == 1, "changed positive bound")
    (folder/"i64.shen").write_text(src.replace(prefix, prefix.replace("[7","[8")))
    path = folder/"real.json"
    run_shen("verification/contracts/capture.shen", ROOT, folder/"capture.log",
             folder/"i64.shen", JIT/"lib", path, out/"buri", BASE)
    control = json.loads(path.read_text())
    require(control["positive"] == ["ok", {"literal":"9223372036854775808"}]
            and control["negative"] == ["trap","overflow"], "wrong upper-bound control")
    (folder/"Terms.v").write_text(render(control["definitions"]))


def prove(out, kernel, replay):
    sources = inputs(out)
    print("Checking signed arithmetic on captured terms and kernel 43.7", flush=True)
    for group, kind in GROUPS.items():
        (out/(group+".v")).write_text(terms.generate(out/"real.json", kernel, kind))
    (out/"Link.v").write_text(link.generate(out))
    for proof in PROOFS:
        shutil.copyfile(HERE/(proof+".v"), out/(proof+".v"))
    adversarial(out)
    log = container(out, """
cd /proof
compile() { /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }
for n in CompareTerms SumTerms TextTerms KernelTerms Lists Order Compare Magnitudes Signed \\
         Link Strings DigitMap TextIO CheckedAdd; do
    compile "$n"
done
cp Machine.vo CarryTerm.vo Carry.vo Bounds.v limit/
cd limit
compile Terms
if compile Bounds > failure.log 2>&1; then exit 1; else test "$?" = 1; fi
""", "checked-add.log", timeout=900)
    require(log.splitlines() == ["Closed under the global context"] * 16, "checked-add assumptions")
    fail = out/"limit/failure.log"
    reason = fail.read_text().rstrip()
    require('Unable to unify "int 7" with "VNum (NInt 8)"' in reason, "unexpected upper-bound failure")
    fail.write_text(reason+"\n")
    print("Independently checking CheckedAdd and its dependencies", flush=True)
    container(out, "cd /proof; /proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri CheckedAdd",
              "check-add.log")
    require(sources == inputs(out), "proof sources changed during compilation")
    files = [group+".v" for group in GROUPS] + ["Link.v","limit/real.json","limit/Terms.v","limit/failure.log"]
    result = dict(format="fenrir-checked-add-v1", baseReport=sha(out/"report.json"),
                  sources=sources, outputs={name:sha(out/name) for name in files},
                  assumptionsClosed=16, coqchk="CheckedAdd", entry="tc0.arithmetic add",
                  theorems=["checked_add_total","checked_add_run","unique_spelling","overflow_iff"],
                  scope="captured KLambda, linked store, unbounded stack, canonical signed I64 text",
                  sourceCorrespondence="OPEN", nativePreservation="OPEN")
    if replay:
        require(result == json.loads((replay/"checked-add.json").read_text()), "stale theorem report")
        for name,digest in result["outputs"].items():
            require(sha(replay/name) == digest, "changed term or control "+name)
    (out/"checked-add.json").write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print("PASS checked_add_total and checked_add_run on captured KLambda")


def main():
    parser = argparse.ArgumentParser(description=__doc__, prog="fenrir prove-add")
    parser.add_argument("-o", required=True, type=Path, help="fresh output directory")
    parser.add_argument("--kernel", required=True, type=Path)
    parser.add_argument("--buri", type=Path, default=ROOT.parent/"buri")
    parser.add_argument("--debs", type=Path, default=ROOT/"build/rocq-debs")
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--replay", type=Path, help="directory containing checked-add.json")
    args = parser.parse_args()
    out = args.o.resolve()
    cmd = [sys.executable,BASE/"check.py","--kernel",args.kernel,"--buri",args.buri,
           "--debs",args.debs,"-o",out]
    if args.fetch:
        cmd.append("--fetch")
    subprocess.run(cmd, check=True, timeout=7500)
    prove(out, args.kernel, args.replay)


if __name__ == "__main__":
    main()
