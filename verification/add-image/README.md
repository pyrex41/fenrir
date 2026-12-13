# How many doughnuts fit in an I64?

Bandit has 9,223,372,036,854,775,807 doughnuts. Waffles brings one more.
The bakery has a storage problem. Our [three-line program](pair.fen) has
a precise obligation. It must report overflow at `pair.fen:3:10`, the opening
parenthesis of the addition. Subtract one from Bandit's pile and repeat.
Now the answer must be exactly 9,223,372,036,854,775,807.

The [goal](../../GOAL.md#next-proof-milestone) covers every signed pair,
including the slightly less popular negative doughnuts. The bakery is
illustrative. The input is two signed words. Neither raccoon is an axiom.

**The full source-to-image theorem is open.** Rocq checks the executable
Búri semantics of the captured Shen driver, a local process model, and
selected instruction fragments of the linked Solo5 binary. The
[call theorem](SailPair.v) starts the instruction proof at a constructed
call state. It covers the in-range return
and reaches the first spill on overflow. The rest of the overflow path uses
[three explicit memory summaries](SailReporter.v). We can now check
[what each instruction asks memory to do](#what-does-the-reporter-ask-for)
from those states. The [joint result](SailSourceRequests.v) connects the
three requests to the same source observation. See the [remaining obligations](#next-gates).

## Plan and evidence matrix

| Boundary | Acceptance condition | Status |
|---|---|---|
| Request | One immutable source, parsed and dual-validated, two independent signed words, no performed effects | [Pair source](pair.fen), two validators, [ten bounded comparisons](native.json). [Universal Búri execution](Run.v) for the captured input schema |
| Capture | Prove the selected source and artifact reach the actual checked arithmetic definition and propagate its result through the Shen machine | [Checked for this schema](Program.v) subject to the capture boundary below |
| Arithmetic | Búri evaluates captured decimal addition for every canonical signed pair | [Existing conditional theorem](../decimal/README.md) |
| Register call | Decode actual linked words, prove both exits including location, stack, return and frame conditions, connect to arithmetic | [Proved in the local model](Call.v) with an abstract frame and global slot |
| Architecture | Check instruction effects against Búri's pinned Armv9.4 Sail model and audit dependencies | [Decoder equations and selected effect proofs](architecture.json). [Initial ELF reads](cycle.json), [normal return](normal.json) and [overflow up to STP](paths.json). [Transfer equations and byte layout](transfer.json) checked. Full cycles and memory remain open |
| Overflow reporter | Recover caller state and update exactly the location cell and spill bytes | [Register fragments with three memory summaries](reporter.json). Replacement of the summaries by architectural effects is open |
| Access preparation | Prove the model selects the intended stack, endian and alignment behavior | [Idle sampling and five access prefixes](access.json). Single-access completion remains open |
| Reporter instructions | Connect the three decoded instructions to their first single-word operations | [Three separate prefixes](transfer_requests.json) for every overflowing pair. The first spill still needs to finish before the helper runs |
| Loaded application | Bind ELF segments, launch, input, runtime, console writes and exit to the observation relation, prove progress and exhibit a valid launch | [ELF layout](Loaded.v), [application summaries](Application.v) and [quiet exit](Process.v) checked locally. Architectural execution and host acceptance remain open |
| Replay | Rebuild independently and reject changed source, projection, opcode, target and location | [Call](call.json), [application](application.json), [source](program.json), [joint result](joined.json) and [reporter controls](request_controls.json) checked for this program. Full source-to-image replay remains open |

The standalone CLI accepts a single I64. Two independent operands require a
different input contract. Use the existing TC1-D1 tuple request interface with
an empty inferred entry effect set. The declared host capability must be
unused. Keep the ordinary CLI and its input semantics unchanged. The pair
profile must reject every unsupported body before lowering.

Use the same locked Coq 8.18 checker that already checks the decimal proof.
Build the separate Sail dependencies pinned by Búri for that checker.
Record any model axioms separately from arithmetic and local execution proofs.


## Who checks whose homework?

- Shen/JIT 0.16 runs the frontend. The sequent rules derive the argument
  order and source site. THORN finds paths through the linked code.
- Búri evaluates the captured KLambda definitions. Its observable result
  fixes what the compiled program owes the caller.
- Rocq checks the derivations independently. In particular, the two paths
  must disagree on the word fetched after the branch. A witness for the
  wrong path would force two distinct instructions to occupy the same four
  bytes of the same initial image.

## Rebuild

Use the [pinned kernel and JIT](../contracts/README.md#replay), the repository
toolchain, Búri checkout and the [Solo5 image](../../tools/aarch64).
Docker needs Linux ARM64 for SPT and Linux amd64 for the checker. Run from the
checkout root with a fresh output directory. The paired build uses RC and
does no managed allocation.

```sh
out=build/image-check
export FENRIR_SOLO5_IMAGE=sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409
bin/fenrir prove-add --buri ../buri --kernel "$kernel" --fetch \
  -o "$out" --replay verification/extensions/checked-add
python3 -B verification/add-image/prove.py --from "$out" --kernel "$kernel" --replay
python3 -B verification/add-image/application.py --from "$out" --replay
```

The [sequent rules](emit.shen) derive the location and incoming registers from
the artifact. [THORN](search.shen) searches for two instruction paths over
linked words, tracking the saved link register. Rocq checks every edge and
also runs an interpreter that takes no path argument. The call starts at
`fenrir_entry` and returns after five or fifteen instructions. The proofs
require the sum or the marker plus the exact NUL-terminated location. Altering
the projection, opcode, branch, location or helper path must fail.

[pack.py](pack.py) serializes all 98,808 executable bytes and checks the
round trip. Rocq reads ELF64 program headers and reconstructs file-backed
and zero-filled bytes with their permissions. Replacing the execute bit,
error prefix, system call number or argument move breaks a proof.
[Request.v](Request.v) proves that two MSB-first 64-bit ASCII strings and a
NUL yield the correct signed arguments, including negative inputs. The
second operand goes in x0. The output loop writes the result MSB first.

`application_result` relates Búri's checked arithmetic to the local wrapper
under a total host function accepting each complete stdout write. A short
write fails the observation check. The normal result is status 0 and 64 ASCII
bits. Overflow returns 1 after two buffers, the prefix and the source site.
The launch and host predicates have witnesses. Returning to 0x1000f0 hands
control to the Solo5 exit call. The summaries assume the ABI restores SP and
the return address. They do not establish that every architectural access is
safe or that the process exits. A quiet-mode launch still executes a logging
prologue before `exit_group`. The stack reservation includes that path.

## Source, capture and execution

After the application replay above, run the following in the same build tree.

```sh
python3 -B verification/add-image/driver.py --from "$out" --kernel "$kernel" --replay
python3 -B verification/add-image/program.py --from "$out" --replay
```

[Source.v](Source.v) checks a narrow syntax-directed translation. It reprints
the complete two-binder clause and declarations, checks distinct lower-case
single-letter binders and resolves the references. The resulting tree must
match the artifact and the initial durable state for arbitrary operand texts.
The column identifies the opening parenthesis of the addition. The source
bytes, signature, complete expression, site and ELF agree for this program.
There is no general frontend-correctness claim.

[capture.shen](capture.shen) reads back installed KLambda definitions from
Shen/JIT 0.16. It requires all 37 TC0 definitions to match the earlier
arithmetic capture exactly. The [driver check](driver.json) reconstructs the
38-definition base, adds 15 TC1/driver functions and the pinned kernel's
`nth`, then recompiles the arithmetic and application proofs in that store.
[Capture.v](Capture.v) uses Búri's own `parse` on unresolved KLambda data.
Its resolution must match the entire store, including primitives. A variable
changed to a symbol must fail that equality.

[Run.v](Run.v) reduces Búri's actual `next` from `dm.run` to a pending
`tc0.arithmetic` call. The prefix proof retains the continuation and checks
both arguments and the current store. The arithmetic theorem discharges the
call with no fixed fuel assumption on its running time. Two continuation
proofs check every recorded site and event through terminal state. Both have
21 records, no durable request, zero request count, and only the prescribed
scope-exit and task-termination events. The driver receives 128 steps. The
prefix and suffix computations have separate search bounds. Reaching a bound
cannot establish completion by itself. The final theorem uses `term_run`
and requires an unbounded Búri continuation stack.

[Program.v](Program.v) combines this execution with the local application
result. Its [receipt](program.json) requires kernel checking and rejection of
swapped source references, a changed projection and a changed column.
The capture boundary still trusts JIT readback, the data encoders, kernel
tokenization and the correspondence of JIT primitives to Búri. This proof
does not verify the JIT compiler or the host. Independently checking the
local theorem leaves architectural execution and memory safety open.

## Process and architecture

To replay every stage after `prove-add`, use a fresh arithmetic output
directory **instead of** running the individual commands above in it.
Each stage verifies its receipt and fails if the expected inputs change.

```sh
sh verification/add-image/replay.sh "$out" "$kernel" ../buri
```

The first Sail build needs the pinned Arm snapshot and two library archives.
Pass `--cache /path/to/inputs` as the last two arguments to use the five
files named in [sail.py](sail.py) and the matching `elfmain.sail` named in
[cycle.py](cycle.py). Keep them together in one directory.
Each download and cache hit has to pass its SHA-256 check. Compilation and
kernel checking run offline with the arithmetic proof's Coq 8.18 packages.
The scripts extract the Arm proofs from the pinned Búri revision. They
compile the generated Armv9.4-A snapshot, coq-sail and stdpp from source.
This is a substantial build, especially under amd64 emulation.

For an existing build you can check for stale receipts and rerun the
negative controls without recompiling. These commands check recorded hashes and
assumption logs. Only a fresh replay rebuilds the proofs and calls
`coqchk`.

```sh
python3 -B verification/add-image/audit.py --from "$out"
python3 -B verification/add-image/controls.py "$out"
```

The controls alter temporary copies of a receipt, a proof input and two
assumption logs. One log loses a statement. The other gains an axiom. Each
modified copy must be rejected for the intended reason. Four additional
tests reject an unchanged control statement, an unrelated proof line,
a different diagnostic and a substituted log from the same proof line.

### The quiet SPT path

[Exit.v](Exit.v) runs a local interpreter for the exit sequence from
0x1000f0. It fetches from the ELF, tracks values that affect control or
status, bounds spill writes to the 640 bytes below the incoming stack
pointer, and invalidates overlapping spills. Both statuses reach the SVC at
0x1029c4 with x8 = 94. A change to the syscall number or the log frame
allocation must fail. Registers irrelevant to these observations are
abstracted. This result does not prove that SIMD is enabled, or that the
host accepts a syscall.

[Process.v](Process.v) connects the application to that sequence. Its
command-line summary consumes the quiet option and separator and proves that
the remaining bytes are the request. The log level in the file is 2. At
that level the exit code branches out of the quiet path. Startup must set it
to 0. Rocq checks the flag spelling, setter words and target cell. Execution
of the command-line parser and the rest of the SPT bootstrap is still open.
The [process receipt](process.json) records the local result.

### What the Arm checks mean

- [SailDecode.v](SailDecode.v) equates the actual ADDS decoder result to a
  register-transfer tree. [SailArithmetic.v](SailArithmetic.v) proves its
  signed sum and V flag for arbitrary words. [SailStep.v](SailStep.v) checks
  the sequential register interpretation. [SailCompose.v](SailCompose.v)
  connects the result to Búri's captured checked arithmetic. The
  [arithmetic receipt](sail.json) records the imported model and assumptions.
- [SailBranch.v](SailBranch.v) checks the exact B.VC word.
  [SailChoice.v](SailChoice.v) and [SailTarget.v](SailTarget.v) select the
  branch and establish the effect under explicit EL0 assumptions.
  [SailNext.v](SailNext.v) composes two decode trees with the PC-update
  fragment from Búri. [SailWitness.v](SailWitness.v) constructs a witness
  for arbitrary operands. The [branch witness](branch.json) is a register state at ADDS. It does
  not establish reachability from a loaded SPT launch.
- [SailCall.v](SailCall.v) checks all other decoder equations in the body
  and helper. The three copies of RET share an encoding. A decoder equation
  fixes the arguments passed to an execute function. Each execute function
  still needs its own effect proof.
- [SailSafety.v](SailSafety.v) requires finite trees of permitted register
  reads, whitelisted writes and universally quantified choices.
  [SailControls.v](SailControls.v) checks B.VC and PC advancement, with
  controls for an unexpected write to R1 and an undefined-instruction
  exception. The register-only argument covers the arithmetic, branch and
  PC fragments. It cannot be used to justify the stack or global accesses.
- [SailJoin.v](SailJoin.v) states the relationship between the source
  observation, local process, signed register result and architectural
  successor PC. The driver and Arm lemmas are recompiled in one environment.
  The source proof and ELF interpreter do not depend on the Arm model.

The decoder imports three standard-library assumptions through the
generated model's real-number definitions. They are
`ClassicalDedekindReals.sig_not_dec`,
`ClassicalDedekindReals.sig_forall_dec` and
`FunctionalExtensionality.functional_extensionality_dep`.
The assumption audit distinguishes these statements from closed proofs.
The Arm-to-Sail model and Sail-to-Coq generation are trust boundaries.

### Instruction boundaries and the retry register

The first linked word moves SP to X9 and leaves the decoder retry register
`SEE` at 18. ADDS needs `SEE < 15`. [SailRetry.v](SailRetry.v) proves that
chaining the decoder trees with just the PC update fails the safety check.
Búri's sequential register relation alone can still return a successor. Its
`SOther` rule permits a response to an exception. Requiring safety as well
rules this out. [SailHandler.v](SailHandler.v) proves that the real
`__DecodeExecute` handler propagates this undefined instruction in the
selected running state. It retries a different exception. For safe decoder
trees it preserves safety and the entire register result.

The generated Coq snapshot includes `__TopLevel` and `__CycleEnd`. The
outer loop lives in [the same revision of elfmain.sail](https://github.com/rems-project/sail-arm/blob/7d0581642d0e3aaca367bbc5650aca7c53057543/arm-v9.4-a/src/elfmain.sail#L53-L58).
[SailCycle.v](SailCycle.v) parses a restricted grammar for its step function
from the digest-checked source, checks the exact sequence and proves that
the first event resets `SEE` to −1 before either call. Deleting the reset
breaks the order check. This translation trusts extraction of the function
and the interpretation of the three Sail statements. No change is made to
the generated model. The reset occurs at the start of the cycle. Proving it
survives until decode requires the intervening steps.

### Counting to five

[SailOpening.v](SailOpening.v) checks the writes of `MOV X9, SP`.
[SailGuarded.v](SailGuarded.v) checks the running-state handler and PC
updates around `ADDS` and `B.VC`. [SailFetch.v](SailFetch.v) relates those
PCs to the exact little-endian words in the initial executable segment.
The final two in-range instructions clear X1 and return through X30.
[SailSuccess.v](SailSuccess.v) checks that suffix, including the explicit
branch flag reset. [SailInvoke.v](SailInvoke.v) proves the five fragments
return to `0x102a48` with the exact signed sum, zero status, the caller's
stack pointer and the original link register.

The range of a Sail choice matters. `MOVZ` picks an unused initial value
from an enumeration with three elements. [SailCheckMark.v](SailCheckMark.v)
shows why offering index 3 fails the unconditional write judgment.
[SailLegal.v](SailLegal.v) proves progress using an inhabited choice domain
and requires the continuation to succeed on **every** reply satisfying
Sail's `choose_prop`. The status instructions and RET use that explicit
environment contract. Earlier unrestricted checks remain in force. The
return argument assumes the specified EL0 configuration with GCS disabled.

### One doughnut too many

[SailRoute.v](SailRoute.v) and [SailOverflow.v](SailOverflow.v) check
the restore, status and jump fragments. At `0x102af0`, SP is restored,
X1 is 1, X30 holds the caller address, and the next fetched word is STP.
[SailExclusive.v](SailExclusive.v) treats the path as an output. For each
input there is a path, and any path must agree on the status. The alternatives
are incompatible because `MOVZ X1, #0` and `MOV SP, X9` have different encodings.

[SailProgram.v](SailProgram.v) combines that result with the parsed request,
the exact Fenrir source, the Búri run and the local process result. The call
frame is 16 bytes below the launch stack pointer and aligned to 16 bytes.
The joint theorem gets the observed overflow location and printed bytes
from the local model. Its instruction proof stops before STP.

[FrameBytes.v](FrameBytes.v) specifies the reporter's memory obligations
in bytes. For every valid launch and initial byte function, storing status
and X30 below the call frame and writing the location pointer into the
linked slot leaves all other bytes unchanged. Each word fits and is aligned
and writable under the stack and ELF permissions. The readbacks recover all
three values. Moving the second spill by a byte, adding four to the return
address, or adding one to the location pointer must break [the proof](frame.json).
This is the specification that the architectural memory operations must refine.

### Where did the return address go?

The reporter saves X1 and X30 before calling the location helper. The
helper needs X1 to calculate the address of the global slot. Calling it
overwrites X30. A correct sum and overflow bit alone would be little
comfort if the program then returned to the wrong place.

[SailTransfer.v](SailTransfer.v) specializes the actual STP, STR and LDP
decoder trees. The equations retain access descriptor creation, the stack
alignment checks, writeback and the model's memory operations. Depending on
`HaveLSE2Ext`, the pair uses either two eight-byte accesses or one
sixteen-byte access. [SailData.v](SailData.v) proves that packing and
unpacking preserve both words under either consistent byte order. Switching
endianness between them swaps the words. [SailBytes.v](SailBytes.v) proves
the two little-endian stores give the same byte function for all register
values and initial memories. The [transfer receipt](transfer.json) covers
the equations and layout. It leaves access authorization, completion,
atomicity and faults open.

### The trip back from the bakery

[SailSpill.v](SailSpill.v) connects the stack and live register values
from the overflow path to the little-endian byte specification. For any
valid launch, subtracting 16 from the call SP yields the aligned spill
address, both offsets fit and adding 16 restores the exact original SP.
Both save layouts work with either reload layout. The proof quantifies
over all four combinations and every initial byte function.

[SailConfig.v](SailConfig.v) carries the EL0 branch configuration to the
spill. [SailSite.v](SailSite.v) and [SailLocation.v](SailLocation.v) check
the four instructions from the first ADRP through the helper's ADRP.
At the STR, X0 points to the location string at `0x102b08`. The base in
X1 plus 88 gives `0x108058`, the linked location slot.
[SailLinkReturn.v](SailLinkReturn.v) and [SailResume.v](SailResume.v)
check both RETs. The helper must return to `0x102b00` for the reload.
The reporter must return to `0x102a48` in the wrapper.

The [reporter theorem](SailReporter.v) quantifies over every overflow
prefix for every signed pair and valid launch. Its relation admits an
execution and constrains all its results. It uses register fragments
for the six instructions between or after the memory accesses. It
**assumes successful STP, STR and LDP** by interpreting them as byte
operations. The postcondition requires the original SP, X30 and status,
the site pointer in X0 and equality to the specified memory function.
[The receipt](reporter.json) leaves real Sail memory effects open.
To replace a summary, prove that the corresponding transfer tree
completes for all permitted replies and refines the same byte and
register updates, including the frame condition.

### What the combined theorem actually buys us

[SailPair.v](SailPair.v) proves `source_and_both_paths` for all signed
inputs under the same launch, stack and host hypotheses as the local
theorem. It takes the old cell from the initial byte function. For each
save and reload layout it exhibits a call run, then constrains **every**
such run. The returned status and cell must agree with the Búri observation
and the local wrapper. In range, the signed X0 result equals the mathematical
sum and the modeled call leaves memory unchanged. On overflow, X0 is the
site pointer and the entire byte function equals `reporter_bytes`. Both
outcomes require the caller PC, link register and SP. Here a run means
`call_with_summaries`. The memory operations, guest startup and outer
processor cycle still need refinement.

[Three additional controls](negative.json) move the store eight bytes,
exchange the reloaded status and return address, and put the final RET
four bytes late. The last variant tries to fetch an instruction from the
first four bytes of the diagnostic string. The checker must reject each
variant inside the corresponding proof. A build failure elsewhere fails
the control.

### Does the model agree about the stack?

These are compiler-correctness checks for [pair.fen](pair.fen) and its
linked overflow reporter. They use the same launch bounds and initial
image view. They do not execute the entire guest.

[SailReadOnly.v](SailReadOnly.v) requires a finite tree of register reads
and choices. Each choice domain has a witness and **all** legal replies
must satisfy the postcondition. The judgment implies the existing
no-write policy and supplies a run with the required result. Its
[companion judgment](SailPrefix.v) uses the same rules up to a named
remaining computation. Progress and permission for the remainder are
still premises.

[SailAlign.v](SailAlign.v) proves that the model's alignment test on a
64-bit word is equivalent to a zero remainder for every positive
alignment. Both SP values are 16-byte aligned. The second spilled word
passes the 8-byte check and fails the 16-byte one. [SailStack.v](SailStack.v)
checks the model's SP selection, control-register read, byte order and
`CheckSPAlignment` without requiring stack alignment checking to be off.

#### A surprise in the defaults

The witness used for the arithmetic decoder inherits the generated
register record's default `SPESampleInFlight = true`. The
[profiling suffix](SailProfile.v) in the three transfer equations
would therefore write `SPESampleClass`, `SPESampleSubclass` and
`SPESampleSubclassValid` if reached with that flag. The default
persists through the overflow prefix. This is a counterexample to
taking the register defaults as a quiet launch. The earlier register
proofs stopped before that suffix.

[SailStackPath.v](SailStackPath.v) sets the flag to false at the
constructed call entry and proves the setting is preserved up to the
spill. The helper and reload states use the three successful byte
summaries. The profiling suffix makes no writes when entered with that
flag clear. We still need to prove that a real launch establishes it and
that the intervening memory computations preserve it.

#### Five accesses, three instructions

The constructed configuration selects two 8-byte words for the save,
one for the source pointer and two for the reload. For a general-purpose
register descriptor, [SailSingle.v](SailSingle.v) checks the actual
`Mem_set` and `Mem_read` prefixes down to
`AArch64_MemSingle_set__1` and `AArch64_MemSingle_read__1`. A read
retains the subsequent byte-order operation. [SailAccess.v](SailAccess.v)
specializes these facts to all five addresses in the specified states.
Each access is considered individually. The second access still needs
the first to finish and preserve its premises.

[The access theorem](SailInputs.v) keeps the earlier byte-summary theorem
on its original state. On the state with sampling idle it proves operand
placement, both branch outcomes, the in-range return, and the
conditions above at the reporter. Both states are tied to the same source,
operands and captured Búri observation. [The access receipt](access.json)
records the exact assumption list for each statement. This leaves the
single-access memory implementation, the intervening effects and real
launch reachability open.

### What does the reporter ask for?

Waffles has a receipt for the doughnuts. We still need to check that the
bakery actually delivered them.

[SailSourceRequests.v](SailSourceRequests.v) checks two statements.

- `local_launch` exhibits a layout and a host that accepts full writes for
  each signed pair. It proves the constructed call is ready and supplies
  the requests whenever the mathematical sum is out of range.
- `source_and_requests` works for **every** valid layout and full-write
  host with the inherited Búri stack-limit premise. It relates the
  captured driver execution, the byte-summary call, the constructed call
  with sampling idle and the local application result. The overflow
  branch includes the exact site, the location cell and all three
  instruction prefixes for that same layout and pair.

For each valid input layout and overflowing signed pair,
[`reporter_requests`](SailThree.v) exhibits a path from the constructed
call with profiling idle to the first spill. For **every** result of that
path, Rocq checks the three instruction words against the initial loaded
image and follows each decoded Sail computation from its specified
register state. Each decode starts after the explicit `SEE` reset.

| Instruction | First 8-byte operation | Work still in the computation |
|---|---|---|
| STP | Store X1, the overflow marker 1, at the address 16 bytes below SP | Store X30, the caller return address, at the next word and update SP |
| STR | Store X0, the pointer to `pair.fen:3:10`, at the location slot | Finish the write and check profiling |
| LDP | Request the first word at the saved stack pointer | Read the next word, restore X1 and X30 and update SP |

[The descriptor proof](SailDescriptor.v) checks the access class, EL0,
direction, tag checking, temporal and transactional flags for all legal
choices. [SailLabels.v](SailLabels.v) discharges the relevant feature
and register premises on the constructed state. [SailGpr.v](SailGpr.v)
applies the result to all five word accesses individually.

[The prefix judgment](SailStage.v) records the ordered register writes,
requires an inhabited domain for every choice and follows all permitted
replies. From decode to the first single-word operation the only register
written is `SEE`. The proofs retain the exact remaining computations
for the [location store](SailIssue.v) and [both stack instructions](SailFirst.v).
[The store](SailStore.v) and [stack decoders](SailStackRequests.v)
use the original instruction equations. The [receipt](transfer_requests.json)
records dependencies per theorem, including the model's classical choices
and functional extensionality where used.

These are three separate prefixes. The helper state assumes a successful
spill. The reload state also assumes a successful location write. The
second word of a pair still depends on what the first access does.
`stage_permitted` composes register-only effects. It cannot authorize a
memory event. `stage_progress` needs a successful continuation and
`sexec` alone does not constrain the bytes returned by memory.

[Five controls](request_controls.json) change the pointer by one byte,
claim X1 holds the source pointer, change the descriptor to a load,
substitute 2 for the overflow marker, and claim sampling starts idle.
[The checker](request_controls.py) reconstructs each changed statement,
requires the type error at the intended proof line and rejects unrelated
failures. A timeout leaves that control open.

### Next gates

1. Prove the guest reaches the constructed call state. Refine the input
   loop and the prologue. Include instruction fetch, interrupts, the
   intervening effects of `__InstructionExecute` and `__CycleEnd`. Show
   the cycle reset reaches decode and the choice provider meets its contract.
2. Start with the first STP word in [`save_rest`](SailFirst.v). Follow
   `AArch64_MemSingle_set__1` through the alignment and tag checks. Show
   that address translation and permissions allow the intended write,
   that the access completes without a fault, and that the resulting state
   satisfies the next word’s premises. Cover STP/LDP, the reporter store, return
   target and all wrapper loads and stores. Prove unchanged memory outside
   the allowed footprint.
3. Refine startup, console and exit against executable steps. Connect the
   SPT loader, stack, command line and full-write assumptions to a reachable
   state. Stop at a stated host boundary with a checked termination rule.
4. Discharge or explicitly retain the capture, model-generation and host
   trust assumptions. Require a clean independent replay of the final
   composed theorem before marking the source-to-image milestone complete.

### Work plan for the first eight bytes

For the compiled addition example, keep the two sides of address
translation separate. First inspect the decoder's call to translation,
including its address, descriptor, size and alignment. Then inspect the
actual data event and its reply for each admissible translation result.
Relate that event to the existing byte store, preserving all bytes outside
the word. Keep the obligation to produce such a translation result open
until the model proves it. A successful reply in isolation cannot discharge
that obligation. Carry the same obligations to the second word, location
cell and two reloads before replacing the three summaries.
