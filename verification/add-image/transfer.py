"""Check the memory operation equations and the little-endian pair layout."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import audit_ordered
from toolchain import container

MODULES = {"FrameBytes": [[], []], "SailTransfer": [AXIOMS]*3,
           "SailData": [[]]*4, "SailBytes": [[]]*4}


def run(base, replay):
    d = base/"transfer"
    d.mkdir()
    inputs = {"frame": base/"frame", "architecture": base/"sail"}
    for name, src in inputs.items():
        require(read(src/(name+".json")) == read(HERE/(name+".json")), "changed "+name)
    for f in (base/"process").glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    require(sha(d/"Image.vo") == sha(base/"sail/Image.vo"), "different linked image")
    shutil.copyfile(base/"sail/SailCall.vo", d/"SailCall.vo")
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"), d/(name+".v"))
    require(sha(d/"FrameBytes.v") == read(HERE/"frame.json")["sources"]["FrameBytes.v"],
            "wrong frame specification")
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    container(base, "cd /proof/transfer; sh join.sh "+" ".join(MODULES),
              "transfer/proof.log", timeout=5400)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    receipt = dict(format="fenrir-sail-transfer/1",
                   prior={n:sha(src/(n+".json")) for n,src in inputs.items()},
                   assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                   files={n:sha(d/(n+".v")) for n in MODULES},
                   tools={n:sha(HERE/n) for n in ("sail/join.sh","transfer.py")},
                   scope="STP, STR and LDP equations and byte layout, access effects open")
    if replay:
        require(receipt == read(HERE/"transfer.json"), "changed memory proof")
    write(d/"transfer.json", receipt)
    print("Checked the linked transfer equations and both little-endian spill layouts")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
