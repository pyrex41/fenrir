"""Reconstruct the pinned Sail step_model and check the opening instruction fragments."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess

from native import HERE, read, require, sha, write
from sail import ARM, AXIOMS
from architecture import audit_ordered
from toolchain import container

ELFMAIN = "c7f67c4cdfe04b1da0f38ab000e89a4a47968fa0cff7bee7ad2aedba489161f8"
URL = f"https://raw.githubusercontent.com/rems-project/sail-arm/{ARM}/arm-v9.4-a/src/elfmain.sail"
MODULES = {
    "SailCycle": [[], [], AXIOMS, AXIOMS, AXIOMS],
    "SailGuarded": [AXIOMS, AXIOMS],
    "SailOpening": [AXIOMS] * 4,
    "SailFetch": [[], AXIOMS],
}


def extract(d, cache):
    src = d/"elfmain.sail"
    if cache:
        shutil.copyfile(cache/src.name, src)
    else:
        subprocess.run(["curl", "-fsSL", "--retry", "1", "--connect-timeout", "15",
                        "--max-time", "60", "--max-filesize", "65536", "-o", src, URL],
                       timeout=140, check=True)
    require(sha(src) == ELFMAIN, "changed Sail wrapper")
    lines = src.read_text().splitlines()
    start = "function step_model() = {"
    require(lines.count(start) == 1, "ambiguous step_model")
    first = lines.index(start)
    body = lines[first:lines.index("}", first)+1]
    require(all(re.fullmatch(r"[a-zA-Z0-9_ (){}=;-]+", line) for line in body),
            "unexpected wrapper syntax")
    literal = ";\n  ".join('"'+line+'"' for line in body)
    (d/"StepSource.v").write_text(
        "Require Import Coq.Strings.String Coq.Lists.List.\n"
        "Import ListNotations.\nOpen Scope string_scope.\n"
        "Definition driver_lines : list string := [\n  "+literal+"].\n")


def run(base, cache, replay):
    d = base/"sail"
    extract(d, cache)
    for name in MODULES:
        shutil.copyfile(HERE/(name+".v"), d/(name+".v"))
    shutil.copyfile(HERE/"sail/prove.sh", d/"prove.sh")
    app = read(base/"app/application.json")
    require(app == read(HERE/"application.json"), "different ELF proof")
    for name, digest in (("Packed.v", app["packed"]), ("Loaded.v", app["sources"]["Loaded.v"])):
        shutil.copyfile(base/"app"/name, d/name)
        require(sha(d/name) == digest, "different memory input "+name)
    names = ["Packed", "Loaded", "StepSource", *MODULES]
    container(base, "sh /proof/sail/prove.sh "+" ".join(names), "sail/cycle.log", timeout=5400)
    audit_ordered(d/"Loaded.audit", [[], [], []])
    for name, expected in MODULES.items():
        audit_ordered(d/(name+".audit"), expected)
    prior = read(d/"architecture.json")
    require(prior == read(HERE/"architecture.json"), "different architecture proof")
    for name, digest in prior["files"].items():
        require(sha(d/(name+".v")) == digest, "changed dependency "+name)
    receipt = dict(format="fenrir-arm-cycle/1", arm=ARM, wrapper=ELFMAIN,
                   architecture=sha(d/"architecture.json"), app=sha(base/"app/application.json"),
                   coqchk=names,
                   assumptions=MODULES, files={n:sha(d/(n+".v")) for n in names},
                   tools={n:sha(HERE/n) for n in ("cycle.py","sail/prove.sh")},
                   scope="step_model prefix, initial ELF reads, selected decode, execute and PC fragments")
    if replay:
        require(receipt == read(HERE/"cycle.json"), "different cycle result")
    write(d/"cycle.json", receipt)
    print("Checked the Sail driver prefix and selected instruction fragments")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--cache", type=Path)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.cache, args.replay)
