# Experimental scalar return regions

This is an isolated compiler experiment. The installed compiler never loads this script. Use it only for measurements. Translation validation covers the proposed fragment. Ordinary lowering, the runtime, assembler and linker remain trusted.

For an effect-free fragment with I64 entry and result, lower the original validated expression tree directly in Shen. Nothing allocated by a call returning a scalar can escape through that scalar. Pass fields in registers, preserve the live caller values around non-tail calls and rewind the bump pointer on a scalar return. A tail transfer first resolves parallel copies, including cycles. A constructor holds the runtime's tag, pointer mask and size class. No mutable values, escaped closures, effectful calls or external arguments are supported.

The entry saves the original input and registers. A checked arithmetic trap, a failed index, a full arena or an internal depth guard abandons the whole computation and transfers to ordinary lowering with its original input. This requires purity of every reachable operation. No result pointer crosses the boundary. The scratch area uses 3,840 bytes, plus 96 bytes of saved registers, below the 4,080-byte managed frame limit. Nested internal calls also use stack for live registers. The guard on those calls is separate from the managed frame limit. A full proof of stack and heap sufficiency is open.

[The verifier](check.mjs) checks the artifact with the independent frontend validator, rederives types and live values, simulates argument transfers, consumes every instruction and reconstructs the exact insertion into the ordinary image. It checks all immutable and allocated object layouts. Equality is restricted to byte strings and flat data with scalar or byte fields. Concatenation is restricted to at most 32 bytes in the fast path. Static sources have 56 initialized bytes and dynamic sources have at least 32, so two fixed copies fit an 80-byte allocation even at the maximum offset. Guards on inlined test and insert operations require a separate [bitset check](../../tools/aarch64/check-bitset.mjs). Unrecognized instructions or rules fail required mode. Optional refusal returns the entire ordinary image unchanged.

Run with the [attribution setup](../../verification/solo5-speed/README.md) and a fresh destination. The measurements require the same source tree, toolchain and container as the attribution run.

```sh
set -e
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-region.py
"$d/bin/fenrir-toolchain" python3 benchmarks/region/measure.py prepare build/prover-profile build/regions
"$d/bin/fenrir-toolchain" python3 benchmarks/region/measure.py time build/prover-profile build/regions
```

The timing driver links the checked variant, a control that traps if the guard fires and a control with no scratch space. The latter two run only in preflight. Replay checks the retained assembly against the timed build hashes and recomputes paired statistics. It does not reassemble or execute guest binaries.
