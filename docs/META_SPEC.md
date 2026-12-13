# Meta-spec handoff · 13 December 2026

At local revision 45e0736 the [Solo5 report](../verification/solo5-speed/README.md)
already records a passing installed package at 369c9f7. Search reached 1.515× C
with a paired upper endpoint of 1.976. Reproduce on the intended target before
assuming any current deficit. Preserve the existing workload, memory gate and
semantic contract.

## Suggested first experiment

1. Freeze the current compiler, emitted IR, workload, C control, target and flags.
   Profile calls and memory traffic on the search round. Select a repeated pure
   state read only if it is still hot. Compare with the current backend and the
   simplest local optimization.
2. Use the proposal format in `../meta-spec/prooflab/catalogue/example.json`
   from the repository root as a sketch. Keep the implementation and verifier
   here. Bind the exact before and after blocks, types, use sites and compiler
   revision. An independent checker must reconstruct dominance, aliasing, lifetime,
   ownership, evaluation order and trap obligations from the IR.
3. Reject intervening writes, unknown calls, releases, changed exceptional exits
   and stale blocks. Include each as a negative control. In checked arithmetic,
   (MAX + 1) - 1 traps even though cancellation is valid over integers.
4. Replay differential workloads with ownership checks. Rerun installed macOS
   and Solo5 scorecards in paired order. Include compiler and validation cost.
   Keep the original pass if safety or benefit is unresolved.

Meta-spec's integer proofs and polynomial decoder cover a small expression
language. They confer no authority over ARM64, effects or reference counting.
Exchange small inert fixtures with provenance. No sibling checkout is required.
