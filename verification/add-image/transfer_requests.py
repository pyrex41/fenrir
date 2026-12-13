"""Replay compiler proofs for the three memory instructions in pair.fen."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container

MODULES = {
    "SailDescriptor": [REAL_CHOICE] * 4,
    "SailLabels": [[], REAL_CHOICE, REAL_CHOICE, REAL_CHOICE],
    "SailGpr": [[], REAL_CHOICE, REAL_CHOICE, REAL_CHOICE, AXIOMS, REAL_CHOICE, AXIOMS],
    "SailStage": [[]] * 4,
    "SailIssue": [[], [], [], REAL_CHOICE],
    "SailStore": [AXIOMS] * 3,
    "SailFirst": [[], REAL_CHOICE, REAL_CHOICE],
    "SailStackRequests": [REAL_CHOICE, AXIOMS, AXIOMS],
    "SailThree": [AXIOMS],
    "SailSourceRequests": [AXIOMS, AXIOMS],
}


def run(base, replay):
    previous = base/"access"
    prior = previous/"access.json"
    require(read(prior) == read(HERE/prior.name), "different access proof")
    for module, digest in read(prior)["files"].items():
        require(sha(previous/(module+".v")) == sha(HERE/(module+".v")) == digest,
                "different input "+module)
    d = base/"transfer_requests"
    d.mkdir()
    for f in previous.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for module in MODULES:
        shutil.copyfile(HERE/(module+".v"), d/(module+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    require(sha(d/"join.sh") == read(prior)["tools"]["sail/join.sh"], "changed kernel command")
    container(base, "cd /proof/transfer_requests; sh join.sh "+" ".join(MODULES),
              "transfer_requests/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-transfer-requests/1", prior={"access":sha(prior)},
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","transfer_requests.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="Captured source and three separate decoder prefixes. Memory completion and boot open")
    if replay:
        require(result == read(HERE/"transfer_requests.json"), "changed transfer proof")
    write(d/"transfer_requests.json", result)
    print("Checked five GPR descriptors and the first request of each reporter memory instruction.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
