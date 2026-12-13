"""Recheck the call's remaining decoder equations and universal event-tree obligations."""
import argparse
from pathlib import Path
import re
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from toolchain import container

# Follow Print Assumptions in declaration order, including the separate
# dependency of the generic progress proof on Sail's default real choice.
REAL_CHOICE = ["ClassicalDedekindReals.sig_forall_dec"]
MODULES = {
    "SailCall": [AXIOMS] * 13,
    "SailSafety": [REAL_CHOICE, AXIOMS, []],
    "SailControls": [AXIOMS, [], [], []],
    "SailRetry": [AXIOMS, [], AXIOMS, AXIOMS, AXIOMS, AXIOMS],
    "SailHandler": [AXIOMS, [], AXIOMS],
}


def audit_ordered(path, expected):
    log = path.read_text()
    blocks = re.split(r"^(Axioms:|Closed under the global context)$", log, flags=re.M)
    require(not blocks[0].strip(), "unexpected audit prefix in "+str(path))
    actual = []
    for label, body in zip(blocks[1::2], blocks[2::2], strict=True):
        names = sorted(re.findall(r"^([\w.]+)(?=\s*:)", body, re.M))
        require(bool(names) == (label == "Axioms:"), "bad assumption block")
        actual.append(names)
    require(actual == expected, "unexpected assumptions in "+str(path))


def run(base, replay):
    d=base/"sail"
    require(read(d/"sail.json")==read(HERE/"sail.json"),"wrong Sail build")
    for n in MODULES:
        shutil.copyfile(HERE/(n+".v"),d/(n+".v"))
    container(base,"""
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
for n in SailCall SailSafety SailControls SailRetry SailHandler; do
  coqc -q "$@" "$n.v" >"$n.audit"
done
coqchk -silent "$@" SailHandler SailWitness SailCompose
""","sail/architecture.log",timeout=5400)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    require(read(d/"branch.json")==read(HERE/"branch.json"),"wrong branch proof")
    for n,h in read(d/"branch.json")["files"].items():
        require(sha(d/(n+".v"))==h, "changed branch source "+n)
    receipt=dict(format="fenrir-call-architecture/1",branch=sha(d/"branch.json"),
                 coqchk=["SailHandler","SailWitness","SailCompose"],
                 assumptions=MODULES,closed=sum(v.count([]) for v in MODULES.values()),
                 files={n:sha(d/(n+".v")) for n in MODULES},tool=sha(HERE/"architecture.py"),
                 scope="call decoding and selected register-only effects, including the SEE counterexample")
    if replay:
        require(receipt==read(HERE/"architecture.json"),"different Arm results")
    write(d/"architecture.json",receipt)
    print("Call decoder equations and selected universal register-only effects checked")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from",dest="base",type=Path,required=True)
    p.add_argument("--replay",action="store_true")
    args=p.parse_args()
    run(args.base.resolve(),args.replay)
