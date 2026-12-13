"""Recheck both call paths with the extended driver store in one kernel environment."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
import architecture
import cycle
import normal
from toolchain import container


# SailCall depends on Image and the architecture alone. Every other module
# below is recompiled here because it can depend on the driver's larger Link.
MODULES = {
    **{k:v for k,v in architecture.MODULES.items() if k != "SailCall"},
    "StepSource": [],
    **cycle.MODULES,
    **normal.MODULES,
    "SailTrap": [AXIOMS] * 4,
    "SailRoute": [AXIOMS] * 3,
    "SailOverflow": [[], AXIOMS],
    "SailExclusive": [[], AXIOMS, AXIOMS],
    "SailProgram": [[], AXIOMS, AXIOMS],
}


def run(base, replay):
    d = base/"paths"
    d.mkdir()
    sail = base/"sail"
    joined = base/"joined"
    required = {"joined": joined, "cycle": sail, "architecture": sail}
    for name, directory in required.items():
        receipt = name+".json"
        require(read(directory/receipt) == read(HERE/receipt), "different "+name)
    require(sha(joined/"Image.vo") == sha(sail/"Image.vo"), "different linked image")
    for f in joined.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    shutil.copyfile(sail/"SailCall.vo", d/"SailCall.vo")
    for name in MODULES:
        src = (sail if name == "StepSource" else HERE)/(name+".v")
        shutil.copyfile(src, d/src.name)
    for stage in ("cycle", "architecture"):
        for name, digest in read(sail/(stage+".json"))["files"].items():
            if name in MODULES:
                require(sha(d/(name+".v")) == digest, "different "+name)
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    container(base, "cd /proof/paths; sh join.sh "+" ".join(MODULES),
              "paths/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        architecture.audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-source-and-fragments/1",
                  prior={n:sha(p/(n+".json")) for n,p in required.items()},
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","paths.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="local process, in-range call and overflow through reporter entry")
    if replay:
        require(result == read(HERE/"paths.json"), "different program proof")
    write(d/"paths.json", result)
    print("Checked source and instruction fragments. Overflow stops before STP.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
