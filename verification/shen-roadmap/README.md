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

At the same P0 revision, `sh tools/aarch64/check-memory-modes.sh macos-arm64` passed the 75 annotated expectations in each mode and all 84 required comparisons. This includes InvalidDuration and Overflow for the clock regressions.

**P0 extended suite on Solo5.** At the pinned P0 revision both annotated passes completed with 75/75. The host ran out of space during the comparison, which correctly exited nonzero. After recovery the standalone retry `python3 tools/aarch64/compare-memory-modes.py solo5-arm64-spt --suite` completed with 84/84 agreements using the same Docker image. This is evidence from separate runs.

## P1 typing

The [development matrix](p1-matrix.json) was recorded on 11 December 2026 at `d8776b7`, before enabling dual validation by default. All nine roadmap programs and two generated prover entry points passed with identical bytes. The native profile selects the structural limit for this test. There is no native code generation, target admission, execution or memory mode in these measurements. A typed D1 probe and the P1 no-input marker are recorded in full.

Each row includes one fresh process per emit mode, in alternating order, a separate JavaScript validation process, and a separate Shen pass timed inside the process. The phase measurements in milliseconds exclude process startup for Shen. They include the JIT work incurred at first use. Loading the checker and search took 203–269 ms, structure 2–18 ms, search 24–175 ms and fixed checking 10–15 ms. These are diagnostics on a shared machine, insufficient for a speed claim.

```sh
node tests/typing/matrix.mjs > build/typing-matrix.json
node --test tests/typing/typing.test.mjs
```

All ten test groups passed with no skips. They include 3,600 C1 grammar programs, 18 C1 hand cases, 106 historical boundary probes, malformed transport, proof attacks and one-inference UNKNOWN controls. The large balanced expression first exhausted Shen's variable table at 1,999 nodes. A bounded workspace increase now passes the 1,999 and 2,000 cases and keeps 2,001 at LIMIT. The portable tests keep the boundary at 200. The generator and mutation machinery at `a924c5c` used earlier D1 input selection and schema coverage. The new runner uses current typed probes, the complete C1 enumerator, and the old boundary probes with the H1 field rule from TYPING §4. It makes no claim about the old campaign counts or a general soundness proof.

**P1 frontend rerun.** The isolated checkout at `9508654` passed `sh frontend/test.sh` after space recovered. It reported 24 accepted, 137 rejected, 46 round trips, 3 schedules, 20 stable artifacts, 6 remote, 17 include and 8 durable cases. That script skipped the separate local Solo5 guest suite because the tender was available only inside Docker.

## P2 explanation

The [cancellation bundle](cancellation.json) at `950635b` binds the native profile, artifact, checker, rules and input zero. On Darwin ARM64 under the local JIT identified in the P1 matrix, a fresh fixed checker accepted the tree without loading search. FIFO terminated at step 61 (zero-based), within 1,000 steps. The model observed removal of the waiting receiver at step 29, child termination at 36, abandoned scope exit at 37, the only emission `after` at 55 and result 42. This is a model run. It has no native memory mode.

```sh
bin/fenrir explain --replay verification/shen-roadmap/cancellation.json
node --test tests/typing/explain.test.mjs
```

The three groups passed after a disk-full interruption. They reject changes to the claim, proof and recorded execution, verify a source diagnostic without creating a proof, and replay typed D1 and P1 artifacts without an invented execution. See [the walkthrough](../../docs/WALKTHROUGH.md#inspect-a-checked-derivation) to regenerate. P3 compares native observations against production histories and records the two kinds of schedules separately.

## P3 discovery and replay

At `6dc6ff3` [macOS ARM64](p3-macos-arm64/report.json) and [Solo5 SPT](p3-solo5-arm64-spt/report.json) each ran 31 RC trials with input zero. The 16 channel combinations and two blocked cases matched the model. Both controls reproduced on both targets. Each red and repaired run was replayed against its own executable. The report directories retain the source, trace witnesses, proof, image digest and receipt for each reduced case. Regenerate executables from the checkout with the original runtime revision available in Git.

```sh
python3 tests/native/discover.py macos-arm64 build/identify-mac --family
python3 tests/native/discover.py solo5-arm64-spt build/identify-spt --family
```

- With the C runtime from `656c5c6` the first observation was 11 instead of 22. Reduction from 31 to 20 nodes preserved this difference. A smaller capacity changed the failure to deadlock and was rejected.
- Removing cancellation from scope abort produced deadlock before the first expected emission. The 23-node seed shrank to 17 nodes with a witnessed blocked receive removed on abandonment. Repaired runs emitted `after` and returned 42.
- The inverse rules construct a pending receiver from a waiter-removal obligation. Under a 64-proposal, 40-node, two-second generation cap, 47 of 64 earlier forward programs fit the size bound. Those programs are H2 and cannot exercise C1. The inverse search produced two candidates at depth five. This demonstrates new coverage against that generator only. Timing below one millisecond rounds to zero. No speed advantage over a task-aware generator is established.

`bin/fenrir explore` uses the Shen model to branch at production scheduling points and blocked or terminated tasks. Default limits are 1,000 steps per path, 128 paths and 20,000 transitions. Set `--fuel`, `--paths` or `--budget` to change them. A counterexample needs a completed search. A match needs a witnessed execution. An unmatched incomplete search returns UNKNOWN (exit 4). The comparator checks ordered visible emissions, language trap codes, results, deadlock graphs and exit status. It preserves source locations in native receipts. An optional `--schedule` is a list of native dispatches. It selects the candidate execution while the model still explores all production choices. A supplied `--image` selects an external implementation. The comparison alone does not attest its source.

See [the raccoons](../../examples/raccoons/README.md) for a two-ending replay. [P4](../extensions/README.md#durable-cancellation) extends this work to cancellable host waits and durable acceptance. [P5](../extensions/README.md#module-campaign) checks the prover and dispatcher over two opaque queues. Both research tracks, final-tree refresh and release qualification remain open.
