# Fenrir execution goal

Make Fenrir able to explain why a program typechecks, explore its permitted behavior, and reproduce the first observable disagreement with a native executable. Demonstrate this on two live channels and on a durable service that loses its reply after commit.

## Checkpoint

All six milestones have [revision-specific development evidence](verification/extensions/README.md). The [native refresh](verification/extensions/refresh/README.md) covers P0–P4 and the installed applications. [P5](verification/extensions/README.md#module-campaign) covers two sealed queues with unchanged clients. The [installed replay](verification/extensions/refresh/README.md#installed-proof-replay) rebuilt the checked-add and local results. [Checked optimizations](examples/optimization/README.md) cover byte scans and restricted RC reuse.

The [original kernel campaign](verification/extensions/kernels/README.md) failed on Solo5. On 12 December 2026, [both installed kernel scorecards passed at `369c9f7`](verification/solo5-speed/README.md#installed-scorecard-at-369c9f7). Functional alpha still requires independent installation. High-performance alpha remains open pending the same release's functional, service capacity and tail latency evidence.

## Next proof milestone

Follow the [source-to-exit plan](verification/add-image/PLAN.md) and track the [checked-add proofs and remaining obligations](verification/add-image/README.md). The [first stack save](verification/add-image/README.md#the-one-bit-bakery) reaches the full-address constructor after the guard write for both word addresses on the constructed sample layout. Proving successful translation and reaching that state from boot are still open. The complete source-to-image theorem remains open.

Prove one complete checked-I64-add program from its exact Fenrir source to the loaded Solo5 ARM64 image. For every signed operand pair under an explicit launch contract, execution must terminate with the mathematical sum when representable or report overflow at the source location otherwise. Exclude unexpected faults, writes and effects. Demonstrate a valid launch state and retain rejected variants.

1. Close the [capture and translation gap](verification/decimal/README.md#remaining-trust-and-proof-obligations) between the source artifact, executable Shen and Búri's checked terms. Bind the result to the program being compiled.
2. Carry the [register proof](verification/preservation/README.md#three-local-results) through operand placement, encoded instructions, both exits and the trap reporter. Use [ARM-02 through ARM-04](verification/aarch64/PLAN.md#dependency-ordered-work) and the relevant runtime obligations from ARM-06.
3. Require an independent rebuild and kernel check from retained inputs. Mutate the artifact, instruction, branch and reported source location separately. A missing premise or exhausted search leaves the theorem open.

The [Shen and THORN load-pair proof](verification/theorems/README.md) demonstrates reconstruction on ten linked rewrites. Extending it requires reachable heap invariants and architectural instruction proofs. Dynamic one-shot use, ownership transfer, cancellation and general compiler preservation remain separate obligations.

## Original roadmap launch

Run from the Fenrir checkout in Codex.

```text
/goal Execute GOAL.md and docs/design/SHEN_ROADMAP.md end to end. Start by reproducing and fixing the P0 channel isolation bug and false passes in memory-mode comparison. Continue through P1–P5 and both bounded research tracks. Implement, test and retain replayable evidence for each milestone on macOS ARM64 and Solo5 SPT where applicable. Keep unresolved gates explicit, continue independent work, and finish with the evidence matrix and release assessment.
```

## Start here

1. Read the [roadmap](docs/design/SHEN_ROADMAP.md), [direction amendment](docs/design/04_DIRECTION_AMENDMENT.md) and [alpha criteria](docs/WORK_FILE.md). Inspect the checkout and preserve existing work. Ensure the plan and [witness](docs/design/two-channels.fen) are available in any isolated worktree.
2. Record the revision, local changes, toolchain and available targets. Use the locked Shen/JIT. Distinguish local development runs from installed-package checks. Bound execution time, exploration and artifact size.
3. For a fresh P0 reproduction, run the roadmap's channel example before editing. At the assessed revision the Shen model and tracing GC returned 22 while reference counting returned 11. Preserve that failure as a regression. If the current revision already passes, use the original revision or a controlled mutant to show the check catches the defect.

## Delivery checklist

The roadmap defines the detailed tests. Work in small, reviewable changes. Start with P0 and then P1. Use P1's checked evidence in P2, the P0 regressions in P3 and the P2–P3 tools in P4. Carry the service and prover into P5. If a target is unavailable, keep going on all work that can run independently.

- [x] **P0 — Native correctness.** Fix channel identity and lifetime. Verify both memory managers on both targets. Require the comparison harness to reject matching timeouts and unexpected build failures.
- [x] **P1 — Shen typing.** Align profile limits, cover time and remote schemas, run the nine-source matrix and full C1 grammar differential, and require both validators for covered profiles. Preserve independent checks and explicit UNKNOWN results.
- [x] **P2 — Explanation.** Ship `fenrir explain` with source locations and independently replayable derivations. Distinguish typing evidence from execution traces.
- [x] **P3 — Counterexamples.** Ship `fenrir explore` and `fenrir compare`. Automatically find, shrink and replay the channel defect and a cancellation mutant. Recheck the repaired runtime with the same witnesses.
- [x] **P4 — Durable cancellation.** Specify the combined behavior under a versioned contract. Replay cancellation, crash, restart and retry through Shen, Maude and the native service with OTP and SQLite. Inspect durable records, tenant isolation and waiter cleanup.
- [x] **P5 — Language reuse.** Run the prover and job dispatcher unchanged against two opaque queue implementations. Check effect-polymorphic traversal and required rejection cases.

After protecting P0, run the roadmap's two bounded experiments. For **checked specialization**, compare the byte scanner and one ownership rewrite against ordinary lowering, including corrupted evidence. For **Búri**, attempt the checked-add theorem on the actual Shen implementation and replay its certificate. Record a negative experiment with its reproducer, precise limitation and next test. A missing proof stays open.

## Evidence and completion

Maintain a revision-specific report under `verification/`. For every required check record the milestone, command, source and toolchain identities, profile, target, memory mode, input or schedule, bounds, expected and observed behavior, verdict and evidence path. Include artifact and image hashes where relevant. At each checkpoint record the next executable step so a resumed run can verify what still applies.

Keep the model independent of optimization decisions. Preserve registered gate meanings and historical results. Never weaken a check to make a candidate pass. Distinguish a disagreement, an unavailable dependency, an exhausted search and an intentionally deferred claim.

Finish by rerunning affected checks on the final tree, verifying the diff and documenting one-command reproductions. Report P0–P5 against their exit criteria, the two research outcomes and any remaining blockers. Rebaseline the applications against the existing performance scorecard. Report functional alpha, performance alpha and proof coverage separately. An unavailable target, missing independent installation or unproved theorem cannot be counted as a pass.
