"""Put the TC1 driver and the architectural arithmetic proof in one Rocq environment."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS, audit
from toolchain import container

MODULES = {
    "SailDecode": (1, 1), "SailArithmetic": (0, 2), "SailStep": (2, 0),
    "SailBranch": (1, 1), "SailChoice": (1, 0), "SailTarget": (0, 1),
    "SailNext": (1, 0), "SailWitness": (1, 1), "SailJoin": (3, 1),
}


def check(base, name, replay):
    require(name.isascii() and name.isidentifier(), "bad directory name")
    out = base/name
    out.mkdir()
    for key, folder in (("process","process"), ("branch","sail")):
        require(read(base/folder/(key+".json")) == read(HERE/(key+".json")), "wrong "+key)
    for f in (base/"process").glob("*.vo"):
        shutil.copyfile(f, out/f.name)
    for n in MODULES:
        shutil.copyfile(HERE/(n+".v"), out/(n+".v"))
    shutil.copyfile(HERE/"sail/join.sh", out/"join.sh")
    container(base, "cd /proof/"+name+"; sh join.sh "+" ".join(MODULES),
              name+"/proof.log", timeout=5400)
    for n, counts in MODULES.items():
        audit(out/(n+".audit"), *counts)
    receipt = dict(format="fenrir-joined-add/1",process=sha(HERE/"process.json"),
                   branch=sha(HERE/"branch.json"),coqchk=[*MODULES, "Capture"],
                   closed=sum(c for _,c in MODULES.values()),decoderAssumptions=AXIOMS,
                   tools={n:sha(HERE/n) for n in ("join.py","sail/join.sh")},
                   inputs={n:sha(out/(n+".v")) for n in MODULES},
                   scope="local process and architectural ADDS and B.VC with PC fragments")
    if replay:
        require(receipt == read(HERE/"joined.json"),"changed joined proof")
    write(out/"joined.json",receipt)
    print("Checked the local process together with the Arm arithmetic and PC results")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", required=True, type=Path)
    p.add_argument("--name", default="joined")
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    check(args.base.resolve(),args.name,args.replay)
