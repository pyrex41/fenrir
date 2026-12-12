# Making Fenrir's executable rules useful on every build

Assessment and proposed work order, 11 December 2026, against `656c5c6199bca9ea53cba5749f20af70b36b1c62`. This proposal leaves the [owner decisions](04_DIRECTION_AMENDMENT.md), registered campaigns and [alpha criteria](../WORK_FILE.md) intact.

The [execution goal](../../GOAL.md) gives the launch command, milestone dependencies and completion criteria. The experiments below describe the starting point.

## Implementation checkpoint

P0–P3 now have [development results and replay instructions](../../verification/shen-roadmap/README.md). The channel example returns 22 in both native memory modes. Both validators run by default. The CLI supports `explain`, `explore` and `compare`. [P4](../../verification/extensions/README.md#durable-cancellation) has bounded development results for cancellable host waits. [P5](../../verification/extensions/README.md#module-campaign) has development evidence for two representations, generic traversal and both clients. The two research tracks remain open. [Programming with Shen](SHEN_EXTENSIONS.md) develops the next experiments and their failure tests.

## Original assessment at `656c5c6`

**Start with a wrong answer.** Two live channels contain different numbers. The program asks for the second. The Shen model returns 22, the default native runtime returns 11, and both finish successfully. A language that can explain this difference, reduce it to seven lines and keep it from coming back has a compelling reason to exist.

The product I would aim for is a native functional language for services where the hard questions involve concurrency and failure. A developer should be able to ask three questions about the same source line.

1. **Why is this allowed?** Show the checked type, effects and resource obligations.
2. **What could happen?** Show permitted histories and a replayable schedule within explicit bounds.
3. **Did my executable obey the rules?** Show the first difference in observable behavior, the input and the smallest reproducer found.

Fenrir already has pieces of all three. Connecting them is the highest return on its investment in Shen.

## Where Shen is doing real work

The [walkthrough](../WALKTHROUGH.md) maps the pipeline. The interesting distinction is which decisions each part can make.

| Area | Assessment at this revision | Next use of Shen |
| --- | --- | --- |
| Executable semantics | **Strong.** [Exact I64](../../models/tc0/i64.shen) avoids host integer assumptions. The [task machine](../../models/tc1/task-machine.shen) layers scheduling, cancellation and channels over the handler machine. The scheduler choice is an input. | Use these machines to answer history queries and judge native changes automatically. Keep their transition logic independent of code generation. |
| Parsing and elaboration | **Strong for the current language.** The [byte reader](../../frontend/reader.shen) preserves positions. [Elaboration](../../frontend/elaborate.shen) uses pattern matching and repeats over the call graph to infer finite effect sets. Libraries share a namespace. | Preserve spans and provenance through elaboration. Prototype parametric libraries by elaborating to the current core before adding runtime machinery. |
| Programmable logic | **Deep, with limited reach.** [Search](../../typing/search.shen) really uses a Shen `datatype` and sequent proof search. It constructs explicit trees. [The fixed checker](../../typing/checker.shen) checks the conclusion against the artifact and input and rechecks premises without search. [The driver](../../frontend/main.shen) normally asks JavaScript to validate the artifact and only invokes the Shen checker on request. It discards a successful derivation. | Make a checked derivation available to users. Use untrusted search for richer elaboration, diagnostics and test generation. Keep the checker small and reviewable. |
| Exploration | **Strong, fragmented by feature.** [Gleipnir](../../harness/README.md) has [choice-driven generation](../../harness/tc1-generate.shen), shrinking, mutants and [schedule exploration](../../harness/tc1-task-explore.shen). The latter compares sets of observations under two schedulers and exercises a JavaScript candidate. | Generate witnesses for specific rule combinations, including resource lifetimes. Feed reduced witnesses to the native runners. Distinguish missing coverage from a pass. |
| ARM64 compiler | **Substantial.** [Shen emits assembly](../../backends/arm64/emit.shen). [Handler splitting](../../backends/arm64/handler-context.shen) already verifies local obligations. [Perceus](../../backends/arm64/perceus.shen) and [hot path rewrites](../../backends/arm64/hotpath.shen) reason about liveness and sharing. [Byte scan](../../backends/arm64/byte-scan.shen) already specializes a bounded predicate over all 256 inputs. | Check more transformations independently. Connect compiler assumptions to C layout checks. Prove the value of specialization on a second workload. |
| Services and proof | **Promising, bounded.** [Accepted job](../../models/service/accepted-job.shen), [remote systems](../../models/tc1/remote-system.shen) and [upgrade histories](../../models/service-a4/upgrade.shen) give applications observable contracts. [Rocq](../../verification/aarch64/README.md) covers closed compiler subsets against a handwritten machine. | Compose cancellation with durability. Establish one checked theorem about actual Shen code through Búri. Keep whole-image correctness and general type soundness open. |

**Keep the independent implementations.** The C runtime, JavaScript validator and comparison implementations, OTP host and [Maude cross-check](../../verification/maude/README.md) provide valuable differences in implementation and assumptions. Share formats, identities and observations. Deriving the model, optimizer and only judge from one rule generator would let one error survive every comparison.

Shen's own expressive power also needs boundaries. The [sequent experiment](../../verification/shen-proving/README.md) shows how an unsound rule can make a false judgment derivable. A checked tree establishes derivability under the stated rules. Soundness of those rules, compiler preservation and progress under scheduler assumptions each need separate evidence.

## Experiments on this checkout

Local development evidence on Apple Silicon, Node 22.23.3. The offline Nix build timed out. I built Shen/JIT 0.16 locally from the locked source `c25f594` after matching its NAR hash and checking the flake's kernel 43.7 and bootstrap archive hashes. This run did not exercise the installed package, Solo5, the full campaign or a fresh machine.

### One channel reads another channel's message

[Run this program](two-channels.fen) from the repository root with the project toolchain available.

```sh
src=docs/design/two-channels.fen
export FENRIR_REQUIRE_SHEN_TYPING=1
sh frontend/fenrir.sh run "$src" fifo fenrir-native-standalone/1
FENRIR_MEMORY=rc FENRIR_RC_CHECK=1 bin/fenrir run --target macos-arm64 "$src" 0
FENRIR_MEMORY=gc bin/fenrir run --target macos-arm64 "$src" 0
```

| Example | Shen | Reference counting | Tracing GC |
| --- | --- | --- | --- |
| Two live channels, receive from B | 22 in 46 steps | **11**, exit 0 | 22 |
| [Discontinue and join](../../tests/native/discontinue-joins-child.fen) | Only `after`, then 42 | Same | Same |
| [Shared child](../../models/compiler/shared-child.fen) | `(tuple true false)` | Same | Same |

The [RC header](../../runtime/native/heap.h) stores a 16-bit tag. [Allocation](../../runtime/native/heap.c) narrows the tag. [Channel allocation and release](../../runtime/native/task-entry.c) compare it to `0x40000000`. Clang warns that the inequality is always true. A second live handle can reuse the first slot and the release callback misses channels. Keeping both handles alive through the receive makes this observable without any competing tasks.

**Control.** Changing only the channel constant to a representable value (`0xfffc`) in a temporary runtime restored 22. [The existing reuse regression](../../tests/native/channel-reuse.fen) also returned incorrect bytes on stock RC and the expected `keep!` in that control. Treat the constant as a diagnostic experiment until the reserved tag range and release behavior have been checked. No runtime patch is part of this proposal.

A separate test of [the comparison function](../../tools/aarch64/compare-memory-modes.py) with injected observations produced PASS for two build timeouts and PASS for two run timeouts. Two failed builds yield SKIP. The [CI script](../../tools/aarch64/check-memory-modes.sh) also runs annotated expectations separately. This experiment concerns the comparison step only and says nothing about a particular CI run.

### How far the fixed checker reaches

I ran `bin/fenrir check` with `FENRIR_REQUIRE_SHEN_TYPING` set to 0 and 1 on each row. All nine passed by default. This deliberately varied sample measures specific boundaries. It cannot estimate the fraction of all Fenrir programs supported.

| Source | Nodes | With the Shen checker required |
| --- | ---: | --- |
| `examples/recursive-sum.fen` | 20 | Accepted |
| `tests/native/discontinue-joins-child.fen` | 29 | Accepted |
| `examples/service/accepted-job.fen` | 121 | Accepted with a typed host probe |
| `tests/native/virtual-clock.fen` | 10 | Unsupported time schema |
| `examples/remote/ledger-caller.fen` | 109 | Unsupported caller schema /3 |
| `examples/remote/ledger-peer.fen` | 40 | Unsupported serving schema /4 |
| `benchmarks/http/service.fen` | 711 | Node limit |
| `benchmarks/framed-log/stream.fen` | 1,120 | Node limit |
| `benchmarks/framed-log/persistent-decoder.fen` | 1,147 | Node limit |

**Control.** [Native validation](../../frontend/validate.mjs) selects [2,000 nodes](../../spec/native/standalone-v1.json). [Shen structure checking](../../typing/structure.shen) fixes the limit at 200. Changing just that comparison to 2,000 in a scratch copy let all three large cases pass with the same artifact hashes as their default checks. No search budget change was needed. The portable limit should stay explicit.

The five [typing tests](../../tests/typing/typing.test.mjs) passed on a complete rerun after a schedule subprocess timed out on the first run. The cancellation model also needed a retry. These runs establish neither timing bounds nor release qualification.

## Proposed delivery order

### P0. Restore trust in native results

**First change.** Promote the seven-line witness into an annotated native regression. Centralize reserved tags for both layouts, assert width and disjointness from user constructors and byte tags, and test release and reuse of a slot. Exercise two live channels, a saved channel while others churn, queued managed values, blocked waiters, cancellation and exhaustion. Check the behavior at 64 live slots and on the next allocation against a documented profile decision.

**Second change.** Require completed runs for agreement. Report timeout, failed build, missing toolchain and an expected library skip separately. Require an explicit list of runnable programs and check its coverage. Inject equal timeouts, an unexpected double build failure and the old tag defect. Each must prevent a green result for a required case.

**Exit.** The witness returns 22 and the existing reuse test returns `keep!` under both memory managers on macOS ARM64 and Solo5 SPT. The original defect turns the suite red. Retain source, artifact, image and runtime identities with the output. Until then, multi-channel correctness on default RC is a release blocker.

### P1. Extend mandatory Shen checking by profile

1. Thread an explicit profile into structural checks. Compare 199/200/201 and 1,999/2,000/2,001 nodes, depth and byte limits, malformed transport, and search exhaustion. Require matching artifact bytes and input across validators. Record limits separately from invalid terms. Keep the raw-byte validator.
2. Add time first. Specify `now`, `sleep`, duration typing and the `Time` effect. Check negative duration and overflow as runtime traps. Then add remote callers and servers. Test unused results, non-exhaustive outcome matches, a read-only peer reaching a write indirectly, and mismatched declarations. Keep system wiring checks at assembly. See [typing](../../spec/tc1/TYPING.md) and [remote effects](../../spec/tc1/EFFECTS.md).
3. Build the differential suite into CI with a required JIT preflight and zero unexpected skips. Inspect historical `a924c5c:typing/run.shen`, `families.mjs`, `mutate.mjs` and `probes.mjs` for reusable generators. Recompute expectations from the current contracts. Expand the C1 sample to all 3,600 grammar cases and track every schema separately.

**Exit.** All nine examples pass both validators. Forged, transplanted and stale proofs fail. Inference exhaustion stays UNKNOWN. Publish cost by phase on the application corpus before requiring both checks by default, one versioned profile at a time. An unsupported schema must be visible. Never silently retry in weaker mode.

### P2. Explain a checked program

Retain the checked tree on demand. Bind it to the artifact hash, entry input or probe, checker and rule versions, and profile. Replay with structure checks and `tc.check` in a fresh process without loading search. Join node IDs to source locations. For a rejection, report the failed obligation or exhaustion point without inventing a proof.

**Exit.** Run `fenrir explain` on the [cancellation example](../../tests/native/discontinue-joins-child.fen). Identify where the resumption is consumed, which scope it abandons, and why the child must finish before `after`. The first fact comes from typing. The order comes from a model trace. Show which evidence supplies each fact. Test both a successful replay and rejection after changing the input or a premise.

### P3. Make Gleipnir find the next bug

Start with the smallest family that would have found the channel bug. Generate programs with two fresh handles, capacities 1 and 2, distinguishable messages, both receive orders, early closes and an optional child. Include blocked cases with explicit bounds. Ask for a witness where values cross handles. Preserve the two distinct live bindings and the first divergent observation during shrinking.

Use a bounded Shen relation to search backwards from a desired obligation, such as a pending receive when a handler discards a scope. Compare it against the existing [forward generator](../../harness/tc1-generate.shen) at equal time and size budgets. Retain it if it finds missed mutants or reaches the same failures with less work. Track witnesses per rule pair, time to first failure and minimized size. This is a good place to try Shen's logic programming facilities without moving search into the trusted checker.

**Exit.** `fenrir explore` reports bounds, covered choices and witness schedules. `fenrir compare` takes a source, input, profile and optional schedule, emits the first divergent event or outcome and exports a replay bundle. Require the pre-fix runtime and a known cancellation mutant to fail. A deterministic run compares ordered events, traps and results. A concurrent run checks membership in the permitted observations under the declared schedule policy. Native replay alone establishes reproducibility. Exhausted exploration without an answer stays UNKNOWN.

### P4. Deliver one service guarantee end to end

Extend [accepted job](../../examples/service/accepted-job.fen) to answer a real question. What happens if the caller disappears after commit but before seeing the receipt? [Elaboration](../../frontend/elaborate.shen) currently refuses tasks mixed with durable effects. Specify a versioned combined slice before changing that refusal.

**Proposed semantics for review.** Cancellation ends the wait and cleans up its owner. An acknowledged cancellation cannot undo a committed transaction. If commit status is uncertain, retry with the same tenant, key and digest retrieves the original receipt or completes the one submission. A changed digest conflicts. The transaction body cannot suspend on arbitrary task operations. External delivery has its own contract.

| Injected event | What to check |
| --- | --- |
| Cancellation before dispatch | No write or live waiter. A new submission can succeed. |
| Cancellation racing commit | Every observed state fits an allowed atomic ordering. A retry converges to one report, job and retry record. |
| Worker death after commit, lost reply, duplicate or late reply | Stable receipt on retry. No second job, resurrected waiter or cross-tenant observation. |
| Retry under another tenant, or same key with changed digest | Tenant isolation and an explicit conflict for the changed digest within a tenant. |

First enumerate short histories in Shen and independently in Maude. Then run the same cases through OTP, SQLite and both native targets. Inspect persisted state after restart as well as the event log. Mutate deduplication, cleanup and commit order independently.

**Exit.** One documented command replays the difficult history from source through crash, restart, retry and storage inspection. Publish the bounds, fairness assumptions and uncovered cases. Keep exactly-once claims scoped to the committed records.

### P5. Let two applications drive the next language features

Use the prover and a job dispatcher as clients of a generic opaque queue. Start with qualified names, private constructors, explicit type parameters and separately checked interfaces. Elaborate closed instances to existing monomorphic forms under a size budget. Require two representations to pass unchanged clients and reject constructor access, mixed element types and incompatible interfaces.

Next add a traversal whose callback may emit or remain pure. Use Shen to infer the effect variable and produce explicit evidence at each use. Require handled effects to disappear correctly, disallow escaping resumptions and reject an effectful callback in a transaction that forbids it. This is the decision point for general effect rows and richer constraints. Defer unrestricted macros and a parser rewrite until a concrete library needs them.

**Exit.** Run both clients against both representations through the model and on both native targets. Compare outputs, events and traps. Keep the interface and effect rejection cases in CI.

## Two bounded research tracks

Run these alongside delivery once the first regressions are protected.

- **Checked optimization.** Start with the [byte scanner](../../backends/arm64/byte-scan.shen). Emit the recognized loop, byte table, boundary conditions and provenance. Independently check all 256 decisions and test empty input, invalid indices, overflow and evaluation order against ordinary lowering. Reject a corrupted table. Try a second parser without workload-specific rules. Next check one ownership rewrite for aliases and drops on every exit using the [shared-child cases](../../models/compiler/README.md). Keep ordinary lowering when an optional optimization cannot justify itself.
- **Proof through Búri.** Attempt the amendment's checked-add theorem on the actual [I64 operations](../../models/tc0/i64.shen) used by the machine. State canonical input assumptions and require either the exact in-range sum or Overflow precisely out of range. Pin the KLambda term and checker, replay the certificate and break a premise deliberately. If the logic cannot express the induction, record the first missing lemma and leave the theorem open. Extend to one-shot usage only after this path works.

## Release decision

Keep a small dashboard per revision with required programs completed, unsupported schemas, unknowns, divergent traces, mutants detected, replay success, proof scope and paired performance. Record model, compiler, runtime, flags, target and toolchain identities. A new checker or model version needs an explicit evidence refresh.

Use the [existing scorecard](../WORK_FILE.md#4-performance-gates-and-measurement) for speed. Rebaseline today's RC and GC implementations on prover search and checking, HTTP, framed logs and durable jobs. Separate compiler time, execution, memory and service latency. The [migration ratios](../../verification/backend-migration/README.md) predate later RC work. Compare matched outputs and at least ten paired samples before prioritizing another optimization.

**Functional alpha** still needs a second engineer to install the package, change an application, build both targets and reproduce a failure outside the checkout. **Performance alpha** additionally needs the published thresholds on that release. Neither milestone establishes universal correctness.
