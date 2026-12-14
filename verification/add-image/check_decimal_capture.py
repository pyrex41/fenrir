"""Check a fresh driver packet and initial state against the decimal proof."""
import argparse
from pathlib import Path
import re
import shutil
import tempfile

from native import HERE, JIT, read, require, sha, write
from architecture import audit_ordered
from check_decimal import inputs
from driver_terms import datum
from live_capture import generate
from sail import AXIOMS
from toolchain import container

REPORTS = {"CaptureWire": [[]] * 5, "LivePacket": [[], []], "LiveInitial": [[]],
           "DecimalBootMove": [AXIOMS] * 3, "DecimalBootJoin": [[], AXIOMS],
           "DecimalFinite": [AXIOMS], "DecimalCaptured": [[], AXIOMS],
           "DecimalOperands": [[], []], "DecimalRuntimeFrame": [[], AXIOMS],
           "DecimalHeapReturn": [AXIOMS] * 4, "DecimalHeapStack": [[]],
           "DecimalHeapPairs": [[]] + [AXIOMS] * 4, "DecimalHeapTransfer": [AXIOMS],
           "DecimalHeapReload": [[]] + [["ClassicalDedekindReals.sig_forall_dec"]] * 2,
           "DecimalHeapBoundary": [[], AXIOMS],
           "DecimalLive": [AXIOMS], "DecimalFrameControls": [[], []]}


# Extracted from ShenOSKernel-43.7.tar.gz with the digest in driver.json.
KERNEL_FILES = {
    "sys.kl": "a7faffb59597f31eb9be7a0bd1c8003d79286878f7bf86f93c68d4db647dda24",
    "writer.kl": "f88e188b402e9073d001064cbbec87a4e61fb7324449bcc823691ab227b36b02",
    "core.kl": "f5795a451f457a0c71dbc37fad0306bada509c9c5fc0b7bf4120ed25367072fa"
}


def verify_kernel(root):
    for name, expected in KERNEL_FILES.items():
        require(sha(root / name) == expected, "changed driver kernel input " + name)


def render_initial(initial):
    return f"""Require Import Link.
Definition live_initial (a b:text) := {datum(initial)}.
Lemma live_initial_exact a b : live_initial a b = initial a b.
Proof. reflexivity. Qed.
Print Assumptions live_initial_exact.
"""


def replay_object(base, replay, name):
    obj = replay / (name + ".vo")
    for _ in range(16):
        if not obj.is_symlink():
            require(obj.is_file(), "missing object " + name)
            return obj
        target = obj.readlink()
        obj = base / target.relative_to("/proof") if target.is_absolute() else obj.parent / target
        require(obj.parent.resolve().is_relative_to(base), "unexpected import path")
    raise ValueError("cyclic replay import " + name)


def prepare(base, native, replay, compare):
    require(replay.parent == base and re.fullmatch(r"decimal_[a-zA-Z0-9_]+", replay.name),
            "expected a decimal replay directory under the proof root")
    sources = inputs(native)
    for name, text in sources.items():
        obj = replay_object(base, replay, name)
        require(obj.with_suffix(".v").read_text() == text, "stale " + name)
    require(sha(base / "pair/artifact") == sha(native / "artifact"), "different pair artifact")
    expected = read(HERE / "decimal.json")["jit"]
    actual = sha(JIT / "bin/shen-jit")
    require(actual == expected or compare, "JIT binary changed, use --compare-jit for data comparison only")
    folder = Path(tempfile.mkdtemp(prefix="decimal_capture_", dir=base))
    print(folder, flush=True)
    out = folder / "fresh"
    kernel = base / "driver_check/ShenOSKernel-43.7/klambda"
    verify_kernel(kernel)
    generate(base, out)
    verify_kernel(kernel)
    require(actual == sha(JIT / "bin/shen-jit"), "JIT changed during capture")
    initial = read(out / "initial.json")
    (out / "LiveInitial.v").write_text(render_initial(initial))
    for module in REPORTS:
        if module not in ("LivePacket", "LiveInitial"):
            name = module + ".v"
            shutil.copyfile(HERE / name, out / name)
    prefix, marker, _ = (HERE / "sail/join.sh").read_text().partition('for n in "$@"; do')
    require(marker, "unexpected checker template")
    # The replay directory can contain symlinks rooted at /proof in Docker.
    script = prefix + f"""
for file in /proof/{replay.name}/*.vo; do
    obj=${{file##*/}}
    test -f "${{obj%.vo}}.v" || ln -s "$file" .
done
for n in "$@"; do
    echo "$n"
    check coqc -q "$n.v" > "$n.audit"
done
check coqchk -silent """ + " ".join("-norec " + n for n in REPORTS) + "\n"
    (out / "check.sh").write_text(script)
    return out, actual, expected


def verify(base, native, replay, compare):
    out, actual, expected = prepare(base, native, replay, compare)
    container(base, f"cd /proof/{out.parent.name}/fresh; sh check.sh " + " ".join(REPORTS),
              out / "check.log", 3600)
    for name, blocks in REPORTS.items():
        audit_ordered(out / (name + ".audit"), blocks)
    files = ["initial.json", "installed.json", "store.fkl", "live.shen", "check.sh"]
    files += [m + suffix for m in REPORTS for suffix in (".v", ".audit", ".vo")]
    result = dict(format="fenrir-decimal-capture/1", jit=actual, expected_jit=expected,
                  binary_matches=actual == expected, kernel_files=KERNEL_FILES,
                  artifact=sha(native / "artifact"),
                  image=sha(native / "image"), driver=sha(HERE / "driver.json"),
                  inherited_proof=sha(replay_object(base, replay, "DecimalMatchedPaths")),
                  files={name: sha(out / name) for name in files},
                  scope="Incremental capture correspondence with retained imports")
    write(out / "evidence.json", result)
    print("Capture correspondence checked. JIT binary matches receipt =", actual == expected)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("base", type=Path)
    parser.add_argument("native", type=Path)
    parser.add_argument("replay", type=Path)
    parser.add_argument("--compare-jit", action="store_true",
                        help="allow a different executable for data comparison without qualifying its identity")
    args = parser.parse_args()
    verify(args.base.resolve(), args.native.resolve(), args.replay.resolve(), args.compare_jit)
