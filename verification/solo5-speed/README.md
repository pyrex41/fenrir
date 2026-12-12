# Closing the Solo5 performance gap

The starting tree is `7d59cea`, clean on Apple Silicon on 12 December 2026. The [installed scorecards](../extensions/kernels/README.md) place search, checking and streaming over the Solo5 gate. Keep the [thresholds](../../docs/WORK_FILE.md#4-performance-gates-and-measurement) and [semantic contract](../../docs/design/04_DIRECTION_AMENDMENT.md#6-what-the-compiler-must-preserve) fixed. The [extension results](../extensions/README.md) and [migration counters](../backend-migration/README.md) apply at their own revisions.

## Plan

1. Match workloads and clocks before changing code. Cross the same Fenrir and compact C prover with macOS, ARM64 Linux and stock Solo5 SPT. Check mutations, result counts, emitted and linked code, dynamic work and input identities. Compare memory layouts. Keep profiling separate from timing.
2. Rank the observed costs. Test isolated changes to call and frame handling, representation, heap management and checked arithmetic. Measure the stream's input, decode, sum and persistent update separately. Preserve the router result. Require measured benefit on real applications before selecting a new lowering.
3. For each transformation retain independent validation, ordinary fallback, required mode, adversarial controls and regression cases. Preserve trap sites, resource order, one-shot and cancellation behavior. Compare both layouts and targets with Shen. Keep proof and execution claims separate.
4. Rebuild the installed package and run both unmodified kernel campaigns. Require the scorecard to pass on each target, including memory, per-row and aggregate intervals. Keep raw reports, source identities, build times, executable sizes, startup, and workload checks. Recheck affected application and service paths. Assess service qualification separately.
5. Continue until the evidence closes the gates. Record inconclusive results as UNKNOWN. Never replace an installed measurement with a diagnostic estimate.

## Experiment ledger

| Question | Control | Decision |
|---|---|---|
| Does SPT account for the prover slowdown? | Same generated source, oracle, C table and timed entry calls across the three environments | Pending |
| Are root-frame costs still dominant? | Compare current RC and GC code and dynamic work against the historical GC evidence | Pending |
| Does faster summation solve streaming? | [Existing mixed and wide trials](../../benchmarks/optimization/sum/README.md) | Mixed improved at most 34% in the guest. Profile the remaining work before enabling any rewrite. |
