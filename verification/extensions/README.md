# Shen extensions implementation and evidence

Baseline on 11 December 2026 is `3b9501e`. Keep the [direction amendment](../../docs/design/04_DIRECTION_AMENDMENT.md), [roadmap](../../docs/design/SHEN_ROADMAP.md), [five experiments](../../docs/design/SHEN_EXTENSIONS.md), [execution gates](../../GOAL.md) and [scorecard](../../docs/WORK_FILE.md#4-performance-gates-and-measurement) in force. [P0–P3](../shen-roadmap/README.md) have historical development evidence only. The baseline working tree was clean on Darwin arm64. Local Shen/JIT 0.16 from the locked source has executable SHA-256 `b3ba966c117636709fe5ed96a8f20cb8db3fa700f80264c803387969e149d96b`. The local Solo5 SPT arm64 image has ID `sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409`.

## Plan and gates

Each row stays open until its exit tests have recorded evidence. A search engine may propose a program, derivation or optimization. A fixed judge must reconstruct its obligations. Preserve failing cases and explicit limits.

| Work | Next implementation and required controls | Status |
|---|---|---|
| Synthesis | Start with typed finite grammar holes, inverse constraints, cost order, learned failing inputs and schedules. Audit the four fixed-order breakfast cases and discover a one-slot concurrent solution. Check each cheaper candidate. Replay without synthesis search. | Bounded cases below |
| Wider synthesis | Generalize to cancellation with a real removed waiter, compare against task-aware generation under equal budgets, solve another application, then search retry histories. | Bounded cancellation, temperature, retry and C1 comparison below. Forward search UNKNOWN |
| Library rules | Check private builder operations against fixed primitive transitions. Use sequents for library constraints, affine use, fresh identities and source spans. Reject blanket rules, missing premises, lying wrappers, capture and stale evidence. | Private channel protocol, scoped natural witnesses and alternatives. General control flow open |
| Durable cancellation P4 | [Versioned wait contract](../../spec/service/CANCELLATION.md) written. Compare Shen and Maude histories. Inject death, loss, retries, cancellation, digest and tenant changes in OTP and SQLite with both native workers. Inspect restart state and kill three mutants. | Bounded model and host campaign below |
| Libraries P5 | Qualify names, check interfaces, seal private representations and instantiate reachable generics under profile budgets. Swap two persistent FIFOs beneath unchanged prover and dispatcher clients. Infer traversal effects and test handlers, escape and purity failures. | Bounded results below |
| Checked optimization | Independently validate scanner control flow, byte actions and layouts. Corrupt the table, range and guard. Check reuse ledgers including aliases and trap exits. Observe fallback separately. Pair ordinary and specialized runs on both targets. | Scanner and restricted RC reconstruction below |
| Formal reasoning | Capture actual KLambda under the pin. Replay Búri's map example, prove measured decimal carry and then signed parsing, subtraction, normalization and checked addition including termination. Check changed terms, threshold and decrease. Track every semantic obligation separately from certificate acceptance. Then extend toward one-shot, ownership and compiler preservation. | Checked addition on captured KLambda below. Expansion, native preservation and broader theorems open |
| Integration | Exercise CLI and examples across macOS ARM64 and Solo5 SPT, RC and GC where applicable. Refresh affected P0–P5 checks, replay installed proofs and score the kernels. | Local rehearsal passed. [Both installed kernel scorecards passed at `369c9f7`](../solo5-speed/README.md#installed-scorecard-at-369c9f7). Independent installation, service capacity and tail latency remain open. |

## Evidence matrix

Record source and tool identities, bounds, exact command, expected and observed results, negative controls and replay instructions for each new entry. An interrupted run or exhausted bound cannot discharge a gate. Keep implementation history separate from theorem status.

| Revision | Check | Scope | Evidence |
|---|---|---|---|
| Through `3b9501e` | Original milestones | Historical P0–P3 only | [Report](../shen-roadmap/README.md) |
| `bbe7001` | [Breakfast](synthesis/breakfast/synthesis.json) | Cost (1 slot, 2 sends, 44 nodes), spawn before filling. Both eat in 110/110 completed paths. | [Program](synthesis/breakfast/solution.fen) |
| `bbe7001` | [Cancellation](synthesis/cancel/synthesis.json) | Minimum 22 nodes. No explicit yield. Waiter removal in 5/15 paths, only after then 42 in 15/15. | [Program](synthesis/cancel/solution.fen) |
| `bbe7001` | [Temperature](synthesis/temperature/synthesis.json) | Minimum 7 nodes. 0, 100, −40, 20 map to 32, 212, −40, 68. Two failed candidates constrain five further rejections. | [Program](synthesis/temperature/solution.fen) |
| `bb74648` | [C1 search comparison](synthesis/tasks/report.json) | Eight proposals per lane, 80 nodes, 300 seconds. Inverse finds two deadlocks in the mutant. Forward completes 2,048 paths and exhausts the path limit on all eight programs. | [22-node case](synthesis/tasks/inverse-5.json) and [24-node case](synthesis/tasks/inverse-7.json) |
| `1194015` | [Synthesis controls](../../tests/synthesis/synthesis.test.mjs) | 6/6 groups passed on the serial rerun. The initial attempt timed out in two groups. | [TAP](synthesis/tests.tap) |
| `f3e547f` | [Private builder](../../examples/protocols/README.md) | Four transitions, occupancy 0 → 1 → 2, then publish. Model input 0 returned two doughnuts in 112 transitions. All six protocol groups passed. | [Certificate](protocol/bakery.json) and [TAP](protocol/tests.tap) |
| `f3e547f` | Private builder native runs | macOS and Solo5, RC and GC. All four images returned two doughnuts. | [Receipts](protocol) |
| `c05794a` | [Wait contract](../../spec/service/CANCELLATION.md) | 500 states across three graphs, 1,497 labeled transitions. Three mutants detected. | [Replay and witnesses](wait.json) |
| `e51488e` | [Durable cancellation](../../host/service/README.md#cancelling-a-wait) | Both targets and layouts. Ten normal cases, three faulty variants and an abrupt restart per configuration. | [Report](cancellation.json) |
| `16a2cd6` | [Generic modules](../../examples/modules/README.md) | Two libraries, unchanged prover, dispatcher and FIFO laws. 104 native observations and replays. | [Modules](modules) and [controls](modules/tests.tap) |
| `d19f5d3` and `d4b9b2d` | [Byte scans](../../examples/optimization/README.md) | Four control groups, eight checked builds, 144 native boundary observations, 12 timed pairs per configuration | [Reports](scans) |
| `aab0177`, `7bf9f34`, `20146f0` | [RC reuse](../../examples/optimization/README.md#checked-constructor-reuse) | Four ownership control groups, 36 native observations and replays, 12 timed pairs per target. | [Decisions and receipts](reuse) |
| `19955b6` and `9e784bf` | [Installed carry](../contracts/README.md) | Búri Total application contract and executable run theorem, 59 upstream assumption checks, independent kernel recheck, four negative controls. Signed addition needs the second stage. | [Proof inputs and verdicts](carry/report.json) |
| `b423f06` through `19a90f8` | [Checked I64 addition](../decimal/README.md) | Sixteen closed assumption audits and independent kernel check of `CheckedAdd`. Captured entry point, linked store, no stack bound. | [Theorem report](checked-add/checked-add.json) |
| `b423f06` | [P0–P4 refresh](refresh/README.md) | Both targets passed 75 annotated cases per layout, 84 RC/GC comparisons and 31 discovery trials. All four durable cancellation configurations passed. | [Reports](refresh) |
| `ef4e276` | [Library witnesses](../../examples/protocols/slack.json) | Shen chose 1 and 0 remaining slots and the second publication alternative. All seven protocol groups passed. | [Checked proof](protocol/slack.json) and [controls](refresh/guard.tap) |
| `fa550e6` through `399a0ad` | [Local proofs](../preservation/README.md) | Total derivation and raw carry agreement, static branch counts, storage capacity and register-add paths. Eight closed assumption checks and independent kernel recheck. | [Report](preservation/sides.json) |
| `fa550e6`, `399a0ad` | [P5 and installed apps](refresh/README.md#installed-cli-and-applications) | Repeated 104 P5 native receipts. Four apps ran on both targets without JS emitters. Both 18-event histories matched. | [Applications](refresh/installed/summary.json) |
| `399a0ad` with `4877228` | [Installed proof replay](refresh/README.md#installed-proof-replay) | Development checks, rebuilt signed and local results, independent object checks and matching reports. | [Verdicts](refresh/installed/proof-replay.log) |
| `399a0ad` | [Kernel rebaseline](kernels/README.md) | macOS 1.136× elapsed, Solo5 4.032×. Reference identities and completed work matched. | [Mac](kernels/macos-arm64/score.json) and [SPT](kernels/solo5-arm64-spt/score.json) |
| `d6eb096` | [Experimental byte sum](../../benchmarks/optimization/sum/README.md) | 1,757 boundary calls per build, four configurations, two workloads, 24 measured pairs each. Kept out of default builds after Mac wide regressions. | [Controls](sum/control.tap) and [times](sum/times.json) |

## Combined replay

From the repository root, provide the locked JIT and Maude 3.5.1. This checks the cancellation explanation, three synthesis records and their finite minimality arguments, both protocol proofs, six module combinations, all eight scanner proposals, four reuse ledgers and the three bounded wait graphs. It does not start native guests, run the performance campaigns or recheck formal theorems.

```sh
export FENRIR_SHEN_JIT="$(nix build --no-link --print-out-paths .#shen-jit)"
python3 verification/extensions/replay.py --checks-only
```

Use the [carry prerequisites](../contracts/README.md#replay) to obtain the kernel and Búri sources. The following command runs the same checks, verifies retained digests, rebuilds the arithmetic and local proofs and independently checks the objects. Replace `--fetch` with `--debs CACHE` for a local package cache. The proof directory must be new. Exact replay requires matching JIT and tool identities, including the executable digest. For another build, generate a fresh report with [prove-add](../decimal/README.md) followed by [prove-sides](../preservation/README.md) and compare its identities explicitly.

```sh
python3 verification/extensions/replay.py --proofs build/extension-proofs \
  --kernel "$kernel" --buri ../buri --fetch
```

The [replay driver](replay.py) can exercise an installed CLI via `--fenrir /absolute/path/to/fenrir`. The scanner regeneration and Maude driver use the checkout. A nonzero exit stops the run. The [local integrity controls](../../tests/evidence/test_extension_reports.py) reject stale captures and mismatched report chains. Only the proof commands build and kernel-check derivations.

To recompute both performance verdicts, regenerate ordinary stream lowering, check the experimental byte sums and test evidence integrity, use the locked JIT and Node 22. These commands do not collect fresh timings.

```sh
python3 verification/extensions/replay-benchmarks.py --sums
python3 -m unittest discover -s tests/evidence
node --test tests/optimization/sum.test.mjs
```

## Recheck the development cases

From the root, with the local toolchain above and Node 22.23.3, run the commands below. Search records include every assignment, the exact domain order, checked pruning premises, model bounds and witnesses. Limits are per candidate and input, with at most 64 validations. All recorded cases used the native standalone profile, up to 256 paths, 1,000 steps per path and 50,000 model transitions. Replay runs core typing again and skips the synthesis or protocol proof generator. An exhausted solver is UNKNOWN. The command requires the matching sketch or library, source and checker.

```sh
for q in breakfast cancel temperature; do
  bin/fenrir synthesize examples/synthesis/$q.json --replay verification/extensions/synthesis/$q || exit
done
bin/fenrir protocol examples/protocols/fill.json examples/protocols/bakery.fen --replay verification/extensions/protocol/bakery.json
node --test tests/synthesis/synthesis.test.mjs
node --test tests/typing/protocol.test.mjs
```

The [synthesis tests](../../tests/synthesis/synthesis.test.mjs) audit every closed-bag substitution. Without the ordering inequality the model rejects a second private send by deadlock. With a path bound of 15 a two-slot program works, but the one-slot candidate is unresolved, so the result is UNKNOWN. A different input sketch, false inequality or omitted cheaper assignment fails replay. [Protocol tests](../../tests/typing/protocol.test.mjs) cover a second state machine, two private buffers, an attempted blanket rule, malformed and missing proofs, double send, stale binder, escape, failed free-slot check and a one-inference cutoff. These are development runs with the locked local binary. No general type-soundness or termination theorem follows.

## Native synthesis checks

On 11 December 2026 all 24 observed runs matched the model and replayed on the same images. Each generated source was rechecked against its original sketch before building. The native build had to report the same canonical artifact hash as the winning row. Each receipt was checked for image hash, target, input, exit code and exact output. The tested compiler and model files are those of `bbe7001`. The command dispatcher also acquired the separate protocol subcommand during the campaign. The macOS run and the final Solo5 run completed separately. Earlier attempts hit host and Docker timeouts and one Solo5 run had a missing image. The runner now requires a nonempty image immediately after build. No result from an interrupted attempt counts toward the 24.

| Source | macOS ARM64 | Solo5 ARM64 SPT | Inputs per memory mode |
|---|---|---|---|
| Breakfast | [RC and GC](synthesis/breakfast/macos-arm64) | [RC and GC](synthesis/breakfast/solo5-arm64-spt) | 0 |
| Cancellation | [RC and GC](synthesis/cancel/macos-arm64) | [RC and GC](synthesis/cancel/solo5-arm64-spt) | 0 |
| Temperature | [RC and GC](synthesis/temperature/macos-arm64) | [RC and GC](synthesis/temperature/solo5-arm64-spt) | 0, 100, −40, 20 |

The [runner](../../tests/synthesis/native.py) selects the Shen backend with RC leak checks or GC. It saves images and receipts to a fresh directory. The repository retains receipts only. A rebuild can produce a different image identity. Replay of a retained native receipt requires its exact image and environment. Use fresh outputs for new builds.

```sh
python3 tests/synthesis/native.py macos-arm64 verification/extensions/synthesis build/check-mac
python3 tests/synthesis/native.py solo5-arm64-spt verification/extensions/synthesis build/check-spt
```

## Native protocol example

Each native run at input zero matched the sole complete model observation `(tuple Doughnut Doughnut)` and replayed. The checked artifact hash in each comparison matched the private protocol certificate. Only the certificate and four native receipts are retained. The measurements show ordinary native behavior on this example. The separate protocol check remains opt-in.

```sh
mkdir -p build
for target in macos-arm64 solo5-arm64-spt; do
  for mode in rc gc; do
    out=build/bakery-$target-$mode
    export FENRIR_MEMORY=$mode FENRIR_NATIVE_BACKEND=shen
    if [ "$mode" = rc ]; then export FENRIR_RC_CHECK=1; else export FENRIR_RC_CHECK=0; fi
    bin/fenrir compare --target "$target" examples/protocols/bakery.fen -o "$out" || exit
    bin/fenrir compare --replay "$out" --image "$out/image" || exit
  done
done
```

## Wait graph and retry search

The [Shen model](../../models/service/wait.shen) calls the A1 submit operation. The [independent Maude module](../maude/wait.maude) records each tenant's one-key store as empty or containing a particular digest. In the Shen projection a nonempty slot requires the exact corresponding report, pending job, key, digest, receipt and next counter. Each graph permits two attempts, one per fresh owner, a single dispatch, at most one commit and one duplicate delivery per attempt. There is no job completion. Repeated host restarts without state change are omitted. Lost and closed attempts have no waiter. Restart can interrupt both attempts. The graph omits a separate authorization step and assumes validated inputs. It does not model actual SQLite busy and port behavior, wall time, delivery of external work, or unbounded retries.

| Tenant and digest on attempt 1 relative to attempt 0 | States | Edges | Result of retry after post-commit restart |
|---|---:|---:|---|
| Same | 141 | 448 | Original receipt |
| Same tenant, changed digest | 190 | 565 | Conflict |
| Other tenant | 169 | 484 | Independent receipt |

On 11 December 2026 the full labeled graphs agreed. The checks retain histories for cancellation on either side of commit, pre-dispatch cancellation, a late result during a new wait, response winning, duplicates, worker loss, and restart. A second graph search in Shen looks for a lost reply with a committed record before retry, followed by two jobs for that tenant. The correct-model query remains UNKNOWN. With retry deduplication removed it finds a seven-step schedule. A separate breadth-first distance check verifies minimal length through the required intermediate state. The same schedule in Maude ends with one record. Missing cleanup differs after two steps and an early reply after three. The [report](wait.json) contains the schedules, observations, source identities and canonical graph digests. No runtime or service correspondence is claimed.

```sh
mkdir -p build
# MAUDE may be an absolute executable path. This run used Maude 3.5.1.
python3 verification/maude/check-wait.py > build/wait.json && cmp verification/extensions/wait.json build/wait.json
```

## Durable cancellation

On 11 December 2026 the [campaign](../../host/service/check-cancellation.py) checked the graphs above, regenerated the accepted-job artifact and compared the bytes to the committed handler. It ran that handler via the native port under the supervised OTP service. Each of macOS ARM64 with OTP 29 and Solo5 SPT ARM64 under Linux with OTP 28 ran in RC and GC. The [report](cancellation.json) includes worker, adapter, source, image and tool identities. The macOS port also checked 338 transaction outcomes and 13 protocol refusals per layout. The separate OTP 28 host suite passed 145 tests during development.

Replay from the repository root using the [host prerequisites](../../host/service/README.md#cancelling-a-wait) and a fresh output path.

```sh
python3 host/service/check-cancellation.py build/cancellation
```

Each run uses two tenants, one key, digests 0 and 1, one worker and a fresh database per case. The [driver](../../host/service/test/cancellation.escript) orders events at SQLite barriers. It checks authorization of the waiting owner, refusal of duplicate dispatch, timeout, mailbox and route cleanup. Cancelling before dispatch left all three record counts at zero. Cancelling or losing the owner before commit left zero visible rows at the barrier and one set after release. Cancellation after commit, an overlapping retry, delivery winning, worker death and waiting server death all converged to the original receipt. A stale notification could not complete a fresh attempt. Retry with a changed digest conflicted. The other tenant committed its own job. Restart checks compare snapshots, exact retry responses and read-only SQLite rows against the corresponding model observations.

In a separate run per configuration the BEAM halted with exit 86 at the post-commit fault point. An independent reader inspected the abandoned database. A fresh BEAM reopened it and retried. Reports, pending jobs, keys, receipts and counters stayed identical. Removing deduplication created two jobs, early response exposed a receipt without records, and an isolated build omitting route removal failed the leak assertion.

These are selected orderings under [fenrir-wait/1](../../spec/service/CANCELLATION.md). They assume an eventually scheduled retry, a working worker and available storage. They do not cover power loss, arbitrary scheduler interleavings, network delivery or external job side effects. The service exposes local waiting around a durable request. The frontend still refuses mixed task and transaction bodies.

## Module campaign

On 12 December 2026 a fresh detached checkout of `16a2cd6` ran both representations through the standalone profile under the locked local JIT. Each of the 26 model cases had a fuel bound of 100,000 steps. Both targets ran the same case in RC with leak checking and in GC. The runner matched exit status, event order and values against the model, required a source position for traps, checked image and artifact identities and replayed all 104 receipts. The earlier interrupted Solo5 campaign is excluded.

| Client | Single list | Front and reversed rear | Observations for each representation |
|---|---|---|---|
| [Prover](../../examples/modules/prover.fen) | [837 nodes](modules/list-prover/model.json) | [864 nodes](modules/banked-prover/model.json) | All 10 original corpus results matched the independent verifier. Six proof tapes passed and all six extended tapes failed. Two countermodels and two exhausted budgets agreed. |
| [Dispatcher](../../examples/modules/dispatcher.fen) | [144 nodes](modules/list-dispatcher/model.json) | [171 nodes](modules/banked-dispatcher/model.json) | Input 0 dispatched three pending jobs in FIFO order. Input 9223372036854775807 trapped on the first increment after emitting that dispatch. |
| [Snapshot and order](../../examples/modules/laws.fen) | [122 nodes](modules/list-laws/model.json) | [149 nodes](modules/banked-laws/model.json) | Traversal emitted 22 then 33. The result was (11, 11, 22, 33, −1). |

The [controls](../../tests/modules/modules.test.mjs) passed all nine groups after correcting the classification of an unknown private name as a budget cutoff. Cases include a stack implementation, forged substitution, duplicate representations with different nominal identities, private observation, hidden effects, unsupported instantiation, escaping resumption, logging in a pure transaction callback and a 17th traversal. The purity check uses a function accepting a pure thunk. These tests do not establish arbitrary implementation equivalence, parametricity or a universal FIFO law.

```sh
node --test tests/modules/modules.test.mjs
bin/fenrir elaborate examples/modules/queue.fni examples/modules/banked.fnm examples/modules/prover.fen --replay verification/extensions/modules/banked-prover
python3 tests/modules/native.py build/queue
```

Use a fresh output directory for the native run. It retains images locally. The committed records include the generated source, elaboration, model observations and receipts. Native receipt replay requires the matching image and environment.

## Checked byte scans

On 12 December 2026 the scanner implementation at `d19f5d3` passed [four control groups](scans/tests.tap). Corrupting a table action, vector range, end-test ordering, vector length, unsigned comparison, block extent, operand identity or layout prevented specialization. In every case optional mode emitted byte-identical ordinary code and required mode failed. The tests also rejected a changed helper, certificate and output. An emitting helper and an overflowing increment stayed ordinary.

The [18 model observations](scans/model.json) include lengths 0, 1, 15, 16 and 17, the two signed I64 extremes, nonzero starts, dynamic bytes, invalid bytes, explicit effects, operand evaluation order and a trapping increment. Both targets, both layouts and both lowering modes yielded [144 matching receipts](scans/receipts.jsonl). Outputs including trap positions matched within each pair. The runner replayed each image before recording success. Only the receipts are committed. The [native runner](../../tests/optimization/scan-native.mjs) and [timing script](../../benchmarks/optimization/scan.py) are at `d4b9b2d`. The two complete macOS RC bundles can be checked directly. [Replaying all eight](../../tests/optimization/replay-scans.py) regenerates ordinary code for both layouts and targets and compares every saved decision.

```sh
bin/fenrir verify-scan verification/extensions/scans/macos-arm64/rc/http
bin/fenrir verify-scan verification/extensions/scans/macos-arm64/rc/fields
python3 tests/optimization/replay-scans.py
node --test tests/optimization/scan.test.mjs
node tests/optimization/scan-native.mjs build/scan-cases
python3 benchmarks/optimization/scan.py build/scan-times
```

The [paired router measurements](scans/report.json) use the original 27 HTTP heads, 500 rounds per timed process, four checked response fields, one warm-up pair and 12 alternating measured pairs. Timings exclude startup. The point estimate is the median of per-pair ratios and the interval resamples those pairs 10,000 times. Validation time is one build observation inside lowering. Peak RSS includes the tender for Solo5. The Apple Silicon host was busy with unrelated work and a proof check.

| Target | Layout | Checked / ordinary time | Bootstrap 95% interval | Peak RSS ratio | Check ms |
|---|---|---:|---:|---:|---:|
| macOS ARM64 | RC | 0.203 | 0.171–0.241 | 1.000 | 21.471 |
| macOS ARM64 | GC | 0.158 | 0.137–0.218 | 1.009 | 16.138 |
| Solo5 SPT | RC | 0.214 | 0.176–0.256 | 1.002 | 19.294 |
| Solo5 SPT | GC | 0.197 | 0.185–0.205 | 1.000 | 20.003 |

This measures two verified scan insertions relative to the same compiler with the pass disabled. It leaves instruction semantics, other lowering and the full application scorecard open.

## Task-aware generator comparison

On 12 December 2026 the [comparison runner](../../tests/synthesis/task-comparison.mjs) used the original [C1 generator](../../tools/tc1/task-generate.mjs) with seeds 1 through 8 and the complete eight-element [scope sketch](../../examples/synthesis/cancel.json). Both lanes get five minutes, eight attempts, at most 80 nodes per artifact and the same 1,000-step, 256-path, 50,000-transition bounds per exploration. They pass through the byte validator, Shen structural checks, derivation search and fixed typing checker. Inverse search also pays for source elaboration. The instrumented production explorer records consecutive transition rule pairs. It retains the original scheduler and transition functions.

The target requires the same child's blocked receive and removal on the same channel, followed by abandonment of its owning scope without further emissions by that child. For candidates reaching the target the runner drops child cancellation on scope abandonment in an isolated Shen model. A mutant observation counts as a failure only if the baseline exploration completes and excludes that observation.

| Generator | Attempts | Fully explored programs | Completed paths | Rules / adjacent pairs | First failure | Smallest failure |
|---|---:|---:|---:|---:|---:|---:|
| Inverse | 8, including 6 checked prunes | 2 | 45 | 14 / 36 | 3.361 s | 22 nodes within this sketch |
| Forward | 8 | 0 | 2,048 | 17 / 78 | UNKNOWN | UNKNOWN |

Removing a yield takes the 24-node failing instance to 22 nodes. The model always emits `after` and returns 42. The mutant can deadlock. The forward generator covers more transitions. Its explicit discontinue template spawns a child returning a constant, so this experiment strongly favors the inverse grammar for this particular goal. All eight forward candidates reached the path limit. Neither the timings nor an exhausted budget establish a general efficiency ranking.

The second run reproduced all non-timing results and both witness files byte for byte. Use a new output directory to rerun the two generators, both validators and the mutant.

```sh
node tests/synthesis/task-comparison.mjs build/task-replay verification/extensions/synthesis/tasks
```

## Checked constructor reuse

On 12 December 2026, [four control groups](reuse/tests.tap) and the [combined scanner and reuse suite](reuse/combined.tap) passed. All eight published scanner plans still passed reconstruction. Changing the child's separate dynamic guard, the shared-field mask, the allocation fallback, a trap edge, a trap drop or code in another function caused the ownership checker to refuse the rewrite. Optional mode returned identical ordinary bytes, and required mode failed. A second use of a token and a forged unwind ledger also failed their controls.

For the [shared child](reuse/macos-arm64/updated/decision.json) the first parent's token can hold the new cell and the old child's token can hold the new parent. Both are in the 24-byte size class. The shared child requires a separate uniqueness guard. Input 0 produced `(tuple true false)` on both targets. In the [counter](reuse/solo5-arm64-spt/bump/decision.json) the overflow trap must still drop the unspent token. The [model](reuse/bump.json) expects an Overflow trap at the maximum I64 input.

The initial Solo5 GC campaign was interrupted when the Docker daemon stopped. The fresh run completed all 36 [native observations](reuse/receipts.jsonl) and replays. These include both programs with three inputs, both targets and ordinary RC, checked RC and GC. RC leak checks were enabled and comparisons included trap locations. Rebuild to get runnable images. The four stored code bundles can be checked without a native toolchain.

```sh
for target in macos-arm64 solo5-arm64-spt; do
  for name in updated bump; do
    bin/fenrir verify-reuse verification/extensions/reuse/$target/$name || exit
  done
done
node --test --test-concurrency=1 tests/optimization/scan.test.mjs tests/optimization/reuse.test.mjs
node tests/optimization/reuse-native.mjs build/reuse-native
python3 benchmarks/optimization/reuse.py build/reuse-timing
```

The [paired timing report](reuse/report.json) measures two million checked increments per process with result and status checks, and a final live object count. One warmup pair precedes 12 measured pairs with alternating order. Intervals resample the paired ratios 10,000 times. Peak RSS includes the Solo5 tender. The host had concurrent load. Lowering is one observation per variant. Required mode pays for two emissions, while the check column measures just validation.

| Target | Checked / ordinary time | Bootstrap 95% interval | Peak RSS ratio | Check ms | Ordinary / required lowering ms |
|---|---:|---:|---:|---:|---:|
| macOS ARM64 RC | 0.792 | 0.736–0.935 | 1.005 | 6.37 | 479 / 629 |
| Solo5 SPT RC | 0.822 | 0.548–0.876 | 1.000 | 5.54 | 207 / 1,239 |

The measurement applies to this counter and the checked subset. Default legacy Perceus, general register or instruction correctness and application performance still need separate evaluation.

## Carry proof

On 12 December 2026 the [capture](carry/real.json) read 37 definitions from the locked JIT. Búri's adapted Shen checker passed 19 upstream checks. Both checkers rejected the raw shape and accepted the lowered proposal with five decrease obligations, an unreachable branch and a host hypothesis. The [concrete program and verdicts](carry/CarryTerm.v) remain separate from the direct proof. [Carry.v](../contracts/Carry.v) proves correctness and termination on the unlowered term with unbounded continuation stack. It uses the actual machine and evaluator. Replacing 9 by 10 produces [an invalid digit](carry/mutant/real.json) despite structural acceptance. The [threshold](carry/mutant/threshold.log) and [rank](carry/rank/decrease.log) controls both prevented proof completion.

The first combined kernel audit lost the Docker daemon. After restarting OrbStack, both separate kernel audits succeeded against the freshly compiled proof objects. The [runner and prerequisites](../contracts/README.md) give the exact replay procedure. This is conditional on the capture and translation boundary. This stage stops at the arithmetic lemmas. The [later derivation](../preservation/README.md) handles the exact lowered carry body. JIT correspondence and native preservation remain open.

## Checked signed addition

On 12 December 2026 the [carry stage](carry/report.json) including borrowing and bounds rebuilt from the pinned archive and passed both kernel audits. The [second stage](checked-add/checked-add.json) closed the comparison and printing premises with 22 linked Fenrir definitions and 16 kernel helpers. The independent `coqchk` run succeeded on `CheckedAdd` and its dependencies. All 16 printed assumption checks in that stage were closed under the global context. The [proof chain](../decimal/README.md) includes a treatment of the higher-order map closure and exact ASCII decimal spelling.

The [conclusion](../decimal/CheckedAdd.v) gives a Total application contract and finite-fuel existence in Búri's evaluator for every pair of canonical signed I64 texts, with overflow if and only if the mathematical sum lies outside the signed interval. The successful spelling is unique. The positive-bound mutant returned `9223372036854775808` for maximum plus one on the JIT and [failed the literal bound proof](checked-add/limit/failure.log).

The result is conditional on capture and translation. It includes neither JIT execution fidelity nor native code generation. A skeleton checked by Búri does not settle these questions. The raw structural certificate still fails at the unsupported forms. The semantic argument uses Búri's machine directly. See [replay instructions](../decimal/README.md#replay-from-the-checkout-root).

## Local preservation and requalification

The original signed proof replay matched before packaging. The installed command then rebuilt the proof at `663b878`. The carry report changed only in the Nix executable and flake hashes. All captured terms and negative controls were byte-identical. Signed evidence changed only in the base digest. The [new side report](preservation/sides.json) binds that signed report to the helper captures and literal register fragments. Its [derivation and scope](../preservation/README.md) distinguish a specific Búri Total derivation from structural acceptance and whole-program claims.

At `fa550e6`, `python3 tests/modules/native.py build/queue` regenerated all six module records and 104 native receipts byte for byte against the [retained cases](modules). Only the JIT field differed in the six model records. The [refresh](refresh/README.md) identifies both JIT builds.

## Next steps

1. **Functional alpha remains open.** The [local application rehearsal](refresh/README.md) passed after the heap fixes. A second engineer must independently install the candidate and exercise edit, build, trap diagnosis and replay. P4 covers cancellable waits under the versioned contract. Mixed durable task bodies and unbounded exactly-once delivery remain outside the result.
2. **The original Solo5 kernel campaign failed.** Its [search, checking and streaming results](kernels/README.md) remain archived. The [subsequent native work](../solo5-speed/README.md) separates process, guest, allocation and call costs and replays the updated installed scorecards. Service capacity and tail latency remain separate gates.
3. **Proof coverage is local.** The [Shen and THORN proof](../theorems/README.md) covers ten linked load-pair rewrites under a functional memory model. Reachable memory validity and architectural correspondence remain open. The [next proof milestone](../../GOAL.md#next-proof-milestone) follows checked addition through both exits of a loaded program. Dynamic continuation use, ownership transfer and general compiler preservation remain open.
4. **Search and rules are bounded.** Add a protocol for a concurrently draining queue before extending private occupancy rules to running consumers. Keep exhausted forward searches and the duplicate-job query on the correct contract UNKNOWN.
