"""Prove that the ARM64 code emitted for a Fenrir program agrees with its source semantics
for every I64 input, or print an input on which they differ.

Usage: equiv.py [--timeout SECONDS] [--solver z3|bitwuzla] [--assembly FILE] PROGRAM.fen

The source side evaluates the frontend's artifact by the Shen model's rules (source.py).
The machine side executes the emitted assembly instruction by instruction (arm64.py).
Both produce a set of paths; for every pair of paths that some input can take together,
the status, the returned value and the output events must be equal.

Exit status: 0 proved, 1 counterexample, 2 outside the checker's scope or inconclusive.
"""
import argparse
import json
import os
import subprocess
import sys
import tempfile

import z3

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arm64 import Executor, Program, Unsupported, bv   # noqa: E402
from source import Evaluator                           # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
TRAPS = {1: "Overflow", 2: "DivZero"}


class Inconclusive(Exception):
    pass


class Checker:
    """Satisfiability queries. Terms are always built with z3; `solver` picks who decides them."""

    def __init__(self, timeout, solver="z3"):
        if not 0.001 <= timeout <= 3600:
            raise Inconclusive("solver timeout must be between 0.001 and 3600 seconds")
        self.timeout = timeout
        self.backend = solver
        self.solver = z3.Solver()
        self.solver.set("timeout", int(timeout * 1000))
        self.queries = 0

    def check(self, constraints):
        """Return a model (a dict-like with eval) if the constraints are satisfiable, else None."""
        self.queries += 1
        self.solver.push()
        self.solver.add(*constraints)
        try:
            if self.backend == "bitwuzla":
                return self.check_bitwuzla()
            answer = self.solver.check()
            if answer == z3.unknown:
                raise Inconclusive(self.solver.reason_unknown())
            return self.solver.model() if answer == z3.sat else None
        finally:
            self.solver.pop()

    def check_bitwuzla(self):
        """Hand the query to Bitwuzla as SMT-LIB text; on sat, get the model values back from z3."""
        import bitwuzla
        with tempfile.NamedTemporaryFile("w", suffix=".smt2", delete=False) as handle:
            handle.write("(set-logic QF_BV)\n" + self.solver.to_smt2().replace("(check-sat)", ""))
            path = handle.name
        try:
            options = bitwuzla.Options()
            options.set(bitwuzla.Option.TIME_LIMIT_PER, int(self.timeout * 1000))
            manager = bitwuzla.TermManager()
            parser = bitwuzla.Parser(manager, options)
            parser.parse(path)
            answer = parser.bitwuzla().check_sat()
        finally:
            os.unlink(path)
        if answer == bitwuzla.Result.UNSAT:
            return None
        if answer != bitwuzla.Result.SAT:
            raise Inconclusive("bitwuzla time limit")
        if self.solver.check() != z3.sat:                 # a model is only needed for reporting
            raise Inconclusive("satisfiable, but z3 could not produce the model")
        return self.solver.model()

    def feasible(self, constraints):
        return self.check(constraints) is not None


def build(source, work):
    """Run the frontend and the backend; return (artifact, assembly text)."""
    env = dict(os.environ, FENRIR_NATIVE_BUILD="1", FENRIR_OWNERSHIP_CHECK="error")
    artifact = os.path.join(work, "artifact")
    assembly = os.path.join(work, "program.s")
    for command in (["sh", f"{ROOT}/frontend/fenrir.sh", "emit", source, artifact],
                    ["sh", f"{ROOT}/tools/aarch64/native-image.sh", "solo5-arm64-spt", artifact,
                     assembly, os.path.join(work, "profile.h")]):
        try:
            done = subprocess.run(command, env=env, capture_output=True, text=True, timeout=120)
        except subprocess.TimeoutExpired as exc:
            raise Inconclusive("compiler timeout") from exc
        if done.returncode != 0:
            raise Unsupported("build failed: " + (done.stderr or done.stdout).strip()[:300])
    return json.load(open(artifact)), open(assembly).read()


