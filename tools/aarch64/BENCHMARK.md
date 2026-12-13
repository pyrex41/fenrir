# Checked native ARM64 baseline

On Linux ARM64 with Node 22 and GCC or Clang:

```sh
FENRIR_BENCH_HOST=physical node tools/aarch64/bench.mjs 1000000
```

Use `vm` for a VM smoke (including Linux containers hosted in a VM). The
classification is operator-supplied, not hardware attestation. Do not use
QEMU for this benchmark. `CC` can select a compiler.

Three kernels from the existing restricted call profile run as emitted
AArch64 bytes and as equivalent checked C compiled at `-O3`. Both run in
the same executable with the same input stream and return convention.
Before timing, both implementations must match the reference interpreter
on every timed input and additional boundary inputs. Both timed lanes
include the harness loop and an external function call; C may inline
internals or simplify checked operations when it can preserve results.
Process startup and the in-process warmup are outside the timer. The first
paired trial is discarded; the seven reported samples alternate lane order.

Raw times and identities are in `build/aarch64-bench/run-*/report.json`.
The ratio is Fenrir time divided by C time. This is a narrow baseline,
not a qualification, hardware proof, or performance measurement of the
Solo5 guest, allocator, handlers, channels, or service runtime.

## First VM smoke

Clean source `8678c3a`, Linux AArch64 in a VM, GCC 12.2.0, Node 22.23.5,
one million calls per trial. Each kernel passed 260 pre-timing probes.
These figures include harness overhead and are not publishable as a
physical-hardware baseline.

| Kernel | Fenrir ns/call | C ns/call | Fenrir/C |
| --- | ---: | ---: | ---: |
| Checked square plus one | 1.84 | 0.66 | 2.79× |
| Chain of checked first-order calls | 3.69 | 0.96 | 3.86× |
| Checked Collatz tail loop | 170.67 | 16.27 | 10.49× |

Geometric mean: **4.83×**. The C disassembly uses shifts rather than
`sdiv` for the Collatz kernel; the restricted call emitter in this benchmark uses its general
checked division sequence and stack-based operands. This suggests a first
optimization experiment: constant-divisor lowering with signed rounding and
trap preservation, measured separately from register allocation or tail-loop
lowering. The absolute sub-nanosecond C figure is amortized throughput, not
isolated call latency.

`div2.mjs` records the candidate rule for the literal divisor 2. Bias by
one only for negative inputs, then arithmetic-shift right: a negative odd
value rounds toward zero instead of toward minus infinity, and a negative
even value keeps its quotient. Adding the bias cannot overflow because
it is zero on nonnegative inputs and moves negative inputs toward zero.
The tests check boundary values, a fixed sample, and a negative control.
The existing compiler and its proof model are unchanged. Before enabling
this in the proved profile, model and check the encodings and prove this
rule preserves the result and trap observations.

## Connection to the standalone compiler

The benchmark uses [the restricted call compiler](call.mjs). The standalone
[RC emitter](../../backends/arm64/rc-emit.shen) already emits a sign bias
and shift for positive powers of two. The [scalar SMT experiment](../../verification/smt/README.md)
checks the emitted division-by-two sequence and requires a counterexample
after removing the rounding correction. The VM figures above belong to the
original call compiler. They do not measure this standalone optimization.
