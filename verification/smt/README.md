# Equivalence of emitted ARM64 with the source, by SMT

A development spike. For one program it either proves that the emitted ARM64 code
returns the same status, value and output events as the source semantics for every
I64 input, or prints an input on which they differ.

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

`selftest.py` proves the eleven programs under [`programs/`](programs) and then alters
their emitted assembly in five ways a compiler bug could (wrong constant, removed
overflow check, removed zero-divisor check, wrong divisor, removed rounding). Each
altered version must produce a counterexample.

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
