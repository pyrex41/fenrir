# Fenrir execution evidence

Development checks for [the execution goal](../../GOAL.md). Results apply to each listed revision and input. They do not establish package installation, registered qualification or a release verdict.

## P0 native channels

On 11 December 2026 the clean source revision `d7b6b6c` passed 12 executions each on [macOS ARM64](p0-mac.json) and [Solo5 ARM64 SPT](p0-solo.json). Each file records build inputs, executable identities and observations. Both used Node 22.23.3 and the same local Shen/JIT 0.16 build from locked source `c25f594` with kernel 43.7. This was a local build outside the Nix derivation. The Solo5 SPT run used the ARM64 Docker image named by its digest in the report. Both reports followed an interrupted run when the host ran out of space.

| Input case | Expected and observed in RC and GC on both targets |
| --- | --- |
| Distinct queues, receive B | 22 |
| Preserve a queued managed value across 160 discarded channels | `keep!` |
| Cancel a receiver on A while B contains 73 | 73 |
| Close full channel with sender blocked | 7 |
| Hold 64 live channels | 64 |
| Request one more slot | HeapExhausted at the channel allocation on line 5 |

Run from a checkout with `FENRIR_SHEN_JIT` pointing to the locked install. The script bounds builds at 240 seconds and executions at 60 seconds. RC leak checks are enabled. The default entry input is zero, except the second capacity run uses one. The scheduler runs FIFO with virtual time.

```sh
mkdir -p build
python3 tests/native/check-channels.py build/channels-mac.json --target macos-arm64
python3 tests/native/check-channels.py build/channels-solo.json --target solo5-arm64-spt
python3 tests/native/test-memory-modes.py
node --test tests/aarch64/profile.test.mjs
```

**Negative controls.** The unmodified runtime at `656c5c6` returned 11 in RC and 22 in GC with exit 0 on each target. The Shen model took 46 steps and returned 22 on [the original witness](../../docs/design/two-channels.fen). To replay the comparison, create a detached checkout at that revision and copy only `tests/native/channel-isolation.fen` and `tools/aarch64/compare-memory-modes.py` from `d7b6b6c` over it. For each target the following command must exit 1 and report two completed executions with those different outputs.

```sh
python3 tools/aarch64/compare-memory-modes.py "$target" tests/native/channel-isolation.fen
```

The original comparator classified equal build timeouts and equal execution timeouts as PASS. The new negative controls require both to fail and exercise failed builds, missing tools, crashes and mismatched observations. Only the two quota libraries are excluded from the explicit suite. The annotated expectations run separately.

The receiver regression also exposed an ARM64 code generation defect. The RC branch intended to skip a failed-result constructor landed on the allocator's local label. The same ambiguity existed on the closed receive path. With only the frame address correction both targets still exited 139. With unique labels both returned 73.
