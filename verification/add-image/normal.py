"""Check the five in-range instruction fragments and the Sail choice contract."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import audit_ordered
from toolchain import container

MODULES = {
    "SailLegal": [[], [], []],
    "SailCheckMark": [AXIOMS, AXIOMS],
    "SailReturnPath": [],
    "SailReturnSafe": [AXIOMS] * 4,
    "SailSuccess": [[], AXIOMS, AXIOMS],
    "SailInvoke": [[], AXIOMS, AXIOMS, AXIOMS],
}


def run(base, replay):
    d = base/"sail"
    prior = read(d/"cycle.json")
    require(prior == read(HERE/"cycle.json"), "different cycle proof")
    for name, digest in prior["files"].items():
        require(sha(d/(name+".v")) == digest, "changed dependency "+name)
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"), d/(name+".v"))
    require(sha(d/"prove.sh") == sha(HERE/"sail/prove.sh"), "wrong kernel check script")
    container(base, "sh /proof/sail/prove.sh "+" ".join(MODULES), "sail/normal.log", timeout=5400)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    receipt = dict(format="fenrir-arm-normal/1", cycle=sha(d/"cycle.json"),
                   coqchk=list(MODULES), assumptions=MODULES,
                   files={n:sha(d/(n+".v")) for n in MODULES}, tool=sha(HERE/"normal.py"),
                   scope="in-range call decoder and PC fragments under legal choices and initial ELF mapping")
    if replay:
        require(receipt == read(HERE/"normal.json"), "different normal call proof")
    write(d/"normal.json", receipt)
    print("In-range call fragments checked under the explicit Sail choice contract")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
