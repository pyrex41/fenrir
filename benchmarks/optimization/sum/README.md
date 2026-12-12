# Checked byte reduction experiment

The [installed Solo5 stream](../../../verification/extensions/kernels/README.md) missed its elapsed threshold. How much of the gap can a different lowering of [the byte loop](../../framed-log/processor.fen) address? This experiment is outside normal builds.

[Shen](propose.shen) matches a pure tuple recurrence by structure. The [independent selector](check.mjs) checks types, argument projections, variable identities, branch, recursive call, checked unit step, byte index, accumulator and site identities. It validates the entry loads and the exact sequence of allowed instructions. It inserts the prefix itself. Replay regenerates the original code from source to establish the trusted input. The ordinary emitter, representation, ABI, assembler and execution of these instructions remain assumptions.

The shortcut accepts a nonempty in-bounds range in a contiguous leaf. Under RC it also requires an immortal leaf, so returning directly cannot skip a required release. The original argument registers survive a rejected guard or arithmetic overflow. Running the original loop from its start preserves which source operation traps first. Each successful block adds at most 4,080. Unsigned bytes make every prefix sum nondecreasing. If the signed block addition succeeds then every intervening addition fits. The final partial block checks each byte separately. This is the reasoning behind the instruction check. A formal ARM64 refinement theorem remains open.

## Reproduce

Use the [kernel environment](../../../verification/extensions/kernels/README.md), the packaged locked JIT, Node 22 and a new output directory. Only fresh timing requires both native targets. The first command below recomputes both scorecards, regenerates ordinary code for both layouts and targets, checks the four retained decisions and recomputes all paired intervals.

```sh
set -e
d=$(nix build --no-link --print-out-paths .#fenrir)
"$d/bin/fenrir-toolchain" python3 verification/extensions/replay-benchmarks.py --sums
"$d/bin/fenrir-toolchain" node --test tests/optimization/sum.test.mjs
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/sum/run.py prepare build/sums
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/sum/run.py time build/sums
```

The [probe](probe.c) runs 1,757 calls per executable, including every subspan of 33 bytes with two starting sums, overflow on every nonempty subspan and six index controls. It compares values, trap classes and consistency and distinction of locations within each execution. All eight binaries passed, as did the real stream suites including 24 SPT cases per build. [Adversarial tests](../../../tests/optimization/sum.test.mjs) change the recurrence, entry convention, sites, guard, range, argument register and both overflow branches. Required selection fails. Checked mode records a visible fallback and retains every ordinary byte. Replay rejects substituted code.

## Results on 12 December 2026

[Build identities](../../../verification/extensions/sum/checks.json), [saved source artifacts and assembly](../../../verification/extensions/sum/bundles.tar.gz), [controls](../../../verification/extensions/sum/control.tap) and [samples](../../../verification/extensions/sum/times.json) are retained for `d6eb096`. Each ratio is the median selected / ordinary time across 24 alternating pairs after one warmup pair. Intervals resample pairs 10,000 times with seed 1147. Each run checks the exact output. The shared host's starting load average was 8.81. macOS includes process startup and pipes. Solo5 measures elapsed time inside each guest including block input and console output. Build times are individual observations including process startup.

| Target | Layout | Mixed ratio (95%) | Wide ratio (95%) | Propose / select ms |
|---|---|---:|---:|---:|
| macOS ARM64 | RC | 0.945 (0.869–1.002) | 1.084 (1.006–1.146) | 107 / 71 |
| macOS ARM64 | GC | 0.777 (0.748–0.798) | 1.061 (1.007–1.149) | 109 / 76 |
| Solo5 SPT | RC | 0.764 (0.731–0.786) | 0.201 (0.169–0.225) | 112 / 72 |
| Solo5 SPT | GC | 0.666 (0.650–0.681) | 0.139 (0.126–0.156) | 122 / 78 |

Both workloads use 1 MiB and 64 keys. Mixed has 131,072 eight-byte frames, each with only five payload bytes. It exercises the scalar tail. Wide has 256 frames of 4,096 bytes each and exercises the vector loop. Solo5 improved in all four comparisons. The Mac RC mixed interval includes parity and both Mac wide comparisons regressed. Keep the pass experimental. Measure Mac in-process cost separately before revisiting default selection. The two workloads and the separately built scorecard cannot be combined into a new release score.
