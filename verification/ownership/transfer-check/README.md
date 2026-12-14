# Two-location transfer checker replay

The ARM64 RC ownership checker interprets the same tracked stack slots as
[TransferPath.v](../TransferPath.v) on a bounded family of synthetic bodies.
Run from the repository root with the locked Shen/JIT 0.16 binary and Rocq
with Stdlib available. Set `ROCQ` if the executable is outside `PATH` and
`ROCQPATH` if Stdlib is installed separately.

```sh
SHEN_JIT=/path/to/shen-jit/bin/shen-jit python3 -B verification/ownership/transfer-check/replay.py
```

The replay runs `own.check-body` with its production instruction classifier,
worklist, and branch joins. It observes the two tracked slots at a common label
and records whether the checker reported a violation. For accepted bodies it
also observes the final slot pair at a `brk` marker. The marker limits the
comparison to transfer rules before function exit.

- The straight-line cases cover all four boolean occupancy pairs and every
  direction sequence of length zero through three.
- At a diamond, each arm either leaves the single value in place, transfers
  it once, or transfers it out and back. Both initial placements and every
  suffix of length zero through two are covered. The harness skips the
  two-empty-arm case already represented by the straight-line cases.
- Removing the clear between the load and store leaves both slots full. The
  live checker reports no violation for this body. The same equality used for
  the other observations fails in Rocq because the transfer model empties the
  source. This control also distinguishes an endpoint comparison from a test
  of admission alone.

[Model.v](Model.v) proves that the executable Rocq model agrees with the
existing path acceptance and endpoint relations for every direction list.
The runner generates an equality for each live observation, compiles the
model and equalities in a fresh directory, and rechecks the result with the
Rocq kernel. On Shen/JIT 0.16 and Rocq 9.1.1, all 172 observations checked
successfully, including 42 accepted bodies and 130 rejected bodies. Rocq
rejected the duplicated source observation.

The correspondence evidence covers the generated two-slot instruction bodies.
The path model and its theorems describe abstract locations. Correspondence
for emitted native functions, escaped locations, exit behavior, and heap
ownership remains open.