def describe(outcome, events, model):
    def number(term):
        value = model.eval(term, model_completion=True).as_long()
        return value - (1 << 64) if value >> 63 else value
    shown = "".join(e[1].decode() if e[0] == "text" else str(number(e[1])) for e in events)
    if outcome[0] == "trap":
        return shown + f"trap: {TRAPS.get(outcome[1], outcome[1])}"
    return shown + str(number(outcome[1]))


def require_coverage(checker, paths, side):
    """Reject empty or partial path sets before comparing their intersection."""
    guards = [z3.And(*conditions) for conditions in paths]
    if not guards or checker.feasible([z3.Not(z3.Or(*guards))]):
        raise Inconclusive(f"incomplete {side} paths")


def compare(artifact, assembly, timeout, solver="z3"):
    """Return (verdict, detail) where verdict is 'proved' or 'counterexample'."""
    checker = Checker(timeout, solver)
    n = z3.BitVec("input", 64)
    source_paths = Evaluator(artifact, checker.feasible).run(artifact["entry"], n)
    machine = Executor(Program(assembly), checker.feasible).run("fenrir_entry", {"x0": n})
    require_coverage(checker, (case[0] for case in source_paths), "source")
    require_coverage(checker, (state.conditions for state in machine), "machine")
    pairs = 0
    for state in machine:
        status = state.regs.get("x1")
        value = state.regs.get("x0")
        if status is None or value is None:
            raise Unsupported("a machine path returns without setting x0 and x1")
        for conditions, outcome, events in source_paths:
            together = state.conditions + conditions
            if not checker.feasible(together):
                continue
            pairs += 1
            expected = bv(0) if outcome[0] == "ok" else bv(outcome[1])
            differences = [status != expected]
            if outcome[0] == "ok":
                differences.append(value != outcome[1])
            if len(events) != len(state.events) or any(a[0] != b[0] for a, b in zip(events, state.events)):
                differences.append(z3.BoolVal(True))
            else:
                for a, b in zip(events, state.events):
                    differences.append(z3.BoolVal(a[1] != b[1]) if a[0] == "text" else a[1] != b[1])
            model = checker.check(together + [z3.Or(differences)])
            if model is not None:
                machine_outcome = ("ok", value) if model.eval(status, model_completion=True).as_long() == 0 \
                    else ("trap", model.eval(status, model_completion=True).as_long())
                given = model.eval(n, model_completion=True).as_long()
                given = given - (1 << 64) if given >> 63 else given
                return "counterexample", (f"input {given}\n  source:  {describe(outcome, events, model)}\n"
                                          f"  machine: {describe(machine_outcome, state.events, model)}")
    if not pairs:
        raise Inconclusive("no common path")
    return "proved", (f"{len(source_paths)} source paths, {len(machine)} machine paths, "
                      f"{pairs} joint cases, {checker.queries} solver queries")


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("program")
    parser.add_argument("--timeout", type=float, default=120.0, help="seconds per solver query")
    parser.add_argument("--solver", choices=["z3", "bitwuzla"], default="z3",
                        help="decision procedure for the bit-vector queries (bitwuzla is experimental)")
    parser.add_argument("--assembly", help="check this assembly file instead of the backend's output")
    options = parser.parse_args()
    try:
        with tempfile.TemporaryDirectory() as work:
            artifact, assembly = build(os.path.abspath(options.program), work)
        if options.assembly:
            assembly = open(options.assembly).read()
        verdict, detail = compare(artifact, assembly, options.timeout, options.solver)
    except Unsupported as reason:
        print(f"UNSUPPORTED {options.program}: {reason}")
        return 2
    except Inconclusive as reason:
        print(f"INCONCLUSIVE {options.program}: {reason}")
        return 2
    print(f"{'PROVED' if verdict == 'proved' else 'COUNTEREXAMPLE'} {options.program}: {detail}")
    return 0 if verdict == "proved" else 1


if __name__ == "__main__":
    sys.exit(main())
