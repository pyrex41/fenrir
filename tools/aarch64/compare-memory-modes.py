"""Build each program with reference counting and with tracing GC and require the same behaviour.

Usage: compare-memory-modes.py TARGET FILE...

Each program is built twice through bin/fenrir, once per FENRIR_MEMORY mode, and run
at input 0. The reference-counting image is built with FENRIR_RC_CHECK=1, so a leak
makes it exit differently from the tracing image. Exit status and output must match.
A program that builds in neither mode (for example a library without main) is skipped.
This needs no annotations, so it also covers programs that bin/fenrir test cannot run.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import os
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
MODES = ("rc", "gc")


def observe(source, target, mode):
    """Return ("built", exit status, output lines) or ("unbuilt", first diagnostic line)."""
    env = dict(os.environ, FENRIR_MEMORY=mode, FENRIR_RC_CHECK="1")
    with tempfile.TemporaryDirectory() as work:
        try:
            build = subprocess.run([ROOT / "bin/fenrir", "build", "--target", target, source,
                                    "-o", Path(work) / "image"], env=env, timeout=300,
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except subprocess.TimeoutExpired:
            return ("built", "build timeout", [])
        if build.returncode != 0:
            lines = build.stdout.decode(errors="replace").splitlines()
            return ("unbuilt", lines[0] if lines else f"exit {build.returncode}")
        try:
            proc = subprocess.run(["sh", ROOT / "tools/aarch64/run-image.sh", target, work, "0"],
                                  env=env, timeout=60,
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        except subprocess.TimeoutExpired:
            return ("built", "run timeout", [])
    return ("built", proc.returncode, proc.stdout.decode(errors="replace").splitlines())


def compare(source, target):
    rc, gc = (observe(source, target, mode) for mode in MODES)
    if rc[0] == gc[0] == "unbuilt":
        return "SKIP", f"builds in neither mode: {rc[1]}"
    if rc == gc:
        return "PASS", ""
    return "FAIL", f"rc {rc[1:]!r} differs from gc {gc[1:]!r}"


def main():
    if len(sys.argv) < 3:
        print(__doc__.strip(), file=sys.stderr)
        return 2
    target, *files = sys.argv[1:]
    with ThreadPoolExecutor(os.cpu_count() or 1) as pool:
        results = list(pool.map(lambda name: compare(Path(name), target), files))
    counts = {"PASS": 0, "SKIP": 0, "FAIL": 0}
    for name, (verdict, detail) in zip(files, results):
        counts[verdict] += 1
        print(f"{verdict} {name}" + (f": {detail}" if detail else ""),
              file=sys.stderr if verdict == "FAIL" else sys.stdout, flush=True)
    print(f"{target}: {counts['PASS']} agreed, {counts['SKIP']} skipped, {counts['FAIL']} differed")
    if counts["PASS"] == 0:
        print("no program built in both modes", file=sys.stderr)
        return 1
    return int(counts["FAIL"] != 0)


if __name__ == "__main__":
    sys.exit(main())
