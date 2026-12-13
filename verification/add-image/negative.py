"""Check that three false refinements fail inside the intended Rocq proofs."""
import argparse
from pathlib import Path
import re
import shutil

from native import HERE, read, require, sha, write
from toolchain import container


# Each replacement changes a single statement or execution rule.
CHANGES = {
    "site_offset": ("SailReporter", "until_load", 'Ox"0000000000000058"', 'Ox"0000000000000060"'),
    "saved_link": ("SailSpill", "spill_layout", "report_load load_pair out p = (a,b)",
                   "report_load load_pair out p = (b,a)"),
    "return_pc": ("SailResume", "final_fragment", 'Ox"0000000000102B04"', 'Ox"0000000000102B08"'),
}


def prepare(d, source):
    d.mkdir()
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    for tag, (module, theorem, old, new) in CHANGES.items():
        case = d/tag
        case.mkdir()
        text = (HERE/(module+".v")).read_text()
        require(text.count(old) == 1, "ambiguous control "+tag)
        (case/(module+".v")).write_text(text.replace(old, new))
        for f in source.glob("*.vo"):
            if f.stem != module:
                shutil.copyfile(f, case/f.name)


def reject(base):
    for tag, (module, _, _, _) in CHANGES.items():
        container(base, f"""
cd /proof/negative/{tag}
if sh ../join.sh {module} >failure.log 2>&1; then
    echo "unexpected success for {tag}"
    exit 1
else
    test "$?" = 1
fi
""", "negative/"+tag+"/check.log", timeout=1200)


def check_failure(d, tag):
    module, theorem, _, _ = CHANGES[tag]
    source = d/tag/(module+".v")
    text = source.read_text()
    start = text.index("Proof.", text.index(" "+theorem+" "))
    end = text.index("Qed.", start)
    failure = (d/tag/"failure.log").read_text()
    pattern = rf'File "./{module}\.v", line (\d+), characters [0-9-]+:\nError:'
    match = re.search(pattern, failure)
    require(match is not None, "no proof error for "+tag)
    line = int(match[1])
    require(text.count("\n", 0, start) < line <= text.count("\n", 0, end)+1,
            "failure outside "+theorem)
    reason = "Found no subterm matching" if tag == "site_offset" else "Unable to unify"
    require(reason in failure[match.end():], "unexpected error for "+tag)
    return dict(proof=theorem, line=line, kind=reason, input=sha(source))


def run(base, replay):
    d = base/"negative"
    source = base/"reporter"
    receipt = source/"reporter.json"
    require(read(receipt) == read(HERE/"reporter.json"), "wrong reporter proof")
    for module, digest in read(receipt)["files"].items():
        require(sha(HERE/(module+".v")) == sha(source/(module+".v")) == digest,
                "different baseline "+module)
    prepare(d, source)
    reject(base)
    controls = {tag:check_failure(d, tag) for tag in CHANGES}
    result = dict(format="fenrir-call-controls/1", prior={"reporter":sha(receipt)},
                  tools={n:sha(HERE/n) for n in ("negative.py", "sail/join.sh")},
                  controls=controls)
    if replay:
        require(result == read(HERE/"negative.json"), "changed reporter controls")
    write(d/"negative.json", result)
    print("Rocq rejected the altered site offset, exchanged reloads and misplaced RET.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
