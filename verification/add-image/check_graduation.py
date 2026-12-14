"""Incremental check only. The retained dependency objects are trusted here."""
from pathlib import Path
import shutil
import sys
import tempfile

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "contracts"))
from toolchain import container, sha

MODULES = ("DecimalDigits", "ParserBridge", "StoreBridge", "DispatchBridge", "Graduation")


def check(root):
    base = root / "compare_option_replay"
    prefix, marker, _ = (base / "join.sh").read_text().partition('for n in "$@"; do')
    if not marker or not (base / "WrapperPair.vo").is_file():
        raise ValueError("expected retained compare_option_replay build")
    work = Path(tempfile.mkdtemp(prefix="graduation_", dir=root))
    print(work, flush=True)
    for mod in MODULES:
        shutil.copyfile(HERE / (mod + ".v"), work / (mod + ".v"))
    script = prefix + """
for f in /proof/compare_option_replay/*.vo; do ln -s "$f" .; done
for n in "$@"; do
    echo "$n"
    check coqc -q "$n.v" > "$n.audit"
    test -s "$n.audit"
done
check coqchk -silent "$@"
"""
    (work / "check.sh").write_text(script)
    container(root, f"cd /proof/{work.name}; sh check.sh " + " ".join(MODULES),
              work / "check.log", timeout=3600)
    for mod in MODULES:
        src = mod + ".v"
        if sha(work / src) != sha(HERE / src):
            raise ValueError(f"{src} changed during check")
        print(mod, sha(work / src), sha(work / (mod + ".audit")))


if __name__ == "__main__":
    check(Path(sys.argv[1]).resolve())
