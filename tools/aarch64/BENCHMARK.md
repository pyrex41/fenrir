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
