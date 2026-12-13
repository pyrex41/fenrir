"""Check false claims about the compiled checked-add reporter in Rocq."""
import argparse
from pathlib import Path
import re
import shutil

from native import HERE, read, require, sha, write
from toolchain import container

# Each variant leaves the proof script intact. A reject must point to the
# specified tactic in that proof and have the expected type error.
CASES = {
    "pointer": ("SailStore", "issue_from_spill", "= Image.message /\\", "= Image.message + 1 /\\",
                "exact Addr.", "while it is expected to have type"),
    "value": ("SailStore", "issue_from_spill", "register_lookup R0 (site_mark t)", "register_lookup R1 (site_mark t)",
              "exact Addr.", "while it is expected to have type"),
    "direction": ("SailIssue", "serve", "descriptor_ok MemOp_STORE d", "descriptor_ok MemOp_LOAD d",
                  "exact D|reflexivity", "while it is expected to have type"),
    "marker": ("SailThree", "reporter_requests", 'Ox"0000000000000001"', 'Ox"0000000000000002"',
               "exact One|", "while it is expected to have type"),
    "sample": ("SailProfile", "initial_sample", "InFlight core = true", "InFlight core = false",
               "vm_compute. reflexivity.", "Unable to unify"),
}


# Two mutations fail at the same tactic. Require the specific expected
# type so swapping those logs cannot satisfy either check.
EXPECTED = {
    "pointer": '"uint (register_lookup R0 (target rs)) = message + 1".',
    "value": '"uint (register_lookup R1 (target rs)) = message".',
    "direction": '"descriptor_ok MemOp_LOAD d".',
    "marker": '(HexString.Raw.to_N "0000000000000002" 0)".',
    "sample": '"false" with "true".',
}


def variant(tag):
    module, theorem, old, new, tactic, reason = CASES[tag]
    text = (HERE/(module+".v")).read_text()
    require(text.count(old) == 1, "ambiguous mutation "+tag)
    text = text.replace(old, new)
    proof = text.index("Proof.", text.index(" "+theorem+" "))
    pos = text.index(tactic, proof, text.index("Qed.", proof))
    return text, text.count("\n", 0, pos)+1, reason


def check_failure(d, tag):
    module, theorem, *_ = CASES[tag]
    path = d/tag/(module+".v")
    text, line, reason = variant(tag)
    require(path.read_text() == text, "different mutation "+tag)
    log = (path.parent/"failure.log").read_text()
    match = re.search(rf'File "\./{module}\.v", line (\d+), characters [0-9-]+:\nError:', log)
    require(match and int(match[1]) == line and reason in log[match.end():]
            and log.count("\nError:") == 1 and " ".join(log.split()).endswith(EXPECTED[tag]),
            "unexpected proof failure "+tag)
    return dict(proof=theorem, line=line, kind=reason, expected=EXPECTED[tag], input=sha(path))


def reject(base, source, d, tag):
    module = CASES[tag][0]
    case = d/tag
    case.mkdir()
    (case/(module+".v")).write_text(variant(tag)[0])
    for f in source.glob("*.vo"):
        if f.stem != module:
            shutil.copyfile(f, case/f.name)
    container(base, f"""
cd /proof/{d.name}/{tag}
if sh ../join.sh {module} >failure.log 2>&1; then
    echo "unexpected success for {tag}"
    exit 1
else
    test "$?" = 1
fi
""", f"{d.name}/{tag}/check.log", timeout=1200)
    return check_failure(d, tag)


def run(base, replay):
    source = base/"transfer_requests"
    priors = {}
    for stage in ("access", "transfer_requests"):
        receipt = base/stage/(stage+".json")
        require(read(receipt) == read(HERE/receipt.name), "wrong baseline "+stage)
        priors[stage] = sha(receipt)
        for name, digest in read(receipt)["files"].items():
            require(sha(HERE/(name+".v")) == sha(base/stage/(name+".v")) == digest,
                    "different baseline "+name)
    d = base/"request_controls"
    d.mkdir()
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    require(sha(d/"join.sh") == read(HERE/"transfer_requests.json")["tools"]["sail/join.sh"],
            "different Rocq script")
    result = dict(format="fenrir-request-controls/1", prior=priors,
                  tools={p:sha(HERE/p) for p in ("request_controls.py", "sail/join.sh")},
                  controls={tag:reject(base, source, d, tag) for tag in CASES})
    if replay:
        require(result == read(HERE/"request_controls.json"), "different request controls")
    write(d/"request_controls.json", result)
    print("Rocq rejected a shifted source pointer, wrong register, direction, marker and sampling default.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
