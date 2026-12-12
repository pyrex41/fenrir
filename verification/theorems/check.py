"""Rebuild and prove the measured Solo5 compact load pairs on macOS ARM64."""
import argparse
from copy import deepcopy
import json
import os
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tarfile

HERE = Path(__file__).resolve().parent
sys.dont_write_bytecode = True
tools = runpy.run_path(str(HERE.parent/"solo5-speed/prove-prefix.py"))
from toolchain import IMAGE, KERNEL, container, require, sha
from linked import recover, TIMES
from reconstruct import theorem, site_proof


def produce(kernel, jit, sites, out):
    require(sha(kernel) == KERNEL, "expected locked kernel 43.7 archive")
    with tarfile.open(kernel) as archive:
        archive.extractall(out, filter="data")
    lib = out/"ShenOSKernel-43.7/lib"
    words = [s["words"] for s in sites]
    x, y, z = words[0]
    # Flip a register, change a base, skip a slot, reverse offset sign,
    # alias the destinations, clobber base, use XZR and change opcode.
    bad = [[x, y, z ^ 1], [x, y ^ 32, z], [x, y+1024, z], [x, y, z ^ (1 << 21)],
           [x, y-1, z-1024], [x-2, y, z-2], [x+29, y, z+29], [x ^ (1 << 22), y, z]]
    (out/"words.json").write_text(json.dumps(words+bad))

    def run(d, src):
        with (d/"search.log").open("w") as log:
            return subprocess.run([jit, "script", src, jit.parents[1]/"lib", lib, out/"words.json"],
                                  cwd=d, stdin=subprocess.DEVNULL, stdout=log,
                                  stderr=subprocess.STDOUT, timeout=45).returncode

    source = HERE/"prove.shen"
    require(run(out, source) == 0, "UNKNOWN: see search.log")
    fields, tree = json.loads((out/"result.json").read_bytes())
    require(len(fields) == len(words)+len(bad) and fields[len(words):] == [[]]*len(bad),
            "sequent control failed")
    for site, args in zip(sites, fields[:len(words)], strict=True):
        site["fields"] = args
    # Omit only the second read fact in a fresh prover. Failure to find a
    # proof must never fall through to an independent, hardcoded proof.
    neg = out/"missing"
    neg.mkdir()
    fact = "[fp-load ptr [next off] hi]"
    text = source.read_text()
    require(text.count(fact) == 1, "missing control premise")
    (neg/"missing.shen").write_text(text.replace(fact, ""))
    code = run(neg, neg/"missing.shen")
    log = (neg/"search.log").read_text()
    require(code == 1 and "is unproved" in log and "UNKNOWN: no THORN proof" in log
            and not (neg/"result.json").exists(), "missing premise control failed")
    return tree


def check(out, tree, sites):
    generic = theorem(tree)
    bindings = [site_proof(i, s["words"], s["fields"]) for i, s in enumerate(sites)]
    (out/"Sites.v").write_text(generic + "".join(bindings))
    shutil.copyfile(HERE/"Pair.v", out/"Pair.v")
    # Use a well-formed THORN leaf in the wrong place. It passes the
    # structural decoder and must fail at the corresponding Rocq subgoal.
    forged = deepcopy(tree)
    scalar, paired = forged[3:]
    scalar[4][3] = paired[-1]  # first LDR now uses the upper cell
    (out/"BadStep.v").write_text(theorem(forged))
    x, y, z = sites[0]["words"]
    (out/"BadWord.v").write_text(generic + site_proof(0, [x, y, z ^ 1], sites[0]["fields"]))
    result = container(out, """
mkdir -p .tools/rocq
for f in /proof/debs/*.deb; do dpkg-deb -x "$f" .tools/rocq; done
cd /proof
buri/scripts/rocq coqc -q Pair.v
buri/scripts/rocq coqc -q Sites.v
buri/scripts/rocq coqchk -silent Sites
for control in BadStep BadWord; do
  if buri/scripts/rocq coqc -q "$control.v" > "$control.log" 2>&1; then exit 1
  else test "$?" = 1; fi
done
""", "proof.log", timeout=420)
    require(result.splitlines() == ["Closed under the global context"]*(1+len(sites)),
            "assumption audit failed")
    step = (out/"BadStep.log").read_text()
    word = (out/"BadWord.log").read_text()
    require('The term "high"' in step and "expected to have type" in step, "bad step control")
    require('Unable to unify "true"' in word and "matches" in word, "bad word control")
    require(sha(out/"Pair.v") == sha(HERE/"Pair.v"), "changed semantics")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--kernel", type=Path, required=True)
    parser.add_argument("--from", dest="base", type=Path, required=True, help="prove-add work dir")
    parser.add_argument("-o", dest="out", type=Path, required=True, help="fresh scratch directory")
    parser.add_argument("--replay", action="store_true")
    args = parser.parse_args()
    out = args.out.resolve()
    jit = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()/"bin/shen-jit"
    sources = {name: sha(HERE/name) for name in
               ["prove.shen", "Pair.v", "linked.py", "reconstruct.py", "check.py",
                "../solo5-speed/prove-prefix.py", "../contracts/toolchain.py"]}
    tools["stage"](args.base.resolve(), out)
    sites = recover(out, jit)
    tree = produce(args.kernel.resolve(), jit, sites, out)
    check(out, tree, sites)
    require(all(sha(HERE/name) == h for name, h in sources.items()), "proof inputs changed")
    receipt = dict(format="fenrir-compact-pairs/1", sites=sites, measurement=TIMES,
                   kernel=KERNEL, jit=sha(jit), coqImage=IMAGE, lock=tools["LOCK"],
                   launcher=tools["LAUNCHER"], closed=1+len(sites), coqchk="Sites",
                   controls=dict(invalidTriples=8, missingRead="UNKNOWN",
                                 wrongPremise="rejected", changedInstruction="rejected"),
                   sources=sources,
                   outputs={name: sha(out/name) for name in
                            ["result.json", "Sites.v", "BadStep.v", "BadWord.v",
                             "BadStep.log", "BadWord.log", "proof.log"]})
    if args.replay:
        require(receipt == json.loads((HERE/"proof.json").read_bytes()), "different evidence")
        for name in ("result.json", "Sites.v"):
            require(sha(out/name) == sha(HERE/name), "changed retained "+name)
    (out/"proof.json").write_text(json.dumps(receipt, indent=2, sort_keys=True)+"\n")
    print(f"Checked THORN reconstruction and {len(sites)} linked pairs, coqchk and controls passed")


if __name__ == "__main__":
    main()
