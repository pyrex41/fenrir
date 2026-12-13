"""Recompile false claims about the checked-add model and require exact countervalues."""
import argparse
from pathlib import Path
import re
import shutil

from native import HERE, read, require, sha, write
from toolchain import container

# Mutate a single equality in each existing proof. Check both operands
# of the type error to exclude unrelated failures on the same line.
CASES = {
    "raw_width": ("translation_setup", "SailWidth", "core_width",
                  "width core = 1.", "width core = 56.", 56, 1),
    "unmapped": ("word_memory", "SailMapControls", "missing_mapping",
                 "load 8 out (spill l) = 0", "load 8 out (spill l) = 1", 1, 0),
}


def variant(tag):
    _, module, proof, original, replacement, _, _ = CASES[tag]
    text = (HERE/(module+".v")).read_text()
    require(text.count(original) == 1, "ambiguous statement "+tag)
    text = text.replace(original, replacement)
    start = text.index("Proof.", text.index(" "+proof+" "))
    pos = text.index("reflexivity", start, text.index("Qed.", start))
    return text, text.count("\n", 0, pos)+1


def check_failure(d, tag):
    _, module, proof, _, _, claim, actual = CASES[tag]
    path = d/tag/(module+".v")
    text, line = variant(tag)
    require(path.read_text() == text, "different mutation "+tag)
    log = (path.parent/"failure.log").read_text()
    msg = f'Unable to unify "{claim}" with "{actual}".'
    context = r"\nIn environment\n(?:[^\n]+\n)+" if tag == "unmapped" else " "
    require(log.count("\nError:") == 1 and re.search(
        rf'File "\./{module}\.v", line {line}, characters [0-9-]+:\nError:{context}{re.escape(msg)}\s*\Z',
        log), "unexpected proof failure "+tag)
    return dict(input=sha(path), proof=proof, line=line, diagnostic=msg)


def run(base, replay):
    d = base/"word_controls"
    d.mkdir()
    shutil.copyfile(HERE/"sail/join.sh", d/"join.sh")
    prior = {}
    controls = {}
    for tag, (stage, module, *_) in CASES.items():
        source = base/stage
        receipt = source/(stage+".json")
        data = read(receipt)
        require(data == read(HERE/receipt.name), "different baseline "+stage)
        require(sha(d/"join.sh") == data["tools"]["sail/join.sh"], "different kernel command")
        prior[stage] = sha(receipt)
        for name, digest in data["files"].items():
            require(sha(HERE/(name+".v")) == sha(source/(name+".v")) == digest,
                    "different proof "+name)
        case = d/tag
        case.mkdir()
        (case/(module+".v")).write_text(variant(tag)[0])
        for f in source.glob("*.vo"):
            if f.stem != module:
                shutil.copyfile(f, case/f.name)
        container(base, f"""
cd /proof/word_controls/{tag}
if sh ../join.sh {module} >failure.log 2>&1; then
    echo "unexpected success for {tag}"
    exit 1
else
    test "$?" = 1
fi
""", f"word_controls/{tag}/check.log", timeout=1200)
        controls[tag] = check_failure(d, tag)
    result = dict(format="fenrir-word-controls/1", prior=prior,
                  tools={n:sha(HERE/n) for n in ("sail/join.sh", "word_controls.py")},
                  controls=controls)
    if replay:
        require(result == read(HERE/"word_controls.json"), "changed word controls")
    write(d/"word_controls.json", result)
    print("Rocq rejected the wrong raw width and a read that ignores the address mapping.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.replay)
