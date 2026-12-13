"""Join the checked-add word and translation proofs at the first stack save."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container

MODULES = {
    "SailIssued": [REAL_CHOICE] * 3,
    "SailBlankAddress": [REAL_CHOICE, []] + [REAL_CHOICE] * 5,
    "SailFirstStage": [REAL_CHOICE],
    "SailStageOne": [REAL_CHOICE] * 3 + [[], REAL_CHOICE],
    "SailParameters": [REAL_CHOICE, REAL_CHOICE, [], REAL_CHOICE, [], []],
    "SailSaveStage": [REAL_CHOICE, AXIOMS, [], [], REAL_CHOICE, AXIOMS],
    "SailCandidate": [[], REAL_CHOICE, AXIOMS],
}


def run(base, replay):
    d = base/"first_save"
    d.mkdir()
    # Both stages were built over the same transfer proof. Copy its
    # dependencies once and import only the listed additional modules.
    prior = {}
    transfer = base/"transfer_requests"
    for f in transfer.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for name in ("word_memory", "translation_setup"):
        source = base/name
        receipt = source/(name+".json")
        data = read(receipt)
        require(data == read(HERE/receipt.name), "different proof "+name)
        require(data["prior"]["transfer_requests"] == sha(transfer/"transfer_requests.json")
                == sha(HERE/"transfer_requests.json"), "different transfer proof")
        require(sha(HERE/"sail/join.sh") == data["tools"]["sail/join.sh"], "different kernel command")
        prior[name] = sha(receipt)
        for module, digest in data["files"].items():
            require(sha(source/(module+".v")) == sha(HERE/(module+".v")) == digest,
                    "changed input "+module)
            obj = module+".vo"
            require(not (d/obj).exists(), "duplicate module "+module)
            shutil.copyfile(source/obj, d/obj)
    for module in MODULES:
        shutil.copyfile(HERE/(module+".v"), d/(module+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    container(base, "cd /proof/first_save; sh join.sh "+" ".join(MODULES),
              "first_save/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-first-save/1", prior=prior,
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh", "first_save.py")},
                  assumptions=MODULES, coqchk=[*MODULES, "Capture"],
                  scope="Constructed 56-bit profile through parameter lookup request. Save conditional on translation")
    if replay:
        require(result == read(HERE/"first_save.json"), "changed first save proof")
    write(d/"first_save.json", result)
    print("Checked both save word paths to parameter lookup. Translation and boot remain open.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
