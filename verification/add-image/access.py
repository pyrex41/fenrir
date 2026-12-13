"""Replay compiler proofs for the reporter stack and aligned memory operations."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container

MODULES = {
    "SailReadOnly": [[]] * 3,
    "SailAlign": [[]] * 3,
    "SailStack": [[]] + [REAL_CHOICE] * 3,
    "SailProfile": [[]] * 4,
    "SailPrefix": [[]] * 5 + [REAL_CHOICE] * 2,
    "SailSingle": [REAL_CHOICE] * 2,
    "SailStackPath": [[], [], AXIOMS, AXIOMS, REAL_CHOICE, [], AXIOMS],
    "SailAccess": [REAL_CHOICE, REAL_CHOICE, REAL_CHOICE, REAL_CHOICE, AXIOMS, AXIOMS],
    "SailInputs": [AXIOMS, AXIOMS],
}


def run(base, replay):
    previous = base/"reporter"
    prior = previous/"reporter.json"
    require(read(prior) == read(HERE/prior.name), "different joint call proof")
    for module, digest in read(prior)["files"].items():
        require(sha(previous/(module+".v")) == sha(HERE/(module+".v")) == digest,
                "different input "+module)
    d = base/"access"
    d.mkdir()
    for f in previous.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for module in MODULES:
        shutil.copyfile(HERE/(module+".v"), d/(module+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    require(sha(d/"join.sh") == read(prior)["tools"]["sail/join.sh"], "changed kernel command")
    container(base, "cd /proof/access; sh join.sh "+" ".join(MODULES),
              "access/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-reporter-preconditions/1", prior={"reporter":sha(prior)},
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","access.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="idle sampling, stack and GPR access prefixes. Descriptors and memory completion open")
    if replay:
        require(result == read(HERE/"access.json"), "changed access proof")
    write(d/"access.json", result)
    print("Checked reporter access prefixes and the sample-state counterexample.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
