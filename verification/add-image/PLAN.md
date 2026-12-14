# One doughnut from source to exit

**Open as of 13 December 2026.** The [program](pair.fen) has one addition.
Giving it the largest signed 64-bit number and zero must print 64 ASCII
bits and exit 0. Giving it one more doughnut must report overflow at
`pair.fen:3:10` and exit 1. Those two runs illustrate a claim about **every
signed operand pair** and every permitted execution of the exact Solo5
ARM64 image. Each execution must finish with the prescribed output, no
unexpected fault or effect, and no writes outside the allowed regions.

## What the raccoons can already defend

- [Source](Source.v), [capture](Capture.v) and [execution](Run.v) link this
  small source schema to captured KLambda. Rocq checks that Búri runs the
  captured Shen driver to the specified answer for all signed pairs, under
  the [stated assumptions](README.md#source-capture-and-execution), including
  an unbounded Búri continuation stack. JIT readback and primitive agreement
  still require justification.
- [The local application proof](Program.v) checks both outcomes with a host
  that accepts complete writes. [Arm instruction proofs](SailPair.v) cover
  the ordinary return and reach the first stack save on overflow from a
  constructed call state. Saving the return address matters even for a
  three-line program because the error reporter calls another function.
- [The memory proof](SailJointMemory.v) tells us which bytes a successful
  save and reload would preserve. We still need to show the guest can
  actually access those bytes. A valid local layout can put the stack
  beyond the physical address range. Keep that counterexample.

## Work in dependency order

1. **Finish the first stack save.** Continue from [the guard write on both address calculations](SailWalkGuard.v).
   Evaluate `AArch64_S1TTWParamsEL10` for the issued addresses, carry the
   guard write forward and check size, alignment, permissions and the outer
   translation checks. Prove both eight-byte translations succeed on a
   physically backed layout with a concrete witness. Preserve the required
   registers or pass the updated state on. Keep the [one-bit failure](SailWidth.v)
   and the out-of-range stack as controls. The initializer's 56-bit write
   alone says nothing about the width at the call.
2. **Run the reporter on one memory.** Carry the save's actual post-state
   through the location write, reload and return. Derive replies from RAM.
   Prove the saved registers, stack pointer and site are correct and every
   other byte is preserved outside the specified writes. A changed mapping
   or overwritten return address must break the result.
3. **Get there from launch.** Exhibit an SPT launch for each pair. Connect
   the ELF loader, platform initialization, argument loop, ABI and prologue
   to the exact registers and memory required above. Include fetch, cycle
   boundaries, interrupts and permitted external choices. Check that a
   changed operand move or instruction encoding fails.
4. **Finish both exits.** Step through printing, logging and termination.
   Specify the host's full-write and progress obligations, exhibit a host
   satisfying them and reject a short write. Prove every allowed execution
   terminates with exactly the specified bytes, status and write footprint.
5. **Check the whole chain independently.** In parallel with steps 1–4,
   bind the exact input and locked Shen/JIT 0.16 definitions to Búri,
   justify translation and primitive behavior, and record residual trust in
   generated Arm semantics and the host. Compose the source and machine
   results for the same bytes and operands. Rebuild from retained inputs
   and run the Rocq kernel check independently. Mutate source, instruction,
   branch and site separately. Keep the goal open for any missing link.

Use the [evidence matrix and replay instructions](README.md) at each step.
Shen sequents and THORN can supply derivations for Rocq to reconstruct,
as in the [ten load-pair rewrites](../theorems/README.md). Keep
[SMT comparisons](../smt/README.md) as a way to find disagreements.
A timeout stays UNKNOWN. Neither a receipt audit nor a model comparison
closes a theorem.

## What becomes reusable

Apply the launch and memory results to the next checked rewrite. Then
prove one-shot resumption and ownership transfer across normal return,
cancellation and traps. Use the [five-track evidence matrix](../extensions/README.md)
to connect those rules to library protocols, both queue implementations,
synthesized schedules and checked reuse. Keep [whole-VM recovery and peer
upgrades](../tc1/README.md) separate until their contracts and regressions agree.

## Capture checkpoint · 13 December 2026

[CaptureWire.v](CaptureWire.v) adapts prefix decoding from meta-spec
`shen-hol/Certificate.v` and `Decoder.v` (see the [transfer record](../../docs/META_SPEC.md)).
The FKL version 1 frame contains one pair of ordered definition lists.
The reader checks octets, consumes the whole payload and bounds tree depth
at 512. The encoder targets this fixed capture's literal subset. Acceptance
requires exact bytes generated from the retained store. Rocq checks the
`dm.run` suffix law, the complete 38+16 definition round trip and reconstruction
of the linked store using Búri parsing. Controls cover trailing input, a
truncated symbol, another version and an out-of-range octet.

[CapturedProgram.v](CapturedProgram.v) starts the local theorem using the
restored store. Development compilation reports all six printed results
closed under the global context. To replay after the first-save build,
copy its compiled dependencies to a fresh proof directory together with
these two sources and `sail/join.sh`. Run `sh join.sh CaptureWire CapturedProgram`
there in the pinned proof container.

Next bind a separately emitted Shen packet to the frozen values, check
binder and definition order mutations, and prove the producer correspondence.
JIT readback, primitive agreement, source translation, boot and architectural
execution remain open. The framing result is specific to this store.

### Live packet comparison

The independent kernel check for CaptureWire and CapturedProgram passed
with six closed reports. To extend that run after the first-save stage,
use the locked toolchain from the repository root with a fresh output
subdirectory named `live_packet` created by the runner.

```sh
python3 -B verification/add-image/live_capture.py --from "$out"
```

[The emitter](packet.shen) reads 37 installed definitions and takes 17
from the pinned kernel sources. Loading it after readback matters because
parsing it earlier shifted generated binder names. The [runner](live_capture.py)
checks the installed and initial JSON digests, renders the binary packet
as octets and requires Rocq to prove equality with the frozen encoding
and restoration of the linked Búri store. The corrected packet is 89,265
bytes with SHA-256 `9c4c70c2e91dcf7cdfef3c7d36e19b5ec022077e4ef4f4e4cac6b9438ae05b3a`.
The first emitter missed 86 integer tags. Rocq rejected its equality claim.

The comparison covers this measured output. The file-to-Rocq literal
conversion, installed-definition readback and primitive agreement remain
trust boundaries. General producer refinement remains open.

### Framing laws and hostile neighbors

[CaptureLaws.v](CaptureLaws.v) proves that every successful raw read
recovers exactly the consumed prefix and that every value satisfying
`fits` round-trips with any suffix at sufficient depth. The framed reader
accepts only canonical payloads and rejects a nonempty suffix for every
value fitting its depth bound. These are laws of the Rocq codec.

The two full-store controls swap the first two driver definitions or
change the first formal parameter of `dm.run`. Both decode successfully
to their changed trees. Both fail the fixed-store check. Development
compilation produced seven closed reports. For independent replay, copy
the compiled capture dependencies and this module into a fresh directory
under the proof root and run `sh join.sh CaptureLaws` with the same
pinned runner as above. Producer refinement remains open.

### Sequential stack save

The kernel replay of [CaptureLaws.v](CaptureLaws.v) passed with seven
closed reports. The next development result uses the shared-variable
sequent pattern in meta-spec's `prooflab/composition/calculi.shen`.
Run the producer from the checkout with the locked JIT.

```sh
"$FENRIR_SHEN_JIT/bin/shen-jit" eval -l verification/add-image/sequence.shen \
  -e '(save.derive [pair image args p [state r initial m]])' -e '(save.controls)'
```

[Shen](sequence.shen) derives both symbolic states. The controls reject
stale RAM, changed registers and a repeated low address. Image and
operand labels are schematic. The emitted term still needs a checked
binding to the concrete application.

[The Rocq proof](SailSequential.v) carries the physical post-state of
the first committed event into the second one. It derives a run of
`save_rest` using those word proofs and connects the resulting RAM plus
the site write to `updated`. The shifted-map example shows that starting
the second store with stale RAM preserves the caller while losing the
first word. All five printed results compiled closed. Replay after
`first_save` with its compiled dependencies, the three source modules
and the pinned `sail/join.sh` runner in a fresh proof directory.

```sh
sh join.sh SailSequential SailAlignmentCheck SailSize
```

This is conditional on `issued_pair`, including successful translations
returning the original register state. Establish that equality after
the guard write or thread the changed registers through the next step.
A universal execution theorem also needs to constrain every external
reply and exclude divergent paths.

### The first guard write changes the register file

[SailGuardDelta.v](SailGuardDelta.v) checks the actual default of
`InGuardedPage` in the constructed core. It is true and survives every
overflow prefix to the marked save. Clearing it changes the snapshot.
Repeating the clear is idempotent. [SailGuardHigh.v](SailGuardHigh.v)
re-establishes the translation profile and evaluates the high word's
parameter and guard prefix from that updated snapshot for every bounded
valid layout and overflowing pair.

These development results use the existing Sail assumptions, including
functional extensionality for register equality. For independent replay
use the compiled `save_parameters` dependencies and the pinned runner
with `sh join.sh SailGuardDelta SailGuardHigh`.

The prefix result leaves open whether later steps restore the guard.
Carry the actual post-state through the rest of translation and the RAM
event. Extend the sequential transfer judgment to take input and output
register files as well as RAM, retaining the old equal-state theorem as
a special case. The first write still needs to establish the precise
input state used by the high-word theorem. Boot reachability remains open.

### Passing the updated state to the second store

[SailPostState.v](SailPostState.v) allows translation to change the
register file. The actual continuation consumes that file. The second
store takes both the intermediate registers and the first store's RAM.
[SailGuardPair.v](SailGuardPair.v) specializes the relation to a cleared
guard on the constructed overflow path. For each issued descriptor it
requires successful, admissible low and high translations whose output
registers equal the cleared file. Under these premises it derives both
word transfers and a run of the save continuation with SP updated.
Development compilation reports four closed results and three using
existing Sail dependencies. Replay with the compiled save_parameters
modules, SailSequential.vo and the pinned runner using
`sh join.sh SailPostState SailGuardPair`.

Shen now also rejects a stale intermediate guard. Next establish the
two translation witnesses and prove that the RAM reply policy exhausts
the allowed executions. The conditional run alone leaves both open.

### Compiler checker replay · 13 December 2026

All three independent Rocq kernel runs passed for the overflow reporter
of Fenrir's checked-add example. The seven compiled source files matched
the checkout byte for byte at `435940b`.

| Replay | Closed reports | Reports with assumptions |
|---|---:|---:|
| Sequential save, alignment and size | 9 | 1 |
| Guard change and second lookup | 1 | 6 |
| Updated registers and RAM | 4 | 3 |

These counts come from the ordered `Print Assumptions` output. The
conditional save proof still needs both successful translations for the
same application execution.

See the [compiler checker workplan](WORKPLAN.md) for the next derivation,
execution dependencies and full theorem acceptance criteria.

### Conditional save rediscovery

Replayed prooflab/composition and prooflab/logic-search at meta-spec
71724cb3 using the locked JIT. The shared sequent variables and backward
relation queries now drive [derive.shen](derive.shen). THORN searches
for both step proofs and the final run premises with depth 30 and a
15-second deadline. The human supplies the goal, field rules, conjunction
and existential skeleton, and correspondence between rule IDs and Rocq
lemmas. Image, arguments, mapping and descriptor are fixed parameters of
this instance. Cross-image substitution remains untested.

From the repo root with the retained proof workspace and locked JIT root:

```sh
d=build/add-image/build/final
python3 -B verification/add-image/check_derivation.py "$FENRIR_SHEN_JIT" \
  "$d/pair/ShenOSKernel-43.7" "$d/derive_pair_test"
```

[Trace](pair_trace.json) and [producer receipt](pair_evidence.json)
cover generation only. The checker compares against the reference statement
and rejects seven structural mutations. Rocq compiled DerivedPair.v with
SailGuardPair.vo excluded from its proof directory. Assumption audit lists
ClassicalDedekindReals.sig_forall_dec. Substituting T1 for T2 was rejected
at the required high-word translation from the cleared state. Independent
kernel replay pending. The Python renderer is unverified.

| Obligation | Status | Next evidence |
|---|---|---|
| Conditional derived_pair | Rocq compiled | Independent replay |
| Translation search without witnesses | UNKNOWN | Prove both open leaves in the diagnostic trace |
| Diagnostic open leaves | OPEN | Low from initial, high from cleared, both finish cleared |
| Application theorem | OPEN | All permitted executions through both exits |

### Descriptor and address premises

[PlainSave](PlainSave.v) carries plain_gpr through the actual decoded
save for stack_ready and aligned input. This establishes tagaccess and
a32lsmd are false for the selected descriptor. [TagIdentity](TagIdentity.v)
shows both tag updates preserve each sample address for any x and y.
processed_size transports the size test across those updates. Both files
compiled. The tag lemmas are closed. decoded_plain uses sig_not_dec,
sig_forall_dec and dependent functional extensionality.

Run the combined incremental check once per fresh retained proof workspace:

```sh
python3 -B verification/add-image/replay_derivation.py build/add-image/build/final
```

It rejects the swapped translation, recompiles the three modules, invokes
coqchk and writes derived_replay/receipt.json on success. This command
requires the existing post_state, sequential and pair inputs. It leaves
the clean independent rebuild gate OPEN.

| Obligation | Status | Next evidence |
|---|---|---|
| Decoded descriptor and tag identity | Compiled, kernel replay pending | Use in S1DisabledOutput with actual walk parameters |
| Both translations | OPEN | Establish attributes, fault result, admissibility and final state |

### Returning from FullTranslate

[CheckedOutput](CheckedOutput.v) follows the actual S1DisabledOutput
tree through attribute selection, size, alignment, descriptor construction
and MECID. [FullAddressProof](FullAddressProof.v) composes the stages
through FullTranslate. The result for walk_ready inputs is a return tree
with no fault, the original virtual address and its low 56 bits as physical
address. The stage records exactly the guard update and the cleared file.
The Resolve constructor requires an inhabited choice and a proof for each
permitted answer. This is a property of that stage only.

| Obligation | Status | Next evidence |
|---|---|---|
| checked_prefix and full_address | Rocq compiled with sig_forall_dec | Replay with TagIdentity and SailAlignmentCheck |
| walk_ready for both sample words | OPEN | Instantiate parameters from the overflow prefix |
| TranslateAddress | OPEN | Compose the remaining checks and prove mapping and ordinary_ram |

### Two sample walks and independent replay

All four pending incremental kernel checks exited successfully. The
[combined records](walk_evidence.json) retain hashes and assumption audits
for the three-module replay (567.6 seconds including compilation and the
wrong-translation control) and the four-module walk replay. The separate
DerivedPair and PlainSave checks also passed. [SampleWalks](SampleWalks.v)
provides walk_ready for every overflow pair at sample_layout, for each
plain store descriptor and every state satisfying the candidate prefix.
sample_full applies FullTranslate at both addresses with the second lookup
starting from the first cleared file. The replays used retained dependencies.

| Obligation | Status | Next evidence |
|---|---|---|
| Conditional derived_pair, descriptor selection, tag identity | Kernel replay passed | Supply concrete translations |
| sample_walks and sample_full | Kernel replay passed | Prove outer translation checks and backing |
| Source to observation | OPEN | Both branches and launch contract |

### Using the generated save proof in the reporter

[TranslateChecked](TranslateChecked.v) lifts the inner result through
TranslateAddress conditional on a clean result of the model's remaining
CheckDebug computation. [CheckedWitness](CheckedWitness.v) proves both
sample mappings using covers_self and extracts a successful execution
whose result satisfies admissible. Direct computation of the quantified
mapping obligations timed out at 120 seconds. Factoring the range argument
out gave a closed sample_identity proof.

[SamplePair](SamplePair.v) uses the generated derived_pair directly.
For all overflowing signed inputs, the sample layout and identity mapping,
it constructs both translation witnesses given clean_checks for the two
addresses. It preserves the requirement for plain_gpr, which is proved
separately at decode. The two clean checks both run in the cleared state
by clear_twice. The proof of sexec establishes existence only.

| Obligation | Status | Next evidence |
|---|---|---|
| sample_identity | Rocq closed | Kernel replay |
| sample_translations and sample_pair | Conditional, compiled with sig_not_dec, sig_forall_dec and dependent functional extensionality | Derive clean_checks from the constructed state |
| Replay | Pending | Run replay_derivation.py as above with guard_change retained, read pair_witness_replay/receipt.json |
| Full theorem | OPEN | All permitted replies, launch, runtime and source composition |

### Teach the raccoons mathematics · first shared premise

meta-spec 8006b9c supplied the [Shen Prolog search](implicants/cubes.shen).
The hand-transcribed Boolean predicate is motivated by the branch in the
executable model. Shen enumerated 27 partial assignments and found two
sufficient alternatives. Dropping each fixed literal has a retained
[counterexample](clean_cover.json). The Python verifier reconstructed the
eight-row table. This is finite discovery with human-selected variables
and a human-written bridge to the model.

[CleanCover](CleanCover.v) proves the equivalence with no Rocq assumptions.
[HOL Light](hol_cover.txt) independently proved the same Boolean identity
without hypotheses and rejected deleting one disjunct. The renderers and
correspondence between kernels are unverified. HOL covers this identity
only. [CleanModel](CleanModel.v) applies it to the actual executable
computation for **any** address, then to both reporter writes. profile_pair
still requires the shared clean_profile. Its audited dependencies include
sig_not_dec, sig_forall_dec and dependent functional extensionality.

From the repository root, use the locked JIT and an empty output directory.
The HOL command downloads the pinned Debian ARM64 package set when absent,
checks its hashes and runs the proof offline.

```sh
mkdir -p build/cover
SHEN_JIT="$FENRIR_SHEN_JIT/bin/shen-jit" python3 -B verification/add-image/clean_search.py build/cover
cmp build/cover/CleanCover.v verification/add-image/CleanCover.v
cmp build/cover/clean_cover.json verification/add-image/clean_cover.json
sh verification/add-image/hol_cover.sh build/hol
```

The incremental replay command above now generates the cover in
clean_pair_replay. [Obligations](clean_obligations.json) track the next gates.

| Obligation | Evidence | Next gate |
|---|---|---|
| Boolean equivalence | Rocq compiled, HOL Light checked | Independent Rocq replay |
| profile_pair | Conditional, compiled | Derive clean_profile at the reached state |
| Discovery transfer | Finite proposal checked | Measure reuse on held-out obligations and ordinary caching |
| Full theorem | OPEN | Preserve all previous acceptance gates |

### Use the initialized state

The [nine-module replay](pair_replay.json) passed in 768.87 seconds.
This includes SamplePair with the two clean checks as hypotheses.

A proposed derivation using core directly failed at start, which sets a
different status. [RunningFields](RunningFields.v) proves the initialized
fields and that the executable Halted query returns false. [RunningCheck](RunningCheck.v)
and [RunningProfile](RunningProfile.v) use the first Shen-discovered
alternative. The proof covers either value of the first Boolean input.
It uses sig_forall_dec. This removes a need to predict that input.

| Obligation | Evidence | Next gate |
|---|---|---|
| Initialized fields to clean_profile | Compiled | Prove field preservation along overflow_prefix |
| Running launch | OPEN | Establish that the loader reaches the constructed state |

### One decoded save from the candidate prefix

[ReachedPair](ReachedPair.v) preserves the initialized fields across the
overflow prefix and uses the discovered cover. [DecodedPair](DecodedPair.v)
uses decoded_plain and stage_run to derive execution of the fetched save
instruction. Neither clean_checks nor descriptor selection is a hypothesis
of decoded_sample. The proof quantifies over both signed operands and
initial RAM, assumes overflow and fixes sample_layout and identity mapping.
It gives a successful run from reset and a separate linked_steps property
for each plain descriptor. These statements do not establish a unique trace
or unconditional execution from the loader.

| Obligation | Evidence | Next gate |
|---|---|---|
| reached_profile, reached_pair, decoded_sample | Compiled with sig_not_dec, sig_forall_dec and dependent functional extensionality | Combined incremental replay pending in clean_pair_replay |
| Every permitted reporter execution | OPEN | Relate the same chosen writes to every allowed reply and the reporter continuation |
| Launch and final result | OPEN | Link source, initialization and both exits |

### The raccoons keep their receipts

The independent incremental replay of CleanCover and CleanModel passed.
[TotalEffects](TotalEffects.v) defines a finite execution tree indexed by
the final registers, RAM, result and ordered effects. Each legal choice
must have an answer and every legal answer must satisfy the same contract.
The ordinary RAM policy accepts successful replies only. The theorem
does not infer that the platform always supplies such a reply.

[TotalWord](TotalWord.v) and [TotalPair](TotalPair.v) compose the
translation and write proofs. [TotalSample](TotalSample.v) applies them
to every descriptor selected by the decoder for the sample overflow
path. The trace after selection contains two guard assignments, each
followed by its own word write, then the stack pointer update.
[TraceBytes](TraceBytes.v) proves that replaying the trace determines
the output memory. Changing any byte outside the trace contradicts total.
[ReporterFrame](ReporterFrame.v) specializes this result to the save.

| Result | Evidence | Next gate |
|---|---|---|
| total_frame and reject_changed_byte | Rocq compiled, no assumptions | Kernel replay |
| all_sample and reporter_frame | Rocq compiled with sig_not_dec, sig_forall_dec and dependent functional extensionality | Run replay_derivation.py with fresh reporter_frame_replay output |
| Application | OPEN | Establish the RAM reply contract at launch, compose the subsequent instructions and both observable exits |

This covers the modeled writes and register assignments of the save.
The subsequent reporter operations and the full source theorem remain open.

### From the saved state to the location helper

[SaveToSite](SaveToSite.v) starts materialization from pc_next of the
actual final register state in accounted. Every materialization reaches
the expected message, slot, link and stack pointer. The modeled site
write on the resulting RAM is exactly an eight-byte store of Image.message
at Image.slot. The equality describes write_site. Execution of the store
itself and printing the location remain OPEN.

| Result | Evidence | Next gate |
|---|---|---|
| sample_to_site | Compiled with sig_not_dec, sig_forall_dec and dependent functional extensionality | Kernel replay and actual site store |
| Meta-spec permutation experiment | 58306a0, Permuted.v independently checked | Persistent-JIT comparison and unseen applications |

### Decode the location write

[SiteWalk](SiteWalk.v) uses word_unsigned to identify the location slot
and verifies its size, tag and backing conditions. [SiteWrite](SiteWrite.v)
reuses total_word on the reporter's third write. [SiteDecode](SiteDecode.v)
derives the stronger descriptor facts from the actual decoder and connects
them to site_rest under ready_at. Every permitted successful RAM reply
must yield the same bytes.

| Result | Evidence | Next gate |
|---|---|---|
| slot_facts | Compiled closed | Replay |
| store_location | Compiled with sig_not_dec, sig_forall_dec and dependent functional extensionality | Prove ready_at on the materialized state |
| Reporter output | OPEN | Continue through return, reload and runtime |

### Through the location store

[SiteReady](SiteReady.v) derives and reuses preservation lemmas for
individual register updates. The first monolithic trial exceeded 120
seconds. [SiteExecution](SiteExecution.v) applies the resulting state
facts to every materialized target and threads the bytes from the save
through the decoded location store. This reaches the message pointer
write under the existing RAM policy. Printing the diagnostic remains open.

One trial reported three local preservation lemmas as axioms. Discard
that result. Recompilation of all five site modules in order in a new
directory using the retained dependencies removed those assumptions.
The [assumption gate](assumption_check.py) now requires the reviewed
[statement list and exact assumption blocks](assumptions.json) before
writing a replay receipt. Review any formatting changes after toolchain
upgrades. The gate supplements kernel replay.

| Result | Evidence | Next gate |
|---|---|---|
| Sixteen modules through DecodedPair | [Incremental replay](decoded_replay.json) passed in 882.65 seconds | Clean rebuild |
| TotalEffects through TotalSample and TraceBytes | Incremental kernel replay passed | Launch justification |
| sample_site_execution | [32-module replay](load_entry_replay.json) passed after generalization | Clean rebuild |
| Assumption gate | Proof source identity, declaration list and assumption blocks checked | Maintain reviewed policy for additions |

After running replay_derivation.py, exercise the controls from the root
with `python3 -B verification/add-image/test_assumptions.py build/add-image/build/final/reporter_frame_replay`.

## The sandwich comes back

The [ownership experiment](../ownership/README.md) reused the Boolean
cover search on a second problem. Five closed results passed kernel replay
for the finite join and a two-location move. The emitter correspondence
remains open.

For checked addition, the shared operation parameter in
[FullAddressProof](FullAddressProof.v) allows the same translation proof
to serve a save and a reload. [ReadWord](ReadWord.v) checks both sample
addresses. [ReloadPair](ReloadPair.v) composes the reads using the state
left by the first and restores three registers in order.
[DecodedReload](DecodedReload.v) instantiates both reads using exactly the
bytes left by the location store. [ReporterReturn](ReporterReturn.v)
establishes the existing exit_state postcondition for every related final
fragment and proves the fragment has a result. This is the return to the
caller inside the image. The process has yet to print or exit.

| Evidence | Checked scope | Remaining work |
|---|---|---|
| HelperReturn, HelperBytes, ReadStep, PlainLoad | [Ordered replay](load_entry_replay.json) passed through PlainLoad in 954.42 seconds | Clean rebuild |
| ReadWord through ReporterReturn | Six-module incremental kernel replay passed with matching dependencies | Clean rebuild |
| 45 module audits | Four mutations per module including stale source | Replay all dependencies from retained inputs |

Next connect the message pointer and stored location to the diagnostic
writer. Account for each fetch and cycle transition at the boundaries
between fragments. Derive successful replies from launch and the loaded
memory. Preserve the counterexample for unrestricted layouts.

## Follow the bytes

[ReporterOutput](ReporterOutput.v) uses the returned PC and error flag,
reads the pointer from the updated location cell, and computes the two
buffers from the RAM left by the reporter. [DiagnosticBytes](DiagnosticBytes.v)
requires initial agreement on just the two string ranges and proves their
preservation. The ELF byte map witnesses that premise. The 128-byte scan
budget suffices for this exact site, including its terminator.

[DiagnosticPolicy](DiagnosticPolicy.v) rules out successful summary
results for a missing terminator or short write and rules out the required
observation for a wrong location. The summary checks both write counts
after scanning. It gives no account of partial output on failure. The
wrapper calls the prefix writer before the scan. Prove the actual order
and effects starting at wrapper index 20, through 35–45, then 46–48.
The full-write contract and initialized RAM still need launch evidence.
The three output modules passed incremental kernel replay with the same
retained proof dependencies as the reporter return.

## Which way to the printer?

For example, adding one to the maximum signed integer must take the
overflow branch. [WrapperEntry](WrapperEntry.v) covers every overflowing
signed pair in the sample layout. [CallerReady](CallerReady.v) recovers
the conditions needed at the caller. [WrapperSelect](WrapperSelect.v)
checks the actual instruction at wrapper index 20. [AfterReport](AfterReport.v)
proves the branch has a result and each related result reaches the fetch at
index 35 with the restored stack. No host write premise enters this theorem.

The four modules compiled. The assumption gate accepted all 45 modules
and rejected 180 mutations. Its additional Unicode format records the
same three reviewed assumptions. Independent branch replay passed with all 180 inherited objects matched.
Next prove that indices 35 and 36 prepare the 15-byte prefix for the call
at 37. Then follow the location scan, second write, and process exit.

## The first fifteen bytes

[PrefixWords](PrefixWords.v) proves the instruction encodings against
the existing wrapper, then decodes them with the pinned model.
[PrefixSteps](PrefixSteps.v) and [PrefixCall](PrefixCall.v) give the
register updates and characterize all related paths from index 35 to
the first console call. [PrefixOutput](PrefixOutput.v) proves that the
length is 15 and the indicated post-reporter bytes equal the complete
overflow prefix. The stack and link back to index 38 are preserved as
specified. No host result is assumed. The initial ELF string agreement
and ordinary RAM policy still need a launch proof.

A development trial reduced the wrapper list inside each decode.
Checking the word equality separately also compiled and kept the
instruction identity explicit. Retain this latter proof. The trials
overlapped on one host and do not establish a performance improvement.
All 49 module audits passed. Independent prefix replay passed with all 184 inherited objects matched.

## One request, still waiting for an answer

[ConsoleWords](ConsoleWords.v) verifies the console instructions against
the immutable image. [ConsoleMoves](ConsoleMoves.v) preserves arbitrary
buffer and length arguments through the register moves. [ConsoleJump](ConsoleJump.v)
and [ConsoleRoute](ConsoleRoute.v) connect these operations to the write
routine. [WriteNumber](WriteNumber.v) checks its first two words and
executes the first. [WriteRequest](WriteRequest.v) derives the descriptor,
arguments, continuation, preserved frame and fetch at the host boundary.

[PrefixRequest](PrefixRequest.v) connects that reusable result to the
reporter's updated RAM. The bytes requested on descriptor 1 are exactly
the 15-byte prefix. No write result or console output is assumed here.
The proof stops before the host transition. Next specify the return
count and preserved state, then follow the continuation to index 38.
Check short writes separately from successful writes.

Compilation and 56 module audits passed, including 224 rejected audit
mutations. Independent request replay passed. The ordered replay now
allows one hour for the larger proof set. No proof or audit is skipped.

## How many bytes did the host accept?

[HostReply](HostReply.v) makes the console contract explicit. A negative
result emits nothing. A short write of a nonempty buffer cannot deliver
the whole buffer. Under the existing full-write assumption, a request
of at most 64 bytes has a reply and every reply preserves RAM and
delivers exactly the requested bytes. The host implementation and
the wrapper's subsequent return still require separate reasoning.

The assumption gate covers 57 modules and rejects 228 mutations.
Independent host reply replay passed.

## Back from the first console call

[ConsoleReturn](ConsoleReturn.v) checks the shared return instruction
for both continuations. [HostReturn](HostReturn.v) connects the signed
reply to the resumed registers. [PrefixDelivered](PrefixDelivered.v)
proves that for every overflowing signed pair in the sample, each
reached first call has a successful continuation under the full-write
contract. Every such result delivers exactly `trap: Overflow\n`, preserves
RAM and the stack pointer, and fetches wrapper instruction 38.

Rocq compiled these lemmas. Independent replay passed with 196 inherited
objects matched. The 60 module
audits reject 240 mutations. Launch must still establish the initial
strings and RAM policy. Next use the saved location pointer to justify
the byte loop, then prove the second write and process exit.

## Finding the saved source location

[LocationPage](LocationPage.v) checks wrapper instruction 38 against the
image and proves its register effects. [LocateAfterPrefix](LocateAfterPrefix.v)
uses the first delivery theorem to show that a step exists and every
result fetches instruction 39 with the stack restored and R0 plus 88
equal to the reporter's slot. Reading the pointer from that slot remains
open. Rocq compiled both modules. The assumption gate verified 62 audits
and rejected 248 mutations. Independent replay passed with 199 inherited
objects matched.

The meta-spec growing cache experiment at c15d028b compared all 255
nonempty three-bit tables. Permutation grouping saved 176 searches,
but direct batched search was fastest cold and exact caching fastest
warm. Keep grouping optional until measured on compiler obligations.

## Reading the source pointer

[LocationRead](LocationRead.v) derives translation and readability for
the saved pointer slot. [LocationStage](LocationStage.v) selects a plain
load and [LocationFinish](LocationFinish.v) proves the ordered effects
through the update of R0. These lemmas require the slot to contain the
source pointer. Connect that premise to the reporter's store and check
the instruction against the pinned decoder. Compilation and 65 audits
passed with 260 mutations rejected. Independent replay passed with all
201 inherited objects matched.

## The pointer survives the first console call

[LocationWord](LocationWord.v) checks wrapper word 39. The model rejected
the store's tag 648 when used for this load. The decoded load has tag
630. [LocationDecode](LocationDecode.v) connects it to the read proof.
[LocationPath](LocationPath.v) obtains the slot contents from the earlier
reporter store and transports them across the first console reply.
The result depends on the delivery contract, including successful RAM.
Advancing to word 40 and executing the byte loop remain open.

Compilation and 68 module audits passed with 272 mutations rejected.
Independent replay passed with all 204 inherited objects matched.

## Start the counter and bound every scan

[ScanPath](ScanPath.v) derives entry from the first delivery using the
reporter store. [ScanEntry](ScanEntry.v) explicitly clears BranchTaken
before the pointer load, advances the PC after the read and composes with
[ScanStart](ScanStart.v). Word 40 is identical to the already checked
zeroing instruction in the addition body. The resulting state fetches
word 41 with R0 holding the source pointer and R1 zero.

[ScanTotal](ScanTotal.v) separates the termination argument from the
instruction proof. For each remaining byte the step relation must be
inhabited and every result must read that byte and either advance the
invariant or exit at zero. The resulting finite trace includes the zero.
A stuck relation and an extra iteration at the end are ruled out.
All four statements are closed under the global context. The concrete
step relation, its progress and branch behavior, and the exit register
values still require proof for words 41 through 43. The second write
must exclude the zero.

Compilation and 72 assumption audits passed with 288 mutations rejected.
Independent scan replay passed with 207 inherited objects matched. Earlier request and reply replays
passed with 188 and 195 inherited objects matched respectively.

## The three loop instructions

[ScanByteWord](ScanByteWord.v) checks the indexed byte read encoding.
[ScanWords](ScanWords.v) checks the increment and conditional branch.
[ScanIncrement](ScanIncrement.v) proves the register effects, fetch
and PC advance of word 42. For a natural index whose successor fits
in 64 bits, the resulting unsigned value is exactly that successor.
The arithmetic lemma is closed under the global context.

Rocq compiled these modules. All 75 audits passed with 300 rejected
mutations. Independent replay passed with 211 inherited objects matched. The byte read's memory
semantics and the two branch outcomes still require separate proofs.

## A single byte from the location string

[ScanReceive](ScanReceive.v) follows the model's one-byte read to
translation and shows how a successful translation reaches the physical
read under the explicit quiet-state conditions. It checks the event's
address, kind and reply continuation, including the external error path.
The previous eight-byte helper did not typecheck for the eight-bit
initial choice. Rocq checked the new choice lemma without assumptions.
Deriving translation success and the byte value at every index remains
open. All 76 module audits passed with 304 rejected mutations.
Independent replay passed with 214 inherited objects matched.

## Checking each branch and each byte reply

[ScanBranch](ScanBranch.v) checks both outcomes and the corresponding
register writes of word 43. [ScanDecision](ScanDecision.v) proves that
the 32-bit comparison agrees with testing the entire unsigned byte for
zero. The bound on the register matters because the comparison ignores
the upper 32 bits.

[ScanTranslate](ScanTranslate.v) generalizes the translation proof over
the access size under the existing walk and profile conditions.
[ScanReply](ScanReply.v) ties a successful physical read to its RAM
byte without imposing the eight-byte alignment used by the stack.
[ScanRead](ScanRead.v) composes those lemmas through the executable
single-byte read. This still needs address facts for every index,
the decoded instruction's register update and composition with the
increment and branch. The ordinary successful RAM contract remains.

Rocq compiled all five modules. The 81 audits rejected 324 mutations.
Independent replay is pending.

## The actual diagnostic in RAM

[ScanIndex](ScanIndex.v) checks every address from the start of the
linked source string through its terminator. [ScanValues](ScanValues.v)
derives the translation premises and expected read for each index.
[ScanInputs](ScanInputs.v) supplies the required string agreement from
the reporter's earlier writes and the first console reply. This covers
overflowing signed pairs under the same initial string agreement,
successful RAM and full-write conditions as the delivery proof.

[ScanOffset](ScanOffset.v) proves that the executable offset calculation
returns the counter unchanged. [ScanStage](ScanStage.v) identifies the
indexed instruction's continuation. Next connect the computed address
to the index theorem, finish the byte register write and prove the
invariant for both outcomes of word 43. These stages do not yet show
that the loop completes.

All five modules compiled. The assumption gate verified 86 modules
and rejected 344 mutations. Independent replay is pending.

## From registers to the chosen byte

[ScanDecode](ScanDecode.v) proves the pointer plus register offset equals
the address at the mathematical index. This equality is closed under the
global context. Given the entry register facts and scan inputs, each
descriptor selected by the decoded instruction reaches the corresponding
single-byte read. The theorem retains the continuation that writes the
register. Executing it and composing with words 42 and 43 remain open.

Rocq compiled the module. The 87 audits rejected 348 mutations.
Independent replay is pending.

## From a byte reply to the comparison register

[ScanFinish](ScanFinish.v) proves that all successful replies at the
selected byte reach the R2 update. [ScanRun](ScanRun.v) defines the
allowed executions using Sail choices and the physical RAM byte.
Every execution projects to the pinned model. [ScanResult](ScanResult.v)
proves an equivalence between that relation and the computed final state.
The reverse direction establishes existence. Zero extension preserves
the byte value. The ordinary RAM premise remains explicit.

Compilation and 90 audits passed with 360 mutations rejected.
Independent replay is pending.

## Termination of the compiled source-location scan

[ScanFetch](ScanFetch.v) includes fetch, branch reset and PC advance.
[ScanFields](ScanFields.v) proves register preservation and that the
terminating zero occurs only at the final index. [ScanIteration](ScanIteration.v)
builds each iteration from the actual read, increment and branch.
[ScanLoop](ScanLoop.v) discharges the one-iteration premise of
[ScanTotal](ScanTotal.v) for that relation. From the entry invariant and
the preserved diagnostic bytes, every permitted path progresses and
reads the exact 47-byte sequence, including the final zero. This result
uses the successful ordinary RAM policy. It does not cover launch.

[ScanTrace](ScanTrace.v) gives existence and trace uniqueness for a
completed run. [ScanTrim](ScanTrim.v) and [ScanLength](ScanLength.v)
check the instruction that changes the exit count of 47 to the payload
length of 46. The next fetch is word 45. The second write and process
exit remain open.

[ScanComplete](ScanComplete.v) composes the loop and length proofs with
the entry stages. Under the sample delivery contract, use
`sample_scan_entry` to supply `scan_inputs` and `enter_scan` to
`scan_from_entry`. The resulting `counted_scan` has a completed execution
and every completed trace reaches the same payload length. Compilation
and 98 audits passed with 392 mutations rejected. Independent kernel
replay of these eight modules is pending.

### The raccoons print the location

[SiteConsole](SiteConsole.v) checks the compiled call at word 45.
[SiteDelivery](SiteDelivery.v) takes the length from the completed scan,
identifies the requested bytes in the same RAM and proves that a full
write resumes at word 46. [SiteOutput](SiteOutput.v) ties both calls to
the overflow path. The first reply supplies the 15-byte prefix and the
second supplies the 46-byte source location. The zero byte ends the scan
and stays out of the output.

This theorem starts from the sample layout for overflowing I64 operands.
It requires the initial strings and the full-write host contract.
[OverflowStatus](OverflowStatus.v) separately proves that the resumed
wrapper sets the return value to one and reaches word 47. We still need
the saved return address, the return to the runtime and an observed
process exit. Launch, host behavior and the successful addition path
remain separate obligations.

Rocq compiled all four modules. The assumption checks covered 102 modules
and rejected 408 mutations. Independent replay of these four is pending.

### Where did the wrapper leave its return address?

[CallerBytes](CallerBytes.v) proves a general range lemma for little-endian
loads. Applying it to the reporter frame shows that all eight saved bytes
survive the reporter in the sample layout. [CallerWord](CallerWord.v)
decodes word 47 and identifies word 48 with the existing return instruction.
[CallerDecode](CallerDecode.v) combines the stack check, read and register
updates under the ready-state, stack and ordinary RAM premises. The loaded
link is arbitrary. We must still derive its value from entry, carry it
through both host replies and follow word 48 to the runtime.

The scan input, stage, decoder and byte result replays passed. Rocq compiled
the six caller modules. All 108 assumption audits passed and 432 mutations
were rejected. Independent replay of the caller modules is pending.

### Retained replay inventory

From the Fenrir root with sibling meta-spec at f37ae675, the following
check covered 32 current sources and 1,593 inherited object copies.
It assumes an already checked octet base. The stage inventories do not
establish that compilation or kernel checking succeeded.

```sh
d=build/add-image/build/final
python3 -B ../meta-spec/prooflab/incremental/replay_chain.py "$d/octet_replay" verification/add-image \
 "$d/byte_replay=ScanBranch,ScanDecision,ScanRead,ScanReply,ScanTranslate" \
 "$d/index_replay=ScanIndex,ScanInputs,ScanOffset,ScanStage,ScanValues" \
 "$d/decode_replay=ScanDecode" "$d/run_replay=ScanFinish,ScanResult,ScanRun" \
 "$d/termination_replay=ScanComplete,ScanFetch,ScanFields,ScanIteration,ScanLength,ScanLoop,ScanTrace,ScanTrim" \
 "$d/site_replay=OverflowStatus,SiteConsole,SiteDelivery,SiteOutput" \
 "$d/caller_replay=CallerWord,CallerStage,CallerRead,CallerFinish,CallerBytes,CallerDecode"
```

### Back to the runtime

[RuntimeReturn](RuntimeReturn.v) checks the actual return instruction.
[RuntimeStatus](RuntimeStatus.v) proves that under the sample delivery
contract and saved runtime link, the continuation of the second write
returns to 0x1000f0 with status one and the original stack pointer
0x140000. The reload still uses the ordinary memory model. Rocq compiled
both modules. The 110 assumption audits rejected 440 mutations. Kernel
replay is pending.

Next, connect the saved link to wrapper entry and both output replies.
[Exit](Exit.v) uses a separate register model with a quiet logging premise.
The handoff does not establish that premise or prove the process exited.

### One execution through both diagnostic calls

[OutputReturn](OutputReturn.v) threads the preserved stack bytes through
the first reply, the complete scan and the second reply. Under the
initial saved link, strings, successful ordinary memory and full writes,
the sample overflow path returns one to the runtime. [EntryWord](EntryWord.v)
decodes the instruction that should have saved the link. Its execution
and the intervening input parsing still need a proof.

The iteration, length, site delivery, status, caller reload and runtime
return replays passed. Adding runtime_replay=RuntimeReturn,RuntimeStatus
to the inventory above checked 34 sources and 1,840 inherited objects.
The 112 module audits rejected 448 mutations. Independent replay of the
two new modules is pending.

### From the runtime call to the input parser

[EntryParser](EntryParser.v) starts at the linked runtime call with a
ready register profile, A64 encoding, sample stack and information pointer.
It checks the call, derives the link, proves the wrapper saves that link
in ordinary RAM and reaches word 1 with the information pointer intact.
[EntryBuffer](EntryBuffer.v) preserves the 129 request bytes and proves the
abstract parser still returns both signed operands. The downstream overflow
proof now accepts this post-save RAM without an extra saved-link premise.
[EntryControls](EntryControls.v) checks a wrong value, an adjacent write
and a missing save on blank memory.

The two segments share a memory value. Proving that wrapper words 1 to
19 actually connect them remains open. Begin with the information block
load, then prove the two 64-bit loops, terminator test and call. Establish
a relation on the registers the callee reads, since the parser can leave
different scratch values from the candidate state. Startup before the
call and exit after return remain open.

Rocq compiled nine modules. The 121 module audits rejected 484 mutations.
Independent replay is pending.

### How much room is left in the parser accumulator?

[ParserGap](ParserGap.v) proves a stronger result than agreement on
encoded operand pairs. For every finite list of bytes, Request.registers
and Request.parse agree on rejection and on both operands in the specified
register order. This covers the two executable parser models. Connecting
the compiled instructions to read_loop remains open.

With the locked Shen/JIT 0.16 exported as SHEN_JIT, replay the discovery
from the Fenrir root with sibling meta-spec at 9c62bbdc.

```sh
python3 -B verification/add-image/discover_gap.py
```

We chose the gap between the partial value and its exclusive bound as
the feature. Shen tested 125 affine rules on six observations. Exactly
one fit, twice the old gap minus the next bit. It matched 1,016 held-out
observations. The independently written induction uses that recurrence
to discharge the accumulator bound. Changing the multiplier to one
failed at positivity. Rocq also checked explicit counterexamples to
dropping the byte and width premises. No speedup claim follows.

Standalone coqchk replay of ParserGap passed. All six results are closed
under the global context. The 122 module audits rejected 488 mutations.
The broader entry and output replays remain separate.

### Reading the input pointer

[InputPath](InputPath.v) composes the runtime call and save with the
load from the information block. Under the sample profile, ordinary RAM
and initial pointer premise, execution reaches the fetch of wrapper word
2 with R2 pointing to the command buffer and the stack at the saved link.
[InputRead](InputRead.v) shows why the stack write leaves that pointer
intact. Startup must still establish the pointer and input contents.
Words 2 to 19 still need architectural proofs.

The 129 module audits rejected 516 mutations. The inventory covering
the two additional stages outcome_replay and entry_replay checked 45
sources and 2,340 inherited object copies. Independent kernel replay of
the seven input modules passed.

### Two operands, 64 digits apiece

[CounterPath](CounterPath.v) follows the input load through wrapper words
2 to 6 and fetches word 7 with the operand count at two, the digit count
at 64, both values zero and the original command pointer. The same proof
for words 4 to 6 copies any previous operand to R1 while resetting R0 and
R3. The second pass still needs to arrive at word 4 with the correct
pointer, prior value and remaining count.

[Segment](Segment.v) and [SegmentBind](SegmentBind.v) are exact copies
from meta-spec 1eeab690. They require progress along every branch, including
those a check of completed runs would miss. The 137 module audits rejected
548 mutations. Kernel replay of the counter modules passed.

Next prove a single iteration of words 7 to 14 using the byte read,
ASCII check, shift and counter semantics. Lift it through 64 iterations
and then both operands. Relate the resulting registers to ParserGap and
justify the final terminator test and call.

The independent output-return and entry-word replay passed. The separate
[ownership replay](../ownership/README.md) checked the same segment
theorems on arbitrary finite sequences of two-location moves. All 17
results passed kernel checking and three corrupted models failed.

### Reading one digit

[DigitBounds](DigitBounds.v) proves that every encoded request has 128
ASCII digits and a zero terminator. [DigitFields](DigitFields.v) connects
the compiled load at wrapper word 7 to the expected digit at any index
below 128. Under the request buffer, cursor, sample profile and ordinary
memory assumptions, the instruction preserves both counters, the pointer
and both operand registers. The first load follows from the counter setup
and reaches word 8. The rest of the iteration still needs a proof.

The entry replay passed. Rocq compiled the nine digit modules and all
146 assumption audits passed with 584 rejected mutations. Independent
kernel replay of the digit modules passed. The input, counter and digit
jobs each exited successfully after coqchk. All 25 directly compiled
sources matched the checkout, including ParserGap. These incremental
runs reuse earlier objects. A clean full replay remains open.

### Can Shen select enough examples to rediscover the parser bound?

Run `python3 -B verification/add-image/discover_gap.py` with the locked
SHEN_JIT 0.16 and sibling meta-spec. Compare exhaustive fitting on six
prefix observations against starting with none and retaining the first
counterexample to each surviving candidate. Each search has 125 forms
and a 15 second timeout. Shen selected (1,0,2), (1,1,1), (2,0,4).
Exhaustive refitting on those three alone and on all six gave the same
unique rule, twice the gap minus the digit. All 1,016 held-out cases
agreed. The independently replayed ParserGap definition matches.
Keep this for explaining candidate elimination. The grammar and feature
choice remain manual, and this experiment establishes no speedup or
proof of the remaining compiled loop instructions.

### From an ASCII digit to a bit

[Unbias](Unbias.v) decodes wrapper word 8. [BitStep](BitStep.v) checks
both valid input bytes and the permitted register writes. [BitFields](BitFields.v)
proves progress for every allowed result through fetch of word 9 and
composes the first conversion with counter setup and the byte load.
The request buffer and command readiness remain premises. Rocq compiled
the three modules. All 149 assumption audits passed and rejected 596
mutations. Independent incremental kernel replay is pending. Next prove
the comparison and show that valid bits continue into accumulation.

### Valid bit comparison

[BitTest](BitTest.v) decodes words 9 and 10. [BitFlags](BitFlags.v)
proves the comparison result for arbitrary R4 and checks the ordered
writes to SEE and four PSTATE fields. [BitDecision](BitDecision.v)
derives the two allowed carry and zero flag pairs for binary inputs.
[BitBranch](BitBranch.v) proves fallthrough for those pairs under
user_branch, including its profiling premise. These are separate
instruction proofs. Fetch, PC advancement and preservation of the
profile between them still need composition before claiming word 11.
Rocq compiled all four. The 153 module audits rejected 612 mutations.
Independent incremental replay is pending.

### Reaching the accumulator

[ReadyFlags](ReadyFlags.v) shows arbitrary arithmetic flag updates
preserve the parser profile. [CompareRoute](CompareRoute.v) uses this
to justify both steps of the comparison and branch. [ToAccumulator](ToAccumulator.v)
proves progress through fetch of word 11 for either bit and composes
the first iteration from command readiness and request buffer.
[AppendStep](AppendStep.v) separately checks the accumulator instruction
and its permitted writes. All 158 audits passed with 632 rejected
mutations. Incremental kernel replay is pending.

### Shen's recurrence at the compiled accumulation step

[AppendMath](AppendMath.v) connects the decoded word 11 update to
ParserGap.gap_step. For any prefix of k bits with 0 ≤ k < 64, the
shift fits in 64 bits. Appending bit b gives 2a+b and the distance
to the new exclusive bound is twice the old distance minus b.
[AppendFields](AppendFields.v) proves progress through fetch of word 12
and preserves the previous operand, cursor, counters and profile.
This discharges one iteration's arithmetic under its input invariant.
Establishing that invariant on every visit still requires the cursor
update, counter decrement, loop branches and induction.
All 160 audits passed with 640 rejected mutations. Independent incremental replay is pending.

### One digit from memory through cursor advancement

[CursorStep](CursorStep.v) proves the decoded increment reaches offset
i+1 whenever i is below 128, including the transition to the terminator.
[CursorFields](CursorFields.v) preserves the accumulator result and
[DigitPath](DigitPath.v) composes words 7 through 12 with progress
for every allowed choice. For either operand, the input byte at i
determines the new prefix and its gap. The previous operand and both
counters survive through fetch of word 13. This is conditional on the
request buffer, profile and prefix bound. Loop control and induction
are still open. All 163 assumption audits passed with 652 rejected
mutations. Independent incremental replay is pending.

### The two loop counters

The comparison replay passed and all four directly replayed sources
matched the checkout. [CountWords](CountWords.v) and [CountStep](CountStep.v)
decode the two decrements and check the ordered writes for R3 and R6.
[CountMath](CountMath.v) proves the predecessor and zero test for every
positive 64-bit value using the executable arithmetic. The finite case
analysis covers just the four one-bit flags. [CountResult](CountResult.v)
connects those facts to both decoded instructions. The proof still needs
the linked fetches, both conditional branches and loop induction.
All 167 assumption audits passed with 668 rejected mutations.
Independent replay of the decrement modules is pending.

### Countdown induction and linked decrements

The digit conversion replay passed with all three directly checked
sources matching the checkout. [CountLink](CountLink.v) connects
both counter instructions to fetch and PC advancement and proves
preservation of readiness and counter results. [RepeatWords](RepeatWords.v)
decodes both loop branches. [Countdown](Countdown.v) matches meta-spec
d2f28140 byte for byte. Its standalone kernel replay passed in meta-spec,
including the negative result for a stuck final pass. Application to
the actual parser requires the branch semantics and the loop invariant.
The 170 assumption audits rejected 680 mutations. Independent incremental
replay of these three modules in Fenrir is pending.

### Preserving the unread suffix

[ParserSuffix](ParserSuffix.v) states that consuming the unread input
from the current prefix still yields the original operand and tail.
It proves initialization at offsets 0 and 64, one-step preservation and
the exact result at zero remaining digits. [ParserInvariant](ParserInvariant.v)
relates this statement to the cursor, counters, accumulator and PC.
[PrefixPass](PrefixPass.v) checks every permitted path through words
7–13 from that invariant, deriving the next prefix state and zero flag
before the branch. The branch and countdown induction remain separate.
All 173 audits passed with 692 mutations rejected. Independent incremental
replay of these modules is pending.

### Both loop branches

[RepeatStep](RepeatStep.v) checks the ordered writes and execution of
both conditional branches. [RepeatLink](RepeatLink.v) ties the result
to the linked addresses and PC advancement. [OuterCount](OuterCount.v)
preserves the parsed operand while decrementing the pair count.
All 176 audits passed with 704 rejected mutations. Independent kernel
replay is pending.

### Induction over an entire operand

[PassLoop](PassLoop.v) uses the concrete branch to reestablish the
invariant or exit. [ReadOperand](ReadOperand.v) applies meta-spec's
countdown theorem for 64 passes, including progress for every allowed
choice. It requires the starting parser state, the request buffer and
the suffix equation. [PairBranch](PairBranch.v) checks the outer
decision separately. The decrement kernel replay passed with all
four direct sources matching. The 179 audits rejected 716 mutations.
Independent replay of the induction and outer decision is pending.

### Two signed inputs at the terminator

[ParsePair](ParsePair.v) composes both 64-pass loops and the outer
branch. The first pass leaves the cursor at 64 and its value becomes
the saved operand on the second pass. [SignedPair](SignedPair.v)
establishes for every I64 pair that R1 denotes x and R0 denotes y
at fetch of word 17. This requires command readiness and the request
buffer. It does not include the terminator load, call or launch proof.
All 181 audits passed with 724 rejected mutations. Independent kernel
replay of the five operand modules is queued after the branch replay.

### The request terminator

[EndWords](EndWords.v) proves the terminator load has the same encoding
as the digit load. [EndLoad](EndLoad.v) applies the byte semantics at
offset 128. [EndPath](EndPath.v) composes the parser, zero byte read
and branch through fetch of the call. [AddEntry](AddEntry.v) checks
the call instruction separately. Both the route and accumulation
kernel replays passed with seven matching direct sources. The 186
assumption audits rejected 744 mutations. Independent replay of these
new modules is pending.

### From the encoded request to a representable sum

The compiler check for [pair.fen](pair.fen) now composes the parser
with the existing arithmetic proof. [AddLink](AddLink.v) derives the
callee preconditions from the actual call and the model's branch
reset. [ParsedSum](ParsedSum.v) uses normal_return on that state.
Given command readiness, the encoded request and a representable sum,
the normal path exists and every such return has the mathematical sum,
the success indicator, the expected stack pointer and return address.
This result stops before formatting or process exit. It leaves launch,
overflow and full execution coverage open. The cursor replay passed
with all three sources matching. All 188 audits passed with 752 rejected
mutations. The combined twelve-module replay is pending.

### A single path relation for all input pairs

[AddDispatch](AddDispatch.v) selects a continuation from the PC produced
by the executable opening. No input value or overflow prediction appears
in the continuation selector. An unexpected address has no successor.
[CheckedPaths](CheckedPaths.v) proves progress, existence of a run and
the arithmetic alternative for every endpoint under the command and
request premises. The overflow endpoint is entry to the reporter.
This does not yet establish a diagnostic, process exit or progress
outside the modeled segments. The counter link replay passed with three
matching sources. All 191 audits passed with 764 mutations rejected.
Independent replay of the combined theorem is queued after sum_replay.

### A PaperLib idea for the success formatter

Hypothesis. A positional digit invariant can relate the right shifts in
[request.S](request.S) to individual memory addresses. The baseline
Request.print_digits only proves equality of lists.

Retrieval. In the sibling meta-spec prooflab/catalogue/imports directory
run `python3 -B search.py --kind module digits --limit 5`, then
`python3 -B search.py --kind module digit_mul_pow_add --limit 1`.
The first hit in both searches was Google DeepMind's pinned
[PaperLib Digits](https://github.com/google-deepmind/formal-papers/blob/6fbdced1be1cb1154052f19f5ca64052e32dc819/PaperLib/NumericalAnalysis/QuasiMonteCarlo/Digits.lean#L38-L139).
We used the quotient and remainder representation of a digit and the
idea of separating high and low positions. The catalogue is lexical.
We inspected one Lean module and proved the specialization independently
in Rocq. No Lean theorem or axiom is imported.

Result. [OutputDigit](OutputDigit.v) identifies byte width-1-j with
the ASCII digit extracted after j shifts. [OutputFrame](OutputFrame.v)
shows each store preserves the suffix and all untouched memory.
[OutputCountdown](OutputCountdown.v) applies meta-spec's induction
rule to obtain all 64 bytes of bits z for every integer z and arbitrary
initial memory. A first write at offset zero instead of 63 fails the
invariant for input one. Keep this invariant for instruction refinement.
The address arithmetic here uses mathematical integers. Actual stack
bounds, decoded writes, console output and exit are still open.

All nine results are closed under the global context. The 194 audits
rejected 776 mutations. Independent formatter replay is pending.
The separate prefix pass replay passed with three matching sources.

### Independent replay through arithmetic and the byte formatter

The repeat, operand, sum, paths and format jobs all exited successfully
after coqchk. All 26 directly compiled source occurrences matched the
checkout, covering 21 distinct modules. Five operand modules were checked
again in the sum replay. This verifies the conditional arithmetic split
and the separate mathematical formatter. These incremental runs inherit
objects. A full clean replay and the compiled output loop remain open.

### The first two instructions of the output loop

[FormatMask](FormatMask.v) proves the immediate selects exactly the
low bit. [FormatStep](FormatStep.v) checks the two decoded instructions
and permitted register writes. [FormatValue](FormatValue.v) connects
the result to output_digit for any quotient at position j.
[FormatPath](FormatPath.v) proves progress through fetch of word 25
and preserves the quotient, stack pointer and counter. The next proof
must decrease the index, store the byte, shift the quotient and establish
the next iteration or exit. All 199 assumption audits passed with 796
rejected mutations. Incremental kernel replay is pending.

### Preparing a character store

The character replay passed with five matching sources.
[FormatReady](FormatReady.v) links extraction, ASCII conversion and
index decrement through fetch of word 26. [FormatByte](FormatByte.v)
shows that narrowing the character preserves its value and adding its
index to the stack pointer gives the expected address when the entire
buffer fits. [FormatUpdate](FormatUpdate.v) proves the resulting
replace_byte operation extends the suffix and preserves its frame.
[FormatStoreWord](FormatStoreWord.v) separately decodes the store.
The executable memory operation still needs refinement to replace_byte.
All 204 assumption audits passed with 816 mutations rejected. Incremental
kernel replay of these five modules is pending.

### Issuing a character store

The FormatUpdate replay passed with five matching sources.
[UnsignedIndex](UnsignedIndex.v) generalizes the index reasoning from
the input scanner to any register with an exact 64-bit read.
[FormatIssue](FormatIssue.v) follows the decoded store through the stack
check and descriptor choices. [FormatRequest](FormatRequest.v) connects
the resulting Mem_set request to the suffix and frame invariant for
every digit index below 64. This requires a ready state, aligned stack,
and a buffer that fits. Translation, the RAM reply and loop continuation
remain open. All 207 module audits passed with 828 mutations rejected.
Incremental kernel replay of the three new modules is pending.

### One digit reaches RAM

[ByteDispatch](ByteDispatch.v) and [ByteWrite](ByteWrite.v) trace Mem_set
through the executable translation. [ByteReply](ByteReply.v) binds the
updated RAM to the physical address and value in the actual write event.
It exhibits a successful reply and retains the model's error continuation.
[ResultStore](ResultStore.v) checks every address in the 64 bytes below
the sample caller slot. For each index, result_digit connects the write
event to the next suffix and frame under the ready state, base, index,
digit and descriptor premises.

All 211 module audits passed with 844 mutations rejected. Incremental
kernel replay is pending. Composition with the decoded instruction's
continuation, the loop and launch justification for ordinary RAM remain
open. Existence of a successful reply does not require the host to supply it.

### One compiled character, including the continuation

[OutputRun](OutputRun.v) threads RAM through each successful byte write
using the request fields and projects to model execution. [StoreReturn](StoreReturn.v)
checks the trailing register read. [DecodeOutput](DecodeOutput.v) proves
an equivalence for the final registers and RAM. [PutCharacter](PutCharacter.v)
adds fetch and increment. [SegmentLift](SegmentLift.v) carries an unchanged
companion state through every step of a segment, preserving progress.
[CharacterWritten](CharacterWritten.v) uses this to compose words 23–26
through fetch of word 27 for every valid index at the sample buffer.

The shift, loop branch, initialization and justification of successful RAM
at launch remain open. All 217 audits passed with 868 mutations rejected.
Independent incremental replay of these six modules is pending.

### Advancing the formatter quotient

[ShiftDecode](ShiftDecode.v) checks the two masks used by the compiled
bitfield operation. [ShiftMath](ShiftMath.v) proves for arbitrary n and
unsigned (n+1)-bit inputs that discarding the rotated high bit computes
division by two. All three arithmetic results are closed under the
global context. [ShiftPath](ShiftPath.v) links this result to word 27 and
fetch of word 28. The loop decision and induction remain open.

All 222 audits passed with 888 mutations rejected. The five new modules
await independent incremental kernel replay.

### The 64-digit formatter loop

The FormatRequest incremental replay passed with all three sources matching.
[WriteShift](WriteShift.v) connects a write to the next quotient.
[OutputTurn](OutputTurn.v) selects word 23 for a positive count and
word 29 for zero. [FormatLoop](FormatLoop.v) applies the same
[Countdown](Countdown.v) induction as the input parser, checked byte
for byte against meta-spec's prooflab/composition/Countdown.v. Each
iteration requires progress and covers every admitted successor.
[BufferReady](BufferReady.v) proves the exact byte list read at the
stack pointer, including leading zeroes and negative values modulo 2^64.

Rocq compilation passed. All 229 module audits passed with 916 mutations
rejected. Independent replay of the seven new modules is pending.
The theorem assumes formatter entry and successful ordinary RAM. Still
connect words 20–22 from normal return, words 29 onward to console and
exit, and justify the memory policy from launch.

### From both operands to the exact result buffer

The ResultStore replay passed with all four sources matching.
[SuccessReady](SuccessReady.v) proves that the actual arithmetic flags,
branch and return preserve readiness. [ParsedReady](ParsedReady.v) ties
the signed sum to its unsigned residue. [PrepareSum](PrepareSum.v)
derives the stack base and initial counter from the three compiled
instructions after return. [ParsedBuffer](ParsedBuffer.v) composes this
with the parser and the 64-iteration loop under the same RAM policy.

For all in-range sums the result is Request.bits (x+y) at the returned
stack pointer, with the exterior frame preserved. No console output
or launch is assumed to follow from those bytes. The next step is
words 29–31 and the write request. All 237 audits passed with 948
mutations rejected. Replay of the eight modules is queued behind
compilation of the loop dependencies.

### From the result buffer to the host request

CharacterWritten and ShiftPath passed kernel replay with six and five
matching sources respectively. The first ParsedBuffer replay had only
the formatter objects and lacked RepeatStep. The corrected run joins
paths_replay and output_loop_replay after comparing all shared objects
byte for byte. Its kernel result remains pending.

[ResultCallPath](ResultCallPath.v) proves stepwise progress through the
pointer, length and call instructions. [SendPayload](SendPayload.v)
handles any nonempty console payload up to 64 bytes and distinguishes
short replies. [SendResult](SendResult.v) reaches the request for
Request.bits (x+y) from the ready command. Full delivery requires
Application.full_write. Return and exit remain separate obligations.
All 242 module audits passed with 968 mutations rejected. Independent
replay of the five new modules is pending.

### Successful delivery and return from the console

[RetainSecond](RetainSecond.v) preserves the companion state across
an already proved lifted segment. [ResultFrame](ResultFrame.v) uses
this to keep all loads starting at the saved caller address unchanged.
[WrapperReturn](WrapperReturn.v) covers the success and two diagnostic
return sites. [ResultDelivery](ResultDelivery.v) proves that every
in-range pair reaches a write of the specified 64 characters and resumes
at word 32 with count 64. It quantifies over every admitted write and
exhibits a completing write under Application.full_write. This is
a modeled console contract. Launch, restoration and exit remain open.

All 246 assumption audits passed with 984 mutations rejected. The
joined parser and formatter replay recompiled with matching audits.
Independent kernel verification remains pending for the combined
results. Delivery replay is queued behind the request objects.

### Returning zero after delivery

[ReleasePath](ReleasePath.v) checks words 32–34, using equality with
the already decoded word 3 for status zero. [RecoverSlot](RecoverSlot.v)
recovers the saved caller address from the formatter base. The shared
[CallerCompletion](CallerCompletion.v) supplies the actual load execution
as well as its staged contract for every choice and successful RAM reply.
[SuccessExit](SuccessExit.v) composes these results with the in-range path.

[QuietScratch](QuietScratch.v) proves the quiet exit observation for
arbitrary incoming scratch registers and carry, for status zero or one.
[ExitProjection](ExitProjection.v) takes these values, PC and relative
stack depth from the actual return state. This uses the existing exit
slice with a fresh spill history and log level zero. Startup must still
establish quiet mode. Full Sail correspondence for that slice remains open.

All 256 audits passed with 1,024 mutations rejected. Independent replay
of these ten modules is running.

### Construct the wrapper call for successful addition

SuccessExit required a ready parser and the right caller word in RAM.
StartupBind threads the actual save into a continuation. WrapperSeed and
WrapperRam construct registers and the request independently of the sum.
WrapperSuccess derives the caller word and instantiates a full-write host.
Rocq compiled the four modules. The assumption audit covered 260 modules
and rejected 1,040 mutations. Independent replay is pending for this
extension. The seven-module formatter loop replay passed with matching sources.

This proof starts at the wrapper call. Connecting launch, quiet mode,
successful RAM replies and the overflow reporter remains open.

### One wrapper setup for both outcomes

WrapperChecked proves the command and pointer stores leave both image strings intact. The same wrapper call now reaches checked dispatch for every signed pair. The overflow endpoint is report_start. Next derive the reporter preconditions from the parsed state.

The eight-module ParsedBuffer kernel replay passed with matching sources. The audit caught a stale comment after the wrapper headers changed. Recompiling all five wrapper modules restored source identity. All 261 assumption audits passed and rejected 1,044 mutations. Kernel replay of the new wrapper proofs is pending.

### Carry readiness into the overflow reporter

The original report_start conclusion retained only selected registers and the fetched word. ReporterReady reuses selected_ready and the route characterization to prove readiness for every outcome. WrapperOverflow derives the alignment and decode premises from that state. The saved word and diagnostic strings remain available for the continuation.

Both modules compiled. The 263-module assumption audit rejected 1,052 mutations. Independent replay is pending. Next instantiate the two word walks and all_words from reporter_ready without assuming the candidate execution.

### Derive the reporter stores from parsed readiness

The earlier sample proof needed a candidate execution. The general
ready_store_walk lemma instead takes the address facts and ready_at.
ReporterWalks instantiates it for each word using the updated state for
the second. ParsedSave discharges all_words and ParsedSite continues
through the location store. The first attempt used the initial profile
where profile_checks required the updated one. ready_clear supplies it.

Rocq compiled the three modules and 266 audits rejected 1,064 mutations.
Their replay is pending. The five-module result request replay passed
with matching sources. Next connect helper return and reload to the
parsed state. Successful RAM replies remain an explicit policy.

### Connect parsed overflow to reporter return

WrapperReport uses the actual parser continuation. ParsedHelper proves the memory frame outside the saved pair and location slot. ParsedReload reads back the saved words. ParsedReport restores the caller state and returns the message address. Next connect this return to the diagnostic writer without reintroducing candidate entry.

The four modules compiled and independent replay is pending. The audit verified 270 modules and rejected 1,080 mutations. The earlier four-module in-range delivery replay passed with matching sources. Launch and host behavior remain open.

### Connect the overflow reporter to both diagnostic writes

The seven sample output proofs bundled the candidate execution with
their stage refinements. ReportStages separates the refinements.
WrapperError applies them directly to the parsed return. ErrorCompletion
uses the second write's returned state and preserved caller word to
derive quiet status one. This still uses the successful RAM policy,
full_write and a projected exit model.

Rocq compiled the three modules. All 273 audits passed and rejected
1,092 mutations. Independent replay is pending for the extension.
The ten-module success exit replay passed with matching sources.

### One host for all signed pairs

WrapperPair selects the proved path using AddFlag.flag_correct. The
universal host theorem applies to every full_write implementation.
The corollary places the host witness outside the operand quantifiers.
The input memory still depends on the operands. A reachable Solo5
launch, complete machine steps and a justified exit projection remain
open.

Rocq compiled both proofs. The audit covered 274 modules and rejected
1,096 mutations. The combined replay is pending. Independent replays
of the four-module wrapper success and five-module checked dispatch
groups passed with matching sources.

### Separate the entry contract from the constructed witness

EntryFacts derives both paths from the register profile, call arguments
and live input and diagnostic regions. QuietMemory checks the baseline
log level in wrapper_ram is two. QuietEntry proves the unchanged witness
fails the quiet contract and that a four-byte store of zero satisfies
it for every signed pair. This uses the command summary. Next trace the
level through both output paths and justify the setter from startup.

Rocq compiled three modules. All 277 assumption audits passed and
rejected 1,108 mutations. Independent replay is pending. The earlier
two-module reporter readiness and decode replay passed with matching
sources.

### Track the log cell through both output paths

OutputLevel derives the cell contents from the formatter and reporter
frame conditions. ErrorLevel uses both console replies. LevelPair
composes those facts with the parsed paths for any quiet entry.
The exit interpreter still needs to consume this returned memory.

Rocq compiled the three modules. The audit checked 280 modules and
rejected 1,120 mutations. Independent replay is pending. Both the
reporter stores and reporter return groups passed independent replay
with matching sources.

### Feed returned memory to the exit projection

ReadLog passes the level from the same memory as the caller reload to
Exit.exit_run. The direct conversion attempt exceeded a 300-second
budget. Refining the continuation and reusing the previous observation
with the interpreter opaque to tactics compiled in about 30 seconds.
The two superseded scratch jobs were stopped. No new axioms were
required. The 281-module audit rejected 1,124 mutations. Independent
replay is queued after LevelPair. The projection still assumes fresh
spill history and does not execute the full architectural exit path.

### Compute the quiet update from the linked handler

QuietSetter replaces a supplied store with five local steps from
the matched option. The loaded image supplies each instruction and
the writable mapping. All bytes outside the cell are unchanged.
Skipping the move with argument two leaves level two. A store with a
different source register falls outside this slice.

SetterEntry proves the conditional handoff and exhibits a witness.
The witness does not execute the startup gap. Option matching, startup
preservation and architectural refinement remain open. Both modules
compiled and 283 audits rejected 1,132 mutations. Replay is pending.

### Refine the quiet setter prefix

QuietMove and SetterCall decode the zero argument and linked call.
SetterPath proves existence and the exact endpoint for every permitted
fragment execution under the direct and encoding premises. SetterPage
and SetterProjection carry this through page formation and compare
the projected state with three local interpreter steps. The last two
steps still use the local interpreter. Next refine the four-byte store
and return, retaining the explicit option-handler entry premises.

Rocq compiled five modules. The audit checked 288 modules and rejected
1,152 mutations. Independent replay is pending.

### Recover the store and return fragments, 14 December 2026

The seven earlier replay entries through SetterProjection have matching
retained sources. FourWrite describes the write request, including its
error continuation. LevelStore and IssueLevel through LevelStage reach
that request. OptionReturn characterizes the return. AfterLevel and
SetterFragments compose conditional register fragments.

The 296 source-matched assumption audits rejected 1,184 mutations.
The eight additions use existing assumption blocks b0, b1, b2, b3 and b5.
See assumptions.json for the theorem mapping and clean_obligations.json
for the source digests. Run sail/join.sh in the retained proof environment
with OptionReturn LevelWord FourWrite LevelStore followed by IssueLevel
LevelStage AfterLevel SetterFragments. See replay_derivation.py for the
dependency order and verification/contracts/toolchain.py for the pinned
image. Both incremental kernel checks were launched separately.

Next prove a memory-carrying execution equivalence. The existing
output_run admits only byte writes. Generalize the width while preserving
the byte contract, invert the successful reply, and feed the very same
returned RAM and registers into increment and return. Reject a stale RAM
projection and a wrong-width write. Startup reachability remains open.

### Lift endpoint equivalences through successful writes

WidthRun generalizes the stage and inversion arguments from OutputRun
over a fixed request width and a supplied memory update. Its width_exact
lemma proves both directions for a supplied endpoint proposition. The
forward direction covers all admitted choices. The converse uses the
inhabited choice premise of stage. Existing byte proofs remain unchanged.
The update function still needs a concrete instantiation from the actual
request address and value. No RAM policy is justified by this lemma.

The retained width_trial compile closed five assumption reports and
the 297-module audit rejected 1,188 mutations. Replay WidthRun after
the setter modules with sail/join.sh. Independent replay remains pending.

### Connect the successful store to the option return

LevelExecution instantiates WidthRun with the physical address, width
and unsigned data of the request. Use the stage from SetterFragments
to prove an equivalence for the decode. Feed its register endpoint into
increment, then the return fragment, and use the returned RAM in the
projection. Check progress and every permitted endpoint separately.
Reject stale memory when the original level is nonzero and reject any
non-four-byte write at the request boundary.

The next missing premise is arrival at the quiet handler from actual
option processing. The fragment relation still abstracts the surrounding
fetch and cycle steps and assumes successful ordinary RAM responses.

Rocq compiled all five LevelExecution results. Four use the existing
b2 block and reject_wrong_width is closed. The source-matched audit
covered 298 modules and rejected 1,192 mutations. Incremental replay
is pending in level_execution_replay with the pinned toolchain and
`sh join.sh WidthRun LevelExecution` after SetterFragments.

The four_write_replay Docker wait returned 0. OptionReturn, LevelWord,
FourWrite and LevelStore match their registered digests and each audit
matches policy. This incremental check reused earlier dependencies.

### Discover the whitespace path

Search backwards from the setter over linked compare-and-branch and
immediate addition words. Specialize the scan proof patterns and check
the resulting fetch, state and PC equations with Rocq. Then compose
with LevelExecution. Keep the isspace result and earlier string
comparison as explicit premises until their code has been verified.

DispatchWords and DispatchPath compiled. The former uses existing b5
assumptions and the latter b2. All 300 source-matched module audits
passed and 1,200 mutations were rejected. The reproduction and search
limits are in README.md. Replay now regenerates the candidate and runs
the two search mutations. Incremental kernel replay is pending in
dispatch_replay with the retained LevelExecution dependencies and
`sh join.sh DispatchWords DispatchPath`.

The new starting PC is 0x101e98 with ready_at, A64 encoding and nonzero
low W0. The proof obtains both the existence and the universal projection
of successful fragment executions. Next derive that test from the
classifier at 0x101960 on the separator byte. The preceding command
comparison, byte load, call, launch state and host policies remain open.

### Infer the classifier predicate

Use the ordered predicate search from meta-spec to propose intervals
from byte observations of the linked whitespace classifier. Independently
decode its immediate fields and check the proposed predicate for all
unsigned 32-bit inputs in Rocq. Keep architectural refinement of the
flag operations and return separate from this local instruction slice.

The setter_fragments_replay wait and driver both exited 0. IssueLevel,
LevelStage, AfterLevel and SetterFragments matched registered source
digests and all seven assumption reports. This incremental check does
not yet cover LevelExecution or DispatchPath.

Meta-spec 821d1e76 discovered the interval union recorded in classifier.json.
The classifier generator reproduced the trace and proposition byte for
byte. SpaceCover and SpaceSlice are closed. SpaceDispatch uses b2.
The superseded symbolic computation trial was stopped. The replacement
proves the concrete fetch first and uses arithmetic on the remaining
symbolic input. The audit rejected the obsolete trial source. Using
setter_fragments_audit, dispatch_audit and space_trial, all 303 module
audits passed and 1,212 mutations were rejected.

Replay in space_replay runs the generator then sail/join.sh with
SpaceCover SpaceSlice SpaceDispatch against dispatch_replay dependencies.
Kernel status remains pending. Next discharge the returned-register
premise by relating the four flag operations and RET to the Arm model.

### Refine the whitespace classifier in Arm

Bind the four selected words to the actual decoder. Use the concrete
ASCII space separating the option from the operands to specialize the
flag updates. Keep the universal arithmetic theorem distinct. Reuse
the existing return proof shape and check the actual link, PC, encoding,
write policy and preservation of readiness before applying whitespace_exact.

WidthRun and LevelExecution passed independent incremental replay.
Their ten reports match policy and the sources match the register.

SpaceDecode checks all four Arm decoder equations. SpaceReturn uses
return_instance.py to instantiate OptionReturn at the classifier call
and RET. Its linked call theorem checks the actual target. This still
requires the call's effects to establish the link. The generated source
reproduced exactly. The 305-module audit rejected 1,220 mutations.
The decoder and return proofs await joint replay with the arithmetic.

SpaceArithmetic proves CMP produces NZCV 0110 and SUB produces 23
from zero-extended 32. SpaceConditional proves CCMP writes zero flags
given Z set and CSET returns one given carry clear, with sampling idle.
Each effect is an equivalence for sexec with a separate permitted-write
proof. All eight reports match b5. The 307-module audit rejected 1,228
mutations. Joint incremental replay is pending in space_effects_replay
with space_replay dependencies and sail/join.sh in the order SpaceDecode,
SpaceReturn, SpaceArithmetic, SpaceConditional. Next prove preservation
of readiness across the flag changes and progress of all five fragments.

SpaceCall, SpacePath, SpaceChain, SpaceSequence and SpaceInvoke compiled.
The generated BL and RET instances reproduce. Changing the BL target
changes both proofs and changing either opcode fails site selection.
The new reports use existing b1, b2 and b5 blocks. The 312-module audit
rejected 1,248 mutations. Incremental kernel replay is pending under
space_invoke_replay using the preceding space_effects_replay objects
and sail/join.sh in the module order above.

At 0x101e94, space_invoke takes readiness, A64 and the zero-extended
separator byte 32. It proves progress of every classifier step for
all choices, including the actual call and return. Every resulting
state agrees with linked_space on 32 and admits the successful setter
path with the exact projected result. The earlier correspondence premise
is discharged for this separator. Next bind the LDRB at 0x101e90 to
the byte at X19 + 13. Establish its value from the command layout
and preserve the other state through the earlier option comparison.

### Load the separator from the complete arguments

Use an explicit model witness with the 14-byte prefix immediately
before the existing 129-byte request. Require the read result for every
memory satisfying the argument bytes, including the terminating zero.
Separate this from the unproved SPT placement. Generalize the digit
walk to any checked window and specialize the existing decoder and
reply proofs for the separator load. Compose with space_invoke.

dispatch_replay passed for DispatchWords and DispatchPath. The driver
exited successfully, both source hashes matched, and the nine reports
matched policy. This confirms the conditional dispatch portion only.

space_replay passed for SpaceCover, SpaceSlice and SpaceDispatch with
matching source hashes and reports. ArgumentBytes compiled with all five
reports closed. WindowRead compiled with three b3 reports. The audit
covered 314 modules and rejected 1,256 mutations. Incremental replay
is running in argument_bytes_replay with space_replay dependencies
and sh join.sh ArgumentBytes WindowRead. Still open is the LDRB
execution from X19 through the returned byte into space_invoke.

space_effects_replay returned successfully for SpaceDecode, SpaceReturn,
SpaceArithmetic and SpaceConditional. Source digests and assumption
reports matched. Composition from the classifier call remains under review.

### Transfer the digit-load proof to the separator

Hypothesis. The proof of the operand digit load can be specialized to
a different destination, base and displacement. Infer those parameters
from the linked words and independently check the generated result.
Test changed addressing and register choices. Require progress and an
exact endpoint for every successful byte response before composing
with space_invoke. Keep the argument placement premise explicit.

Shen selected one incoming load and call in the retained parser window.
The generated DigitStage specialization required a qualified read
constructor and the original import order. The three generated sources
reproduce exactly and five independent path mutations removed the
candidate. SeparatorPath proves progress from 0x101e90 under ready A64,
X19 at arg_base and arg_bytes, through classifier return to the successful
setter path. changed_separator quantifies over every replacement byte.
stale_space_rejected excludes an old space in R0 after reading 14.
The remaining reachability premise is the earlier comparison and its
branch to 0x101e90, with the pointer and argument bytes preserved.

The 318-module audit rejected 1,272 mutations. The additions use b0,
b1 and b5. Incremental replay in separator_replay combines the
space_invoke_replay objects and the two argument_bytes_replay objects,
regenerates the three templates and runs sail/join.sh with SeparatorWord,
SeparatorStage, SeparatorRun and SeparatorPath. Replay remains pending.

On December 14, 2026, incremental kernel replay passed for SpaceCall,
SpacePath, SpaceChain, SpaceSequence and SpaceInvoke in space_invoke_replay
and for ArgumentBytes and WindowRead in argument_bytes_replay. The seven
retained sources match the registered digests and assumption reports.
The concrete argument layout remains a model witness. Establishing that
startup supplies and preserves it remains open.

CompareOption proves a bounded comparison returns zero exactly when the
two lists agree up to the first NUL within the bound. For a nonzero
13-byte quiet reference this requires all 13 bytes. The argument witness
supplies both this prefix and the following space. All twelve reports are
closed (b1). The comparison is a mathematical specification. Its linked
implementation, the stack copy and the startup pointer remain open.
The existing wrapper info slot points at the operand suffix. The combined
startup witness must also account for how the option prefix is supplied.

### Independent signed overflow check, December 14, 2026

Run `sh verification/add-image/hol_cover.sh build/hol add` from the
repository root. The default mode still replays the Boolean cover.
The pinned HOL Light package set checked [the arithmetic](hol_add.ml)
with no hypotheses remaining. The [transcript](hol_add.txt) includes
both signed wrap boundaries and zero. A proposed zero result for
MAX + 1 failed the representative premise as expected.

For signed operands and any in-range representative differing from their
sum by zero or one modulus in either direction, sign overflow is equivalent
to a sum outside the signed range. Separate lemmas cover representatives
throughout the possible sum range and equality when the sum fits. This
independent formulation shares the mathematical intent of
[flag_correct](../preservation/AddFlag.v). The translation between
statements is manual. HOL Light does not establish Rocq's low_signed
reduction, execution or compiler correspondence. No comparative speed
claim follows from this run.

### Relay performance merge review, December 14, 2026

Incremental kernel replay passed for SeparatorWord, SeparatorStage,
SeparatorRun and SeparatorPath in separator_replay and for CompareOption
in compare_option_replay. Their sources and assumption reports matched
again after the local merge at 15dd1b1. These were incremental checks.

The merged frontend reproduced the locked pair with native.py --replay.
The artifact, typing evidence, assembly, operand binding, linked image
and model runs matched byte for byte. Shen and Solo5 agreed on ten cases.
Derivation hashes matched with seven controls. The dispatch tests and
319 retained module audits passed. This check covers the single-source
emit-proof route. Repeated compilation in one Shen process and repeated
execution in one macOS RC process require separate state isolation proofs.
The relay journal and SQLite batching are outside the pair execution.
