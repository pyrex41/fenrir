# Shen extensions implementation and evidence

Baseline on 11 December 2026 is `3b9501e`. Keep the [direction amendment](../../docs/design/04_DIRECTION_AMENDMENT.md), [roadmap](../../docs/design/SHEN_ROADMAP.md), [five experiments](../../docs/design/SHEN_EXTENSIONS.md), [execution gates](../../GOAL.md) and [scorecard](../../docs/WORK_FILE.md#4-performance-gates-and-measurement) in force. [P0–P3](../shen-roadmap/README.md) have historical development evidence only. The baseline working tree was clean on Darwin arm64. Local Shen/JIT 0.16 from the locked source has executable SHA-256 `b3ba966c117636709fe5ed96a8f20cb8db3fa700f80264c803387969e149d96b`. The local Solo5 SPT arm64 image has ID `sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409`.

## Plan and gates

Each row stays open until its exit tests have recorded evidence. A search engine may propose a program, derivation or optimization. A fixed judge must reconstruct its obligations. Preserve failing cases and explicit limits.

| Work | Next implementation and required controls | Status |
|---|---|---|
| Synthesis | Start with typed finite grammar holes, inverse constraints, cost order, learned failing inputs and schedules. Audit the four fixed-order breakfast cases and discover a one-slot concurrent solution. Check each cheaper candidate. Replay without search. | OPEN |
| Wider synthesis | Generalize to cancellation with a real removed waiter, compare against task-aware generation under equal budgets, solve another application, then search retry histories. | OPEN |
| Library rules | Check private builder operations against fixed primitive transitions. Use sequents for library constraints, affine use, fresh identities and source spans. Reject blanket rules, missing premises, lying wrappers, capture and stale evidence. | OPEN |
| Durable cancellation P4 | Specify versioned wait versus commit first. Compare Shen and Maude histories. Inject death, loss, retries, cancellation, digest and tenant changes in OTP and SQLite with both native workers. Inspect restart state and kill three mutants. | OPEN |
| Libraries P5 | Qualify names, check interfaces, seal private representations and instantiate reachable generics under profile budgets. Swap two persistent FIFOs beneath unchanged prover and dispatcher clients. Infer traversal effects and test handlers, escape and purity failures. | OPEN |
| Checked optimization | Independently validate scanner control flow, byte actions and layouts. Corrupt the table, range and guard. Check reuse ledgers including aliases and trap exits. Observe fallback separately. Pair ordinary and specialized runs on both targets. | OPEN |
| Formal reasoning | Capture actual KLambda under the pin. Replay Búri's map example, prove measured decimal carry and then signed parsing, subtraction, normalization and checked addition including termination. Check changed terms, threshold and decrease. Track every semantic obligation separately from certificate acceptance. Then extend toward one-shot, ownership and compiler preservation. | OPEN |
| Integration | Exercise CLI and examples across macOS ARM64 and Solo5 SPT, RC and GC where applicable. Refresh affected P0–P5 checks on final source. Publish matched benchmarks and separate proof, functional and performance assessments. | OPEN |

## Evidence matrix

Record source and tool identities, bounds, exact command, expected and observed results, negative controls and replay instructions for each new entry. An interrupted run or exhausted bound cannot discharge a gate. Keep implementation history separate from theorem status.

| Revision | Check | Scope | Evidence |
|---|---|---|---|
| Through `3b9501e` | Original milestones | Historical P0–P3 only | [Report](../shen-roadmap/README.md) |
