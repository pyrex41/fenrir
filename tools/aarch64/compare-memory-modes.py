"""Compare completed native executions under reference counting and tracing GC.

Usage: compare-memory-modes.py TARGET FILE...
       compare-memory-modes.py TARGET --suite

Every explicitly supplied file must build and run. The suite lists its two
library fixtures separately and checks its inventory against the checkout.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
MODES = ("rc", "gc")
LIBRARIES = {"tests/native/quota-children.fen", "tests/native/quota-handlers.fen"}


def suite(root):
    names = (root / "tests/native/memory-modes.txt").read_text().splitlines()
    actual = {p.relative_to(root).as_posix()
              for folder in ("tests/native", "examples") for p in (root / folder).glob("*.fen")}
    listed = set(names) | LIBRARIES
    if len(names) != len(set(names)) or set(names) & LIBRARIES or listed != actual:
        raise ValueError(f"check tests/native/memory-modes.txt for duplicates, libraries "
                         f"or inventory changes: {sorted(listed ^ actual)}")
    for name in LIBRARIES:
        if "(define main" in (root / name).read_text():
            raise ValueError(f"{name} now has an entry point, move it into the suite")
    return names


def observe(source, target, mode):
    env = dict(os.environ, FENRIR_MEMORY=mode, FENRIR_RC_CHECK="1")
    with tempfile.TemporaryDirectory() as work:
        stage = "build"
        try:
            build = subprocess.run([ROOT / "bin/fenrir", "build", "--target", target, source,
                                    "-o", Path(work) / "image"], env=env, timeout=300,
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if build.returncode:
                return "build failed", build.returncode, build.stdout[-1000:]
            stage = "run"
            proc = subprocess.run(["sh", ROOT / "tools/aarch64/run-image.sh", target, work, "0"],
                                  env=env, timeout=60, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except subprocess.TimeoutExpired:
            return f"{stage} timeout", None, b""
        except OSError as exc:
            return f"{stage} unavailable", None, str(exc).encode()
    # The native ABI uses exit 1 for a language trap or a deadlock. A crash,
    # leak report, missing tender or launcher error is never a language outcome.
    lines = proc.stdout.splitlines()
    if lines and (proc.returncode == 0 or
                  (proc.returncode == 1 and
                   (lines[-1].startswith(b"deadlock: task ") or
                    (len(lines) >= 2 and lines[-2].startswith(b"trap: ") and
                     lines[-1].startswith(b"trap at: "))))):
        return "completed", proc.returncode, proc.stdout
    return "run failed", proc.returncode, proc.stdout[-1000:]


def compare(source, target):
    rc, gc = (observe(source, target, mode) for mode in MODES)
    if rc[0] == "completed" and rc == gc:
        return "PASS", ""
    return "FAIL", f"rc {rc!r}, gc {gc!r}"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=["macos-arm64", "solo5-arm64-spt"])
    parser.add_argument("files", nargs="*")
    parser.add_argument("--suite", action="store_true")
    args = parser.parse_args()
    if args.suite == bool(args.files):
        parser.error("supply files or --suite")
    if args.suite:
        try:
            files = suite(ROOT)
        except (OSError, ValueError) as exc:
            parser.error(str(exc))
        for name in sorted(LIBRARIES):
            print(f"SKIP {name}: library exercised by check-task-limits.py")
    else:
        files = args.files
    if not files:
        parser.error("no required programs")
    failed = 0
    with ThreadPoolExecutor(min(4, os.cpu_count() or 1)) as pool:
        results = pool.map(lambda name: compare(Path(name), args.target), files)
        for name, (verdict, detail) in zip(files, results):
            failed += verdict == "FAIL"
            print(f"{verdict} {name}" + (f": {detail}" if detail else ""),
                  file=sys.stderr if verdict == "FAIL" else sys.stdout, flush=True)
    print(f"{args.target}: {len(files) - failed}/{len(files)} agreed, {failed} failed")
    return int(failed != 0)


if __name__ == "__main__":
    sys.exit(main())
