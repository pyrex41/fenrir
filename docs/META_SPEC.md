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

## Applying the tools to the checked-add proof

On 13 December 2026 I tested the sibling working tree at HEAD `71724cb`
with Fenrir at `8fbaa92`. The sibling had local changes. The paths below
are relative to that working tree. Fenrir's [proof plan](../verification/add-image/PLAN.md)
and pinned checker remain authoritative.

### First transfer — prove what the checker accepted

Start with `shen-hol/Decoder.v` and `Refine.v`. The theorem
`captured_bytes_typed` takes a successful evaluation of a captured decoder,
recovers the consumed frames and derives the requested equality from a true
premise. This is a pattern for proving the link between two representations.
Its evaluator covers a small pure fragment. Fenrir already has Búri's
parser and execution semantics.

1. Start with one definition on the path from `dm.run` to `tc0.arithmetic`.
   Give the existing captured data a canonical byte framing. In Rocq recover
   the original KLambda tree and the unconsumed suffix. Require empty final
   suffix, exact arity and the independently specified name and body.
2. Generalize to the 38 base and 16 additional definitions. Compose with
   [capture_exact](../verification/add-image/Capture.v) and then
   [local_program](../verification/add-image/Program.v). Reject trailing
   input, a changed binder, a reordered definition and a valid derivation
   for the wrong source. Keep JIT readback, primitive agreement and kernel
   tokenization explicit until separately justified.
3. Apply the same endpoint check to THORN evidence. Bind each derivation
   to its source site, linked words and requested conclusion. Reconstruct
   those endpoints from retained inputs before replaying the proof.

### Second transfer — connect the two stack words

Use `prooflab/composition/calculi.shen` as a model for sharing variables
across sequent premises. Have Shen propose the two steps with the same
image and operand identities. Share the **entire** intermediate register
and RAM state between the first output and second input. In Rocq require
witnesses of progress and a preservation result for every allowed reply.
Reject a stale second input even if its final sum agrees.

The [guard proof](../verification/add-image/SailWalkGuard.v) starts both
calculations at one snapshot. A new proof still has to connect processed
addresses to [size](../verification/add-image/SailSize.v), generated
descriptors to [alignment](../verification/add-image/SailAlignmentCheck.v),
and the actual Sail memory events to one evolving RAM. The sibling's
AcceptedJob checker illustrates replay of transitions. Its rules describe
a different system. Loader, ABI, startup, host progress and both exits
still require Fenrir-specific proofs.

### Reproduction and limits

From the sibling root with Fenrir's locked Shen/JIT 0.16 executable in
`SHEN_JIT`, Docker proof image available and Rocq with Stdlib on the
catalogue path, run

```sh
sh shen-hol/refine.sh
sh prooflab/composition/test.sh "$SHEN_JIT"
python3 -B prooflab/catalogue/check_target.py
python3 -B prooflab/refinement/check_certificate.py prooflab/refinement/accepted-job.json
python3 -B prooflab/refinement/check_certificate.py prooflab/refinement/forged.json
```

- The refinement kernel check passed. The two changed checkers accepted
  a broken transitivity join and a proof for a different goal respectively.
  Normalized capture SHA-256 was
  `ad010dbf5a9d11ca9c6e58818e422428e0bf960cd09819399b18872d25bd0a0d`.
- Four runs of 24 Shen queries exposed an aliased owner and a conflicting
  cost result. The baseline reproduced after the extensions.
- The catalogue passed its three arithmetic profiles and rejection tests.
  The independent AcceptedJob checker accepted three transitions and
  rejected the forged fixture at transition 2.
- For a separate expression probe I mapped `(+ a b)` to
  `(define score A B X -> (+ A X))`, with unused B zero and Old and New
  both standing for b. Calling `target.validate` with no rewrite and
  `i64-checked-v1` accepted 4 + 5 and every I64 plus zero. It reported
  possible overflow for the full product of signed ranges, MAX + 1 and
  MIN + (-1). The probe manually maps the expression. It covers neither
  parsing nor trap reporting. Use these bounds to propose safe subcases.
  The universal theorem must also prove the overflow observation and site.
