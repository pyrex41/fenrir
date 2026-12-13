# Equivalence of emitted ARM64 with the source, by SMT

This development experiment compares two symbolic interpreters on a
loop-free scalar program. The result covers return status, value on success
and ordered output events for every signed I64 input in these models.
It omits trap locations, the loaded image and host effects. The
[Shen, Búri and Rocq milestone](../add-image/README.md) remains separate.

Use the locked Shen/JIT, Node 22 and a Python environment with Z3.
The build requires frame ownership checks in rejecting mode.

```sh
export FENRIR_SHEN_JIT="$(nix build --no-link --print-out-paths .#shen-jit)"
pip install z3-solver
python3 verification/smt/equiv.py verification/smt/programs/checked-ops.fen
python3 verification/smt/selftest.py
```

## How it works

- [`source.py`](source.py) evaluates the frontend's artifact symbolically by the rules of
  `models/tc0/i64.shen` and `models/tc1/handler-machine.shen`: exact integer results,
  `Overflow` when a result does not fit I64, `DivZero` before any overflow check,
  operands left to right.
- [`arm64.py`](arm64.py) executes the emitted assembly instruction by instruction over
  64-bit bit-vectors, forking at conditional branches. Calls return through x30, so the
  scalar fast path's non-local exit to the ordinary function is followed as written.
  Registers the code never set, and registers a runtime call may clobber, are unknowns.
- [`equiv.py`](equiv.py) compares every pair of source and machine paths that one input
  can take together.

## What the self-test shows

The self-test checks twelve programs and requires counterexamples for
six changes to emitted assembly. The division-by-two case links the
[signed rounding experiment](../../tools/aarch64/BENCHMARK.md) to the
current RC emitter. Removing the sign correction changes negative odd
quotients. Empty and partial path sets must be inconclusive.

`PROVED` means Z3 excluded mismatching shared paths after checking that
both models cover the entire input domain. The checker exits 1 for a
counterexample and 2 for unsupported or inconclusive cases. A timeout
leaves the claim open.

## Limits

- **Scope.** Loop-free scalar code only: `int bool var let if tuple project`, direct
  calls, `emit` of an I64, and `add sub mul div neg eq lt le gt ge not`. Recursion,
  the heap, handlers, tasks and Bytes are reported as unsupported.
- **Open cases.** [`open/`](open) holds two programs whose division by a constant uses
  the reference-counting emitter's multiply-high sequence. z3 does not decide them
  within 300 seconds, so that sequence is **not** proved here.
- **Second definition of the semantics.** `source.py` restates the Shen model's rules in
  Python. Nothing checks that restatement against the model except agreement on these
  programs.
- **Trusted parts.** The instruction meanings in `arm64.py`, the assembler, and z3.
- **Bitwuzla.** `--solver bitwuzla` is unfinished: it has not been made to work on the
  open cases and is not exercised by the self-test.
- **Not Rosette.** The same structure (two interpreters over symbolic values) ports to
  Rosette directly; this was written against z3 because Racket's package host was not
  reachable where it was developed.
