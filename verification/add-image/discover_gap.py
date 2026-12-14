"""Replay the bounded conjecture search, independently of the retained Rocq proof."""
import importlib.util
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
root = Path(sys.argv[1]) if len(sys.argv) > 1 else here.parents[2] / "meta-spec"
spec = importlib.util.spec_from_file_location("affine", root / "prooflab/affine/discover.py")
affine = importlib.util.module_from_spec(spec)
spec.loader.exec_module(affine)


def observation(p, d):
    return (2**len(p) - int("0"+p, 2), int(d), 2**(len(p)+1) - int(p+d, 2))


rows = [observation(p, d) for p in ("", "0", "1") for d in "01"]
baseline = affine.discover(rows)
rule, cuts = affine.learn(rows)
if rule is None or baseline is None:
    raise SystemExit("UNKNOWN")
if rule != baseline:
    raise SystemExit("refinement disagrees with exhaustive search")
print(f"Shen selected {len(cuts)} counterexamples: {cuts}")
if affine.discover(cuts) != rule:
    raise SystemExit("UNKNOWN")
a, b, c = rule
held = 0
for length in range(2, 9):
    for value in range(2**length):
        for digit in "01":
            x, y, z = observation(format(value, f"0{length}b"), digit)
            if a*x + b*y + c != z:
                raise SystemExit(f"counterexample {x}, {y}, {z}")
            held += 1
expected = f"Definition next_gap (gap digit:Z) := ({a})*gap + ({b})*digit + ({c})."
lines = (here / "ParserGap.v").read_text().splitlines()
if [s for s in lines if s.startswith("Definition next_gap ")] != [expected]:
    raise SystemExit("retained conjecture differs")
print(f"{expected}\n{len(rows)} training rows, {held} held-out rows. Kernel replay separate.")
