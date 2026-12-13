"""Check translation setup and physical address width at the first reporter save."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from sail import AXIOMS
from architecture import REAL_CHOICE, audit_ordered
from toolchain import container

MODULES = {
    "SailRegime": [REAL_CHOICE, [], REAL_CHOICE, REAL_CHOICE, REAL_CHOICE, [], REAL_CHOICE],
    "SailContext": [[], REAL_CHOICE, REAL_CHOICE, REAL_CHOICE],
    "SailBeginTranslation": [REAL_CHOICE],
    "SailWidth": [[]] * 3,
    "SailInitWidth": [[]] * 2,
    "SailEntryWidth": [AXIOMS, REAL_CHOICE, AXIOMS],
    "SailWidthCase": [[], [], AXIOMS, AXIOMS],
}


def run(base, replay):
    previous = base/"transfer_requests"
    prior = previous/"transfer_requests.json"
    require(read(prior) == read(HERE/prior.name), "different transfer proof")
    for module, digest in read(prior)["files"].items():
        require(sha(previous/(module+".v")) == sha(HERE/(module+".v")) == digest,
                "different input "+module)
    d = base/"translation_setup"
    d.mkdir()
    for f in previous.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for module in MODULES:
        shutil.copyfile(HERE/(module+".v"), d/(module+".v"))
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    require(sha(d/"join.sh") == read(prior)["tools"]["sail/join.sh"], "changed kernel command")
    container(base, "cd /proof/translation_setup; sh join.sh "+" ".join(MODULES),
              "translation_setup/proof.log", timeout=7200)
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    result = dict(format="fenrir-translation-setup/1", prior={"transfer_requests":sha(prior)},
                  files={n:sha(d/(n+".v")) for n in MODULES},
                  tools={n:sha(HERE/n) for n in ("sail/join.sh","translation_setup.py")},
                  assumptions=MODULES, coqchk=[*MODULES,"Capture"],
                  scope="Translation prefix and address size checks at first save. Full translation and boot open")
    if replay:
        require(result == read(HERE/"translation_setup.json"), "changed translation setup")
    write(d/"translation_setup.json", result)
    print("Checked translation setup and both width cases. Full translation remains open.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
