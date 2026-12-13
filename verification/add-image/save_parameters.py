"""Replay the lower-range walk and guard write from the first-save proof."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from architecture import REAL_CHOICE, audit_ordered
from sail import AXIOMS
from toolchain import container
from audit import stage

MODULES = {
    "SailRange": [[], [], REAL_CHOICE, []],
    "SailWalkFull": [[], [], [], REAL_CHOICE],
    "SailWalkRequest": [[], REAL_CHOICE],
    "SailWalkSave": [AXIOMS, AXIOMS],
    "SailWalkGuard": [REAL_CHOICE, AXIOMS],
}


def run(base, replay):
    previous = base/"first_save"
    stage(previous, "first_save")
    d = base/"save_parameters"
    d.mkdir()
    for obj in previous.glob("*.vo"):
        require(obj.stem not in MODULES, "unexpected previous object "+obj.name)
        shutil.copyfile(obj, d/obj.name)
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"), d/(name+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    container(base, "cd /proof/save_parameters; sh join.sh "+" ".join(MODULES),
              "save_parameters/proof.log", timeout=2400)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-save-parameters/1",
                  prior={"first_save": sha(previous/"first_save.json")},
                  files={n: sha(d/(n+".v")) for n in MODULES},
                  tools={"sail/join.sh": sha(d/"join.sh"), "save_parameters.py": sha(Path(__file__))},
                  assumptions=MODULES, coqchk=[*MODULES, "Capture"],
                  scope="Two lookups and guard writes from one constructed snapshot. Translation and boot open.")
    if replay:
        require(result == read(HERE/"save_parameters.json"), "changed parameter proof")
    write(d/"save_parameters.json", result)
    print("Both parameter lookups checked. Translation and boot remain open.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--from", dest="base", type=Path, required=True)
    parser.add_argument("--replay", action="store_true")
    args = parser.parse_args()
    run(args.base.resolve(), args.replay)
