"""Check the linked conditional branch in the same Arm build as sail.py."""
import argparse
from pathlib import Path
import shutil
import subprocess

from native import HERE, read, require, sha, write
from sail import AXIOMS, audit
from toolchain import BURI, container

UPSTREAM = {
    "BuriArmDecode": "e769cb236d26ce9d70377d98e08d8245b23cb8f929edfd73e730077e53737585",
    "BuriArmPC": "ba7c58b3a02347b77eebaefdc435103c758f645e9eb50ad01a9ebac1788e32e3",
}
# Number of statements depending on the imported decoder, then closed statements.
MODULES = {"SailBranch": (1,1), "SailChoice": (1,0), "SailTarget": (0,1),
           "SailNext": (1,0), "SailWitness": (1,1)}


def run(d, repo, replay):
    require(read(d/"sail.json") == read(HERE/"sail.json"), "different Arm proof")
    for n, digest in read(d/"sail.json")["files"].items():
        require(sha(d/n) == digest, "changed Arm proof source "+n)
    for name, expected in UPSTREAM.items():
        dest = d/"arm"/(name+".v")
        dest.write_bytes(subprocess.check_output(
            ["git", "-C", repo, "show", f"{BURI}:ports/arm/coq/{name}.v"], timeout=60))
        require(sha(dest) == expected, "different upstream "+name)
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"),d/(name+".v"))
    container(d.parent, """
export PATH=/proof/buri/.tools/rocq/usr/bin:$PATH
export OCAMLFIND_CONF=/proof/buri/.tools/rocq/etc/ocamlfind.conf
export OCAMLPATH=/proof/buri/.tools/rocq/usr/lib/ocaml
export COQLIB=/proof/buri/.tools/rocq/usr/lib/ocaml/coq
cd /proof/sail
ulimit -s 65536
std=$PWD/stdpp-coq-stdpp-1.10.0
sail=$PWD/coq-sail-6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7/src-stdpp
set -- -Q "$std/stdpp" stdpp -Q "$std/stdpp_bitvector" stdpp.bitvector \\
       -Q "$sail" SailStdpp -R model SailArm -Q arm BuriArm -Q /proof/buri/rocq Buri
for n in arm/BuriArmDecode arm/BuriArmPC """+" ".join(MODULES)+"""; do
    coqc -q "$@" "$n.v" >"$n.audit"
done
coqchk -silent "$@" SailWitness
""", "sail/branch.log", timeout=5400)
    for name, counts in MODULES.items():
        audit(d/(name+".audit"), *counts)
    receipt = dict(format="fenrir-sail-branch/1", add=sha(d/"sail.json"),
                   upstream=UPSTREAM, coqchk="SailWitness", decoderAssumptions=AXIOMS,
                   closed=sum(c for _,c in MODULES.values()),
                   files={n:sha(d/(n+".v")) for n in MODULES}, tool=sha(HERE/"branch.py"),
                   scope="EL0 ADDS and B.VC decoder trees with PC fragments")
    if replay:
        require(receipt == read(HERE/"branch.json"), "different branch result")
    write(d/"branch.json",receipt)
    print("Sail conditional branch, EL0 PC fragments and operand witness checked")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--buri", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve()/"sail", args.buri, args.replay)
