"""Regenerate the conditional proof and check diagnostics before Rocq replay."""
from copy import deepcopy
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import time

from derive import HERE, replay, require


def controls(tree):
    for path, value, reason in [
        ((2, 1, 3), "m", "stale input"),
        ((2, 1, 1), "other", "stale input"),
        ((2, 1, 2), "initial", "stale input"),
        ((1, 2, 3, 2, 0), "high", "wrong output"),
        ((2, 2, 3, 2, 0), "low", "wrong output"),
        ((1, 3, 5), "extra", "unrecognized premise"),
        ((3,), [], "run proof"),
    ]:
        bad = deepcopy(tree)
        node = bad
        for i in path[:-1]:
            node = node[i]
        node[path[-1]] = value
        try:
            replay(bad)
        except ValueError as e:
            require(str(e) == reason, "wrong rejection")
        else:
            raise ValueError(f"accepted mutation at {path}")


def check(trace):
    bare, diagnostic, conditional = trace
    proof = replay(conditional)
    controls(conditional)
    expected = deepcopy(conditional)
    for edge in expected[1:3]:
        edge[3][-1] = ["open", edge[1][2], edge[2][3][2], edge[2][2]]
    require(diagnostic == expected, "translation gaps")
    for edge in expected[1:3]:
        edge[3] = "unknown"
    require(bare == expected, "bare search status")
    oracle = (HERE / "SailGuardPair.v").read_text().split("Proof.")[1]
    require(proof.split("Proof.")[1] == oracle.replace("Theorem guard_pair", "Theorem derived_pair"),
            "changed conditional goal")
    return proof


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(jit, kernel, out):
    binary = jit / "bin/shen-jit"
    start = time.monotonic()
    result = subprocess.run([binary, "script", "derive.shen", jit / "lib", kernel / "lib"],
                            cwd=HERE, stdin=subprocess.DEVNULL, capture_output=True,
                            timeout=40, check=True, text=True)
    elapsed = time.monotonic() - start
    line, = [s[5:] for s in result.stdout.splitlines() if s.startswith("PAIR ")]
    trace = json.loads(line)
    proof = check(trace)
    require(trace == json.loads((HERE / "pair_trace.json").read_text()), "trace drift")
    out.mkdir(parents=True, exist_ok=True)
    target = out / "DerivedPair.v"
    target.write_text(proof)
    paths = [binary, kernel / "lib/thorn/THORN20.shen", target] + [
        HERE / name for name in ("derive.shen", "sequence.shen", "derive.py",
                                 "check_derivation.py", "pair_goal.v.in", "pair_trace.json")]
    print(json.dumps(dict(seconds=elapsed, sha256={p.name: digest(p) for p in paths},
                          status="generated", bare="UNKNOWN", controls=7,
                          open=[edge[3][-1] for edge in trace[1][1:3]]), indent=2))


if __name__ == "__main__":
    main(*(Path(arg).resolve() for arg in sys.argv[1:]))
