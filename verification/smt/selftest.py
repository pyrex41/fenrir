"""Check that the equivalence checker proves the sample programs and catches seeded faults.

Usage: selftest.py [--timeout SECONDS]

Each sample under programs/ must be proved. Then the emitted assembly of selected samples is
altered in ways a compiler bug could produce, and each altered version must yield a
counterexample. Exit status 0 only if every expectation holds.
"""
import argparse
import glob
import os
import re
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import equiv  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))

# (program, description, pattern, replacement): the pattern must occur in the emitted assembly.
FAULTS = [
    ("add-const.fen", "wrong constant", r"adds x0, x0, #3\b", "adds x0, x0, #4"),
    ("add-const.fen", "overflow check removed", r"b\.vs LregionExit", "mov x9, x9"),
    ("div-variable.fen", "zero-divisor check removed", r"cbz x\d+, LregionExit", "mov x9, x9"),
    ("div-by-7.fen", "wrong divisor", r"mov x1, #7\b", "mov x1, #9"),
    ("div-shift-2.fen", "rounding toward zero removed", r"add (x\d+), (x\d+), x\d+, lsr #63", r"mov \1, \2"),
    ("div-shift-8.fen", "rounding toward zero removed", r"add (x\d+), (x\d+), x\d+, lsr #61", r"mov \1, \2"),
]


def coverage_controls():
    checker = equiv.Checker(5)
    guard = equiv.z3.Bool("coverage_guard")
    equiv.require_coverage(checker, [[guard], [equiv.z3.Not(guard)]], "complete")
    for paths in ([], [[guard]]):
        try:
            equiv.require_coverage(checker, paths, "test")
        except equiv.Inconclusive as error:
            if str(error) != "incomplete test paths":
                raise
        else:
            raise AssertionError("missing input coverage was accepted")
    print("ok   empty and partial path sets are inconclusive")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--timeout", type=float, default=300.0)
    options = parser.parse_args()
    coverage_controls()
    failed = 0
    built = {}
    for source in sorted(glob.glob(os.path.join(HERE, "programs", "*.fen"))):
        name = os.path.basename(source)
        with tempfile.TemporaryDirectory() as work:
            built[name] = equiv.build(source, work)
        verdict, detail = equiv.compare(*built[name], options.timeout)
        print(f"{'ok  ' if verdict == 'proved' else 'FAIL'} {name}: {verdict}")
        failed += verdict != "proved"
    for name, description, pattern, replacement in FAULTS:
        artifact, assembly = built[name]
        altered, count = re.subn(pattern, replacement, assembly, count=1)
        if count != 1:
            print(f"FAIL {name} with {description}: the emitted code no longer contains the seeded site")
            failed += 1
            continue
        verdict, detail = equiv.compare(artifact, altered, options.timeout)
        shown = detail.splitlines()[0] if verdict == "counterexample" else "not caught"
        print(f"{'ok  ' if verdict == 'counterexample' else 'FAIL'} {name} with {description}: {shown}")
        failed += verdict != "counterexample"
    print(f"{'all expectations held' if not failed else str(failed) + ' expectation(s) failed'}")
    return int(failed != 0)


if __name__ == "__main__":
    sys.exit(main())
