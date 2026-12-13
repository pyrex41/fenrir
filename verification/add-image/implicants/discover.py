"""Finite Boolean premise synthesis. Only ground bits cross the JIT boundary."""
from itertools import product
import os
from pathlib import Path
import re
import subprocess

SOURCE = Path(__file__).with_name("cubes.shen")


def discover(n, predicate):
    if not 1 <= n <= 6:
        raise ValueError("UNKNOWN outside the 1..6 input budget")
    table = {row: predicate(*row) for row in product((0, 1), repeat=n)}
    if any(type(y) is not bool for y in table.values()):
        raise ValueError("Boolean predicate required")
    if not any(table.values()):
        raise ValueError("UNKNOWN no positive rows")

    def rows(target):
        return "[" + " ".join("[" + " ".join(map(str, row)) + "]"
                              for row, y in table.items() if y == target) + "]"

    query = f"(do (cube.search {rows(True)} {rows(False)}) done)"
    result = subprocess.run([os.environ["SHEN_JIT"], "eval", "-l", SOURCE, "-e", query],
                            capture_output=True, text=True, timeout=30, check=True)
    counts = re.findall(r"^COUNT (\d+)$", result.stdout, re.M)
    if counts != [str(3**n)]:
        raise ValueError("UNKNOWN incomplete enumeration")
    cubes = [tuple(line[6:-1].split()) for line in result.stdout.splitlines()
             if line.startswith("CUBE [") and line.endswith("]")]
    return verify(table, cubes)


def verify(table, cubes):
    n = len(next(iter(table)))
    if set(table) != set(product((0, 1), repeat=n)):
        raise ValueError("incomplete domain")
    witnesses = []
    covered = set()
    for p in cubes:
        if len(p) != n or set(p) - {"0", "1", "any"}:
            raise ValueError("invalid pattern")
        fixed = {i: int(x) for i, x in enumerate(p) if x != "any"}
        failures = {}
        for row, ok in table.items():
            mismatches = [i for i, bit in fixed.items() if row[i] != bit]
            if not mismatches:
                if not ok:
                    raise ValueError(f"counterexample {row}")
                covered.add(row)
            elif not ok and len(mismatches) == 1:
                failures[mismatches[0]] = row
        if set(fixed) != set(failures):
            raise ValueError("redundant literal")
        witnesses.append(failures)
    if len(set(cubes)) != len(cubes) or covered != {r for r in table if table[r]}:
        raise ValueError("duplicate or incomplete cover")
    return dict(patterns=cubes, counterexamples=witnesses, candidates=3**n)


def proposition(patterns):
    def clause(p):
        atoms = [f"x{i} = {('false', 'true')[int(x)]}"
                 for i, x in enumerate(p) if x != "any"]
        return "(" + " /\\ ".join(atoms or ["True"]) + ")"
    return " \\/ ".join(map(clause, patterns))
