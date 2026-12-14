# Operation One More Doughnut

Fenrir compiler checker workplan · 13 December 2026

Prove that compiling [pair.fen](pair.fen) preserves checked addition. For
every signed I64 pair, exhibit a permitted launch and prove that **every**
permitted execution terminates with the specified result or overflow at
the exact source location, exact output and exit status, and no unexpected
faults, writes or effects. Bind the source, executable Shen definitions,
Búri contracts, compiled Solo5 ARM64 image and observable run to the same
operands and artifact identities throughout.

## Starting evidence

Read [the proof log](PLAN.md), [replay guide](README.md),
[meta-spec handoff](../../docs/META_SPEC.md), [project goal](../../GOAL.md),
[semantic direction](../../docs/design/04_DIRECTION_AMENDMENT.md),
[extensions](../../docs/design/SHEN_EXTENSIONS.md) and
[backend plan](../aarch64/PLAN.md). Check the retained inputs before reuse.

| Result | Evidence | Remaining gate |
|---|---|---|
| Capture | [Wire laws](CaptureLaws.v) and [restored program](CapturedProgram.v) | Relate live definitions and primitives to the mathematical store |
| Composition | [Shen sequents](sequence.shen) reject stale states | Check the actual generated derivation against a fixed Rocq goal |
| Two-word save | [Conditional proof](SailGuardPair.v), three replay groups logged at 9bfa83f | Construct both translations and cover all permitted replies |
| Whole application | OPEN | Compose all stages and replay independently |

The donor experiments demonstrate feasibility. Record which technique
actually generated each Fenrir proof and which steps still needed a human.

## First reviewable milestone

1. Freeze the statement of the existing conditional save theorem as a
   regression oracle. Reproduce the relevant composition and search
   examples in ../meta-spec at a recorded revision. Read its README,
   research/STATUS.md, shen-hol/README.md and prooflab/README.md first.
2. Give locked Shen/JIT 0.16 a library of typed rules and a goal. Use
   backward logic search to select rules, sequent calculus and THORN to
   derive premises, and emit an inert proof tree. Share descriptor,
   operands, mapping, guard, registers and RAM by unification. Do not
   supply an ordered solution or invoke the reference theorem as a rule.
3. Independently reconstruct the proof in Rocq from allowed rule IDs and
   checked substitutions. Fix the conclusion and allowed hypotheses
   outside the generator. Reject swapped words, stale registers or RAM,
   aliasing, extra assumptions and missing branches for specific reasons.
4. Remove the translation hypotheses from the requested goal. Have the
   search report precisely which leaves lack proofs. The first delivery
   is a replayable conditional derivation plus this gap report. Continue
   directly to constructing the witnesses.

## Work through closure

| Track | Implementation and acceptance test |
|---|---|
| 1. Checker refinement | Adapt shen-hol decoder, refinement, certificate and witness proofs. Prove canonical decoding, complete consumption, binding and premise agreement for accepted evidence. Trace dm.run through tc0.arithmetic, then the entire captured store. Connect capture_exact and local_program to live readback, literal conversion, translation and primitive behavior. Integrate fresh capture in replay. |
| 2. Composition | Generalize the first milestone to expressions, instructions, runtime and observations. Require matching identities and complete intermediate states. Prove progress and preservation for each allowed choice. |
| 3. Discovery | Evaluate prooflab composition, discovery, logic-search, relational, synthesis, catalogue, autodelta and incremental on recurring proof gaps. Use Shen pattern matching and metaprogramming to propose lemmas. Check each in Rocq. Separate mathematical, modular and checked arithmetic. Preserve evaluation order and error locations. |
| 4. Execution | Follow the dependency order below through the application theorem. Keep the pinned executable Arm/Sail model and Búri contracts. |
| 5. Transfer | Apply the same rule engine and checker to an existing ownership transfer proof. Demonstrate acceptance and rejection of a duplicated resource without changing the checker for the example. |
| 6. Qualification | Maintain a trusted-base inventory and machine-readable obligation register. Provide one documented clean replay from retained inputs, including generation, checking, kernel replay, assumption audit and negative controls. |

### Execution dependencies

- Derive the stronger descriptor facts needed by [alignment](SailAlignmentCheck.v)
  from actual instruction selection. Check tagaccess and a32lsmd explicitly.
  Establish the address transformation, size, alignment, fault outcome,
  mapping and final register file for the low word from the launch invariants.
  Repeat for the high word from the actual first post-state. If the final
  registers differ from the predicted cleared file, generalize the relation
  and prove the new invariant. Never assume the desired output state.
- Discharge guard_translations in [the pair proof](SailGuardPair.v).
  Account for every allowed reply and prove the two writes preserve all
  unrelated state. A single successful run establishes existence only.
- Connect loading, initialization and operand placement to the constructed
  state. Establish launch inhabitation for each pair without assuming
  execution succeeds. Follow normal return and continuous overflow reporting
  through runtime, output and exit. Prove termination on both branches.
- Compose with executable source semantics. Audit the final quantified
  statement, contract and transitive assumptions for hidden conclusions,
  unreachable cases and unaccounted effects.

## Evidence and stopping rule

With each small commit update [PLAN.md](PLAN.md) and the register with
goal, dependencies, status, source and tool hashes, replay command, trace,
assumptions and next missing lemma. Preserve existing validators. Compare
direct proof, ordinary cache and generated proof on identical goals with
cold and warm runs. Record search budget, discovery and replay times,
reused lemmas and manual edits. Retain useful mechanisms and report failures.

Mutate source, capture, premises, intermediate state, overflow behavior,
image and reported location separately. Require the intended check to fail
and the restored input to pass. Run the final replay in a fresh workspace
without development proof objects. Keep macOS ARM64 and Solo5 SPT regression
results separate from theorem evidence, including RC and GC where applicable.

Exhausted search is UNKNOWN. Missing proofs are OPEN. Record certificate
acceptance, checker refinement, conditional results and full proof separately.
Continue independent tracks when blocked. Finish only when the complete
theorem above passes independent kernel replay with justified assumptions.

### Quiet setter review, 14 December 2026

Check the transition from decoded request to return in one relation.
Require progress and exact results for every permitted choice and
successful reply. Keep error responses outside the success theorem
and justify the success policy separately. Reuse the stage induction
for byte and word stores. Then discharge the option dispatch premises.
