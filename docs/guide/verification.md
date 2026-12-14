# What has been proved?

**The first end-to-end theorem is open as of 14 December 2026.** We are
following [one three-line program](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/pair.fen) from
Fenrir source to a linked Solo5 ARM64 image. It adds two signed 64-bit
integers. The target covers all 2¹²⁸ input pairs. Each pair must admit a
launch, and every permitted execution must terminate with the exact output
and exit status, without unexpected writes, effects or faults.

## What happens when the program runs?

| Inputs | Expected output | Exit status |
| --- | --- | --- |
| `-7` and `2` | `-5` | 0 |
| `-1` and `1` | `0` | 0 |
| `9223372036854775807` and `1` | Overflow diagnostic pointing to `pair.fen:3:10` | 1 |

The proof starts at the call to a small piece of code that reads the
arguments and invokes addition. We call it the **wrapper**. Imagine
pausing there with the arguments in memory and the registers already
set up. What could happen next?

[The wrapper model](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/DecimalExecution.v)
follows both numbers from memory through the parser and arithmetic.
On success it follows the loop that prints the digits. On overflow it
tracks the saved registers, the location of the failing expression and
both diagnostic writes. The model chooses a branch by following the
instructions. The proof checks the output bytes, return value and exit
observation for every completed run in this model.

## Why is the full proof still open?

We have to show how the real guest reaches that starting state. We also
need to show that the model covers every permitted execution, including
the possibility of a fault or a program that never returns. The current
proof assumes successful memory operations and complete console writes.

The console assumption matters. Maude found a case where the console
accepts zero bytes and the program still exits successfully.
[A Rocq proof](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/DecimalShort.v) generalizes that
example to short replies in the model.

The [proof dashboard](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/GRADUATION.md) tracks the
remaining work. We still need to connect executable Shen semantics and the
compiler to this image, justify the memory and host assumptions, and check
that every permitted run terminates without unintended effects. The latest
fragments passed incremental checks using existing dependencies. Fresh
independent replay and review of the complete theorem are pending.

## What Shen can check

| Question | Try it | What the result covers |
|---|---|---|
| Can both raccoons eat? | [`synthesize`](https://github.com/pyrex41/fenrir/blob/master/examples/synthesis/README.md) | A smallest solution within the supplied grammar and bounds, with cheaper candidates accounted for. |
| Why would the second send block? | [`protocol`](https://github.com/pyrex41/fenrir/blob/master/examples/protocols/README.md) | A library's rules for a private channel, checked against primitive transitions and source locations. |
| Can I change the queue without changing either client? | [`elaborate`](https://github.com/pyrex41/fenrir/blob/master/examples/modules/README.md) | Two opaque representations, the same prover and dispatcher, and the effects of each traversal. |
| Did this rewrite preserve the required checks? | [`verify-scan` and `verify-reuse`](https://github.com/pyrex41/fenrir/blob/master/examples/optimization/README.md) | Independent reconstruction of restricted byte scans and RC constructor reuse. |
| Can pairing two Solo5 loads change the result? | [Shen sequents, THORN and Rocq](https://github.com/pyrex41/fenrir/blob/master/verification/theorems/README.md) | Ten linked search and checker rewrites preserve the modeled register result or fault. Safety requires two readable cells. |
| Does signed addition terminate and trap exactly on overflow? | [`prove-add`](https://github.com/pyrex41/fenrir/blob/master/verification/decimal/README.md) and [`prove-sides`](https://github.com/pyrex41/fenrir/blob/master/verification/preservation/README.md) | A theorem about the captured KLambda program in Búri and local results on carry lowering, branch counts, storage and register arithmetic. |
| What if Waffles brings one doughnut too many? | [Checked addition on Solo5](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/README.md) and [the plan](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/PLAN.md) | Rocq checks the captured program and selected Arm instruction fragments for every signed pair. The overflow proof checks mapped stack bytes and the source pointer. It caught a one-bit address width in the constructed call. Successful translation and full guest execution remain open. |

[Replay the evidence](https://github.com/pyrex41/fenrir/blob/master/verification/extensions/README.md#combined-replay) from the checkout. The [cancellation campaign](https://github.com/pyrex41/fenrir/blob/master/verification/extensions/README.md#durable-cancellation) also checks what happens when a caller stops waiting after a durable commit. It leaves the accepted job intact.

## Other development checks

- [Frame ownership](https://github.com/pyrex41/fenrir/blob/master/backends/arm64/ownership.shen) checks reference-counted
  register and frame slots during emission. The check covers location use
  and cleanup on normal exits. Heap aliasing and unwind cleanup still need
  separate evidence.
- [Scalar equivalence](https://github.com/pyrex41/fenrir/blob/master/verification/smt/README.md) compares emitted ARM64
  assembly with a Python interpretation of the artifact using Z3. The
  [Linux ARM64 benchmark](https://github.com/pyrex41/fenrir/blob/master/tools/aarch64/BENCHMARK.md) exercises the
  restricted call compiler.
- [Remote effects](https://github.com/pyrex41/fenrir/blob/master/verification/tc1/README.md) covers same-key replay
  and signature mismatch refusal. Losing the entire supervisor VM can
  make a committed request appear undelivered. A peer can also change
  behavior without changing its signature. Both cases have reproducible
  counterexamples.
