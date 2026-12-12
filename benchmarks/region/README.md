# Experimental scalar return regions

This is an opt-in compiler experiment. The default pipeline remains unchanged. Translation validation covers the proposed fragment. Ordinary lowering, the runtime, assembler and linker remain trusted.

For an effect-free fragment with I64 entry and result, lower the original validated expression tree directly in Shen. Nothing allocated by a call returning a scalar can escape through that scalar. Pass fields in registers, preserve the live caller values around non-tail calls and rewind the bump pointer on a scalar return. A tail transfer first resolves parallel copies, including cycles. A constructor holds the runtime's tag, pointer mask and size class. No mutable values, escaped closures, effectful calls or external arguments are supported.

The entry saves the original input and registers. A checked arithmetic trap, a failed index, a full arena or an internal depth guard abandons the whole computation and transfers to ordinary lowering with its original input. This requires purity of every reachable operation. No result pointer crosses the boundary. The scratch area uses 3,840 bytes, plus 96 bytes of saved registers, below the 4,080-byte managed frame limit. Nested internal calls also use stack for live registers. The guard on those calls is separate from the managed frame limit. A full proof of stack and heap sufficiency is open.

[The verifier](../../tools/aarch64/check-region.mjs) checks the artifact with the independent frontend validator, rederives types and live values, simulates argument transfers, consumes every instruction and reconstructs the exact insertion into the ordinary image. It checks all immutable and allocated object layouts. Equality is restricted to byte strings and flat data with scalar or byte fields. Concatenation is restricted to at most 32 bytes in the fast path. Static sources have 56 initialized bytes and dynamic sources have at least 32, so two fixed copies fit an 80-byte allocation even at the maximum offset. Guards on inlined test and insert operations require a separate [bitset check](../../tools/aarch64/check-bitset.mjs). Unrecognized instructions or rules fail required mode. Optional refusal returns the entire ordinary image unchanged.

Run with the [attribution setup](../../verification/solo5-speed/README.md) and a fresh destination. The measurements require the same source tree, toolchain and container as the attribution run.

```sh
set -e
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-region.py
"$d/bin/fenrir-toolchain" python3 benchmarks/region/measure.py prepare build/prover-profile build/regions
"$d/bin/fenrir-toolchain" python3 benchmarks/region/measure.py time build/prover-profile build/regions
```

The timing driver links the checked variant, a control that traps if the guard fires and a control with no scratch space. The latter two run only in preflight. Replay checks the retained assembly against the timed build hashes and recomputes paired statistics. It does not reassemble or execute guest binaries.

## Compiler controls

The standalone CLI accepts `FENRIR_REGION=ordinary|checked|required`. Omit the setting to run the established driver. With `checked`, unsupported source or rejected proposals retain the original assembly. With `required`, refusal fails the build. Runtime guards always keep the ordinary path available. The optional evidence directory must be new. Replay consumes the saved inputs and compares the reconstructed output and decision hashes. It trusts the supplied ordinary assembly. To check provenance, regenerate it with the pinned compiler or compare against an independently retained ordinary build.

```sh
set -e
printf '(define main {I64 --> I64} number -> (+ number 7))\n' >small.fen
FENRIR_REGION=required FENRIR_REGION_EVIDENCE="$PWD/region" \
    fenrir run --target macos-arm64 small.fen 35
fenrir verify-region region
```

Required mode refuses other backends, GC, RC debug checking, proof profiles and explicit scan or reuse controls. Application exports stay on the original path. The compiler wrapper runs ordinary lowering first on a private copy of the artifact. It verifies the full proposed fragment before publishing assembly. The verifier also bounds fragment length so every short bit-test branch reaches its bailout label. The [shell controls](../../tests/optimization/region-image.sh) exercise positive selection, unsupported literals, required refusal, optional fallback and ordinary identity.
