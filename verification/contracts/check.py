"""Rebuild checked carry evidence. Only a fresh full run produces a report."""
import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess

from capture import check_capture, source_map
from render import generate
from signed.terms import render
from toolchain import BURI, IMAGE, audit, container, prepare, require, sha

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
MODEL = ROOT/"models/tc0/i64.shen"
JIT = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
EXE = JIT/"bin/shen-jit"


def run_shen(script, cwd, log, *args):
    with log.open("w") as f:
        subprocess.run([EXE, "script", script, *args], cwd=cwd, check=True,
                       stdout=f, stderr=subprocess.STDOUT, timeout=120)


def capture(out, kernel):
    buri = out/"buri"
    shutil.copy(HERE/"narrow-hash.shen", buri)
    original = (buri/"tests/contracts.shen").read_text()
    marker = '(load "shen/contract-cert.shen")'
    require(original.count(marker) == 1, "changed Búri test harness")
    (buri/"map.shen").write_text(original.replace(marker, marker+'\n(load "narrow-hash.shen")'))
    run_shen("map.shen", buri, out/"map.log")
    require((out/"map.log").read_text().splitlines()[-1] == "BURI_TESTS_OK 19", "map controls")
    mutant = out/"mutant"
    mutant.mkdir()
    source = MODEL.read_text()
    require(source.count("(> S 9)") == 1, "changed threshold")
    (mutant/"i64.shen").write_text(source.replace("(> S 9)", "(> S 10)"))
    for folder, src, witness in [(out, MODEL, ["0", "1"]), (mutant, mutant/"i64.shen", ["10"])]:
        path = folder/"real.json"
        run_shen("verification/contracts/capture.shen", ROOT, folder/"capture.log",
                 src, JIT/"lib", path, buri, HERE)
        raw, case = check_capture(path, witness)
        (folder/"CarryTerm.v").write_text(generate(case))
        if folder == out:
            (out/"Terms.v").write_text(render(raw["definitions"]))
            deps = source_map(src, raw["definitions"], kernel, buri)
            fingerprint = case["certificate"][3][2]
        else:
            require(fingerprint != case["certificate"][3][2], "unchanged proposal identity")
    return deps


def compile_proofs(out):
    for name in ["Machine.v", "Carry.v", "NarrowHash.v"]:
        shutil.copy(HERE/name, out)
    for name in ["Bounds.v", "Borrow.v"]:
        shutil.copy(HERE/"signed"/name, out)
    bad = out/"rank"
    bad.mkdir()
    rank = "[], _::_ | _::_, [] => 1"
    proof = (out/"Carry.v").read_text()
    require(proof.count(rank) == 1, "changed decrease control")
    (bad/"Carry.v").write_text(proof.replace(rank, rank[:-1]+"0"))
    result = container(out, """
cd /proof
compile() { /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }
for name in NarrowHash Machine CarryTerm Carry Terms Borrow Bounds; do compile "$name"; done
cp Machine.vo Carry.v mutant/
cp Machine.vo CarryTerm.vo rank/
cd mutant
compile CarryTerm
if compile Carry > threshold.log 2>&1; then exit 1; else test "$?" = 1; fi
cd ../rank
if compile Carry > decrease.log 2>&1; then exit 1; else test "$?" = 1; fi
""", "proof.log", timeout=600)
    require(result.splitlines() == ["Closed under the global context"] * 11, "assumption audit")
    for log in [out/"mutant/threshold.log", out/"rank/decrease.log"]:
        log.write_text(log.read_text().rstrip()+"\n")
    threshold = (out/"mutant/threshold.log").read_text()
    decrease = (out/"rank/decrease.log").read_text()
    require('Found no subterm matching "x + (y + c) >? 9"' in threshold, "wrong threshold failure")
    require("Cannot find witness" in decrease and 'File "./Carry.v", line 16,' in decrease,
            "wrong rank failure")


def finish(out, inputs, count, deps, replay):
    print("Checking the compiled Búri and Fenrir proof objects", flush=True)
    container(out, """
cd /proof
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri NarrowHash Carry Borrow Bounds
""", "check-fenrir.log")
    container(out, "scripts/rocq coqchk -silent -Q rocq Buri Buri.Audit_Contracts", "check-buri.log")
    files = ["Terms.v", "real.json", "real.json.carry", "CarryTerm.v", "mutant/real.json",
             "mutant/real.json.carry", "mutant/CarryTerm.v", "mutant/threshold.log", "rank/decrease.log"]
    report = dict(
        format="fenrir-carry-v1", buri=BURI, image=IMAGE, buriSources=inputs,
        sources={str(p.relative_to(ROOT)): sha(p) for p in sorted([
            MODEL, MODEL.with_name("pure-call-machine.shen"), ROOT/"flake.lock", ROOT/"flake.nix",
            *(p for p in HERE.rglob("*") if p.suffix in (".py", ".shen", ".v"))])},
        jit={name: sha(JIT/name) for name in ["bin/shen-jit", "VERSION", "lib/json.shen", "lib/json.shenmod"]},
        dependencies=deps, outputs={name: sha(out/name) for name in files},
        auditClosed=count, coqchk=["Buri.Audit_Contracts", "NarrowHash", "Carry", "Borrow", "Bounds"],
        mapTests=19, rawShape="rejected body-shape", loweredShape="accepted with obligations",
        machine=["carry_total", "carry_run", "borrow_correct"],
        conditional={"fits_positive": "comparison", "fits_negative": "comparison",
                     "checked_branch": "fits and successful printing"}, checkedI64Add="OPEN",
        controls=["stale", "missing-measure", "threshold", "decrease"])
    if replay:
        require(json.loads((replay/"report.json").read_text()) == report, "different proof inputs or results")
        for name in files:
            require(sha(replay/name) == report["outputs"][name], f"stale evidence {name}")
    (out/"report.json").write_text(json.dumps(report, sort_keys=True, indent=2)+"\n")
    print("PASS carry_total and carry_run. Checked signed addition remains OPEN.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("-o", required=True, type=Path, help="new work directory")
    parser.add_argument("--buri", type=Path, default=ROOT.parent/"buri", help="local Git repository")
    parser.add_argument("--kernel", required=True, type=Path, help="locked ShenOSKernel-43.7.tar.gz")
    parser.add_argument("--debs", type=Path, default=ROOT/"build/rocq-debs", help="package cache")
    parser.add_argument("--fetch", action="store_true", help="download missing locked debs from Ubuntu")
    parser.add_argument("--replay", type=Path, help="compare all inputs and outputs with retained evidence")
    args = parser.parse_args()
    out = args.o.resolve()
    out.mkdir(parents=True)
    print("Preparing pinned Búri, Shen capture and controls", flush=True)
    inputs = prepare(out, args.buri, args.debs, args.fetch)
    deps = capture(out, args.kernel)
    print("Compiling Búri contract audit and arithmetic proofs", flush=True)
    count = audit(out)
    compile_proofs(out)
    finish(out, inputs, count, deps, args.replay)


if __name__ == "__main__":
    main()
