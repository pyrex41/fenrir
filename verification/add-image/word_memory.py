"""Check the data side of the Fenrir addition reporter against Arm Sail."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container

MODULES = {
    "SailBacking": [[]] * 2,
    "SailRam": [[]] * 7,
    "SailBoundaries": [[]] * 3,
    "SailPosted": [[]],
    "SailTranslate": [REAL_CHOICE] * 2,
    "SailCommit": [[]] * 4,
    "SailReceive": [[], REAL_CHOICE],
    "SailReply": [[]] * 4,
    "SailWordStep": [[], REAL_CHOICE, REAL_CHOICE, [], []],
    "SailActions": [[]] * 4,
    "SailFinish": [[]] * 5,
    "SailFields": [[], AXIOMS, REAL_CHOICE, AXIOMS, REAL_CHOICE],
    "SailLayout": [[], AXIOMS, [], REAL_CHOICE, REAL_CHOICE, REAL_CHOICE, AXIOMS],
    "SailExecution": [[], [], [], AXIOMS],
    "SailMapControls": [[], []],
    "SailJointMemory": [AXIOMS] * 3,
}


def run(base, replay):
    previous = base/"transfer_requests"
    prior = previous/"transfer_requests.json"
    require(read(prior) == read(HERE/prior.name), "different transfer proof")
    for module, digest in read(prior)["files"].items():
        require(sha(previous/(module+".v")) == sha(HERE/(module+".v")) == digest,
                "different input "+module)
    d = base/"word_memory"
    d.mkdir()
    for f in previous.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for module in MODULES:
        shutil.copyfile(HERE/(module+".v"), d/(module+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    require(sha(d/"join.sh") == read(prior)["tools"]["sail/join.sh"], "changed kernel command")
    container(base, "cd /proof/word_memory; sh join.sh "+" ".join(MODULES),
              "word_memory/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-word-memory/1", prior={"transfer_requests":sha(prior)},
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","word_memory.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="Mapped data events and separate decoder runs conditional on translation. Boot and full cycles open")
    if replay:
        require(result == read(HERE/"word_memory.json"), "changed memory proof")
    write(d/"word_memory.json", result)
    print("Checked word effects and conditional reporter runs. Translation witnesses remain open.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
