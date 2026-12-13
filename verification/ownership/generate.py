"""Observe Fenrir's actual ownership join and synthesize a Rocq candidate."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
from itertools import product

HERE = Path(__file__).resolve().parent
LIB = HERE.parent / "add-image/implicants"
sys.path.insert(0, str(LIB))
from circuits import synthesize, definitions

SOURCE = HERE.parents[1] / "backends/arm64/ownership.shen"
STATES = ("empty", "full", "either", "untracked")
BITS = list(product((False, True), repeat=2))


def observe():
    rows = list(product(STATES, repeat=2))
    query = "".join(f'(do (output "ROW {a} {b} ~A~%" (own.join-one {a} {b})) '
                    for a,b in rows) + "done" + ")" * len(rows)
    jit = Path(os.environ["SHEN_JIT"])
    run = subprocess.run([jit, "eval", "-l", SOURCE, "-e", query],
                         text=True, capture_output=True, check=True, timeout=30)
    lines = [s.split() for s in run.stdout.splitlines() if s.startswith("ROW ")]
    if [tuple(row[1:3]) for row in lines] != rows or any(len(row) != 4 for row in lines):
        raise ValueError("incomplete or reordered observations")
    table = {x: BITS[STATES.index(row[3])] for x,row in
             zip(product((0,1), repeat=4), lines, strict=True)}
    results = synthesize(4, 2, table)
    files = [SOURCE, jit, Path(__file__), *[LIB / name for name in
             ("discover.py", "circuits.py", "cubes.shen")]]
    report = dict(inputs={p.name: hashlib.sha256(p.read_bytes()).hexdigest() for p in files},
                  observations=lines, columns=results)
    return {"JoinBits.v": definitions(4, results),
            "observations.json": json.dumps(report, indent=2, sort_keys=True) + "\n"}


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--write"]):
        raise SystemExit("usage: generate.py [--write]")
    for name, data in observe().items():
        path = HERE / name
        if sys.argv[1:]:
            path.write_text(data)
        elif path.read_text() != data:
            raise SystemExit(f"changed evidence in {name}")
    print("16 ordered branch joins and both output covers checked")
