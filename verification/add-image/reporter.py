"""Compose address calculations, register fragments and the byte specification."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container


MODULES = {
    "SailSpill": [[], [], AXIOMS],
    "SailSite": [REAL_CHOICE] + [AXIOMS] * 8,
    "SailLocation": [AXIOMS, AXIOMS],
    "SailConfig": [AXIOMS],
    "SailLinkReturn": [AXIOMS, AXIOMS],
    "SailResume": [AXIOMS, AXIOMS],
    "SailReporter": [AXIOMS, AXIOMS],
    "SailPair": [AXIOMS, AXIOMS],
}


def run(base, replay):
    d = base/"reporter"
    d.mkdir()
    prior = {}
    for stage in ("paths", "transfer"):
        source = base/stage
        receipt = source/(stage+".json")
        previous = read(receipt)
        require(previous == read(HERE/receipt.name), "different "+stage)
        prior[stage] = sha(receipt)
        for name, digest in previous["files"].items():
            require(sha(source/(name+".v")) == digest, "changed proof "+name)
        for f in source.glob("*.vo"):
            if (d/f.name).exists():
                require(sha(d/f.name) == sha(f), "different dependency "+f.name)
            else:
                shutil.copyfile(f, d/f.name)
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"), d/(name+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    container(base, "cd /proof/reporter; sh join.sh "+" ".join(MODULES),
              "reporter/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-source-and-both-paths/1", prior=prior,
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","reporter.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="register fragments with STP, STR and LDP byte summaries, actual memory effects open")
    if replay:
        require(result == read(HERE/"reporter.json"), "changed reporter proof")
    write(d/"reporter.json", result)
    print("Checked the source, captured run and both call paths with three byte summaries. Memory effects remain open.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
