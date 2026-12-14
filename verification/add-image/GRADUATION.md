# Checked addition dashboard · 14 December 2026

**OPEN.** The target ranges over all signed I64 pairs. Each pair must
admit a launch of the actual compiled pair.fen. Every permitted execution
must terminate without unexpected writes, faults or effects. Success
requires exact decimal output and status zero. Overflow requires the
complete diagnostic including pair.fen:3:10 and status one.

[captured_live](DecimalLive.v) connects a captured interpreter run to
[wrapper_run](DecimalExecution.v) after the heap initializer returns.
It accepts every register state meeting the return contract and every
memory preserving the command pointer, command bytes, log level and two
diagnostic strings. It derives wrapper readiness from the next loaded
instruction. The proof allows the runtime to modify the heap fields and
stack outside those ranges.

The underlying [matched_source_paths](DecimalMatchedPaths.v) proof
compares the source interpreter and the local application. The wrapper
relation takes a host, registers and memory. Its definition contains no
expected sum, status or output. From a prepared state, the proof constructs
a completed run for every signed pair. All completed modeled runs agree
on the bytes, status register, projected exit, location cell and log level.

The interpreter uses an unbounded stack. The model assumes complete host
writes and successful flat memory replies. It uses instruction fragments,
an abstract console and an exit projection. A relation on completed runs
cannot alone exclude divergent, stuck or faulting executions. Prove boot
reachability, connect the compiler, justify environmental assumptions
and account for every permitted prefix before claiming closure.

## Dependency graph

| Stage | Evidence and missing proof | Owner |
| --- | --- | --- |
| M1, M7 | DecimalLive links captured input to both modeled branches from heap return. Prove reachability and universal architectural termination. | Terra 1, coordinator |
| M2 → M7 | Source.exact_source and Program.local_program cover the fixed schema. Link executable Shen and compiler to the loaded image. | Terra 2 |
| M3 → M4 | DecimalAnsweredStartup and the generated answered_checked_request derive the signed operands from a prepared state. Prove actual startup and quiet-option reachability. | Sol 1, Terra 3 |
| M4 → M5, M6 | DecimalExecution composes the completed wrapper paths. Derive continuous permitted steps including environmental responses and exit. | Sol 4, Sol 5 |
| M5 → M7 | DecimalSuccessRun covers the digit loop through the projected exit. Establish boot reachability and architectural coverage of the formatter. | Sol 2 |
| M6 → M7 | DecimalReporterRun and DecimalDiagnosticRun connect the reporter, scan and exit. Connect the full diagnostic path to every permitted execution. | Sol 3 |
| M7 → M8 | Fresh replay, transitive assumptions, semantic negative controls and independent review remain open. | Sol 6, Terra 4 |

## Review and replay

At dcd0a36, the in-range and overflow call proofs passed incremental
`coqc -time -q` and `coqchk -silent -norec` checks with retained imports.
At that checkpoint the parser and reporter specializations were still drafts. The call proofs
start with operands already in registers at PC 0x102a44.

The historical checkpoint af30007 records incremental evidence only. No
independently qualified application commit exists. See assumptions.json
for prior module reports. The local process requires an unbounded stack
profile and full host writes. The constructed wrapper state needs a proof
of reachability from launch. A host witness alone cannot establish these
environmental guarantees.

Terra 4 rejected the first statement because an arbitrary execution record
could exclude faults by construction and the theorem assumed its conclusion.
The first compile attempt failed on imports and syntax. Redundant drafts
were removed. No clean_obligations.json entry has been closed by this work.

For inputs (0,0), native.py and Application.report_good specify 64 ASCII
zeroes. Canonical decimal zero has one byte. Changing the statement to
decimal alone would contradict the retained success path.

## Incremental results

The four current sources matched the copies compiled with the locked
Coq toolchain in build/add-image/build/final. An additional coqchk pass
using -norec on each new module exited zero. This trusts the retained
dependency objects. ParserBridge and StoreBridge are closed under the
global context. Graduation and DispatchBridge report sig_not_dec,
sig_forall_dec and functional_extensionality_dep. Independent justification
of that inventory is pending.

* graduation_process gives a valid sample layout, host existence and both
  quiet_process and wrapper_pair results for every full-write host. The
  abstract observation still needs to be derived from the actual final RAM.
* ParserBridge derives parse and register order from request_buffer.
* StoreBridge preserves the input pointer, request and diagnostic strings
  across the quiet log update and saved link.
* DispatchBridge establishes existence and uniqueness of the dispatch
  successor given branch mode, PC and instruction encoding.

The zero counterexample is retained in native.json, runs[0]. All eight
source hashes matched on this review. No fresh guest execution is claimed.

For a recursive check of these modules against the retained build, run
from the checkout root with the Docker context containing the pinned
Ubuntu image. This stronger replay remains pending.

```sh
DOCKER_CONTEXT=orbstack python3 -B verification/add-image/check_graduation.py build/add-image/build/final
```

## Decimal image · 14 December 2026

The decimal profile uses canonical signed base ten, ASCII minus only for
negative values, one zero byte character for zero and no trailing newline.
The request remains the same two 64-bit fields. The overflow output remains
the two original writes. The assembly uses unsigned division of the
magnitude, so the magnitude of the most negative value fits a register.

With the locked JIT and Solo5 image from README.md and fresh output paths,
run from the repository root

```sh
python3 -B verification/add-image/native.py build/pair-decimal --decimal --replay
python3 -B verification/add-image/native.py build/pair-binary --replay
```

Both replays passed ten cases. The new decimal.json and original native.json
agree on the artifact, typing, emitted program, operand binding and model
runs. The executable differs. The longer wrapper moves fenrir_entry,
Lposition10 and fen_set_location by 32 bytes. Re-establish the image
and instruction proofs for those addresses before using them for M5 or M6.
Graduation.v still refers to the original binary profile.

DecimalDigits.v passed coqc and coqchk -norec against retained dependencies.
The signed_digits_exact and format_signed_exact results are closed under
the global context. They prove reconstruction, the 20-byte bound and the
equivalence of a bounded backwards digit store model to decimal_output.
The model uses mathematical integers. Its correspondence to the linked
CNEG, UDIV, MSUB, stores, branches and console write is OPEN. The initial
four-module recursive replay began before this module was added.

## Decimal local process · 14 December 2026

[decimal_local_process](DecimalGraduation.v) is the current decimal
composition result. For each I64 pair it supplies a valid launch and a
full-write host, then quantifies over all valid local layouts, full-write
hosts and initial scratch values. It combines the source schema, executable
Búri driver, checked call interpreter, decimal output or complete diagnostic,
and the quiet exit syscall observation. The environment still requires
stack_limit P = None. The loaded instruction check in paths_loaded covers
the success and overflow call paths, including the location setter.

Reproduce with a newly replayed decimal native directory and retained
compare_option_replay dependencies

```sh
DOCKER_CONTEXT=orbstack python3 -B verification/add-image/check_decimal.py \
  build/add-image/build/final build/pair-decimal
```

The first attempt failed because the draft imported the binary application.
The corrected proof used a distinct decimal application and the full
98,808-byte ELF. The first 14 modules and then DecimalGraduation passed
coqc and coqchk -norec in decimal_l9hoipyg. All 15 sources matched the
replay generator afterwards. Both top-level proofs printed Closed under
the global context. The checker rejected the binary receipt.

The wrapper proof checks the 57 words and branch destinations. The
application still models the parser and formatter by functions. Derive
their behavior from the instruction semantics, including actual stores
and writes. Relate the launch to startup and the exit to the returned RAM.
The local result does not establish universal architectural termination,
the compiler implementation correspondence or M8. The older binary
Graduation.v and its replay are separate evidence.

A second combined incremental run in decimal_fbhbvj93 passed all 15
modules including paths_loaded. The generated controls failed as intended.
Changing MOV X4,#10 to MOV X4,#9 disagreed with the ELF bytes, changing
the column to 11 broke diagnostic equality and demanding binary output
broke the success conclusion. These test the binding and observation
statements. They do not establish the architectural loop refinement.

### Architectural decimal refinement

DecimalWords and DecimalDivision passed separate incremental coqc and
coqchk -norec checks in decimal_l9hoipyg. The replay command above now
includes both. DecimalWords checks the Sail decodes of the magnitude,
unsigned division and multiply-subtract words at wrapper indices 26–28.
DecimalDivision proves that Sail's real quotient rounded toward zero equals
Z.div for nonnegative dividends and positive divisors. The former reports
sig_forall_dec, sig_not_dec and dependent functional extensionality. The
latter reports sig_forall_dec and dependent functional extensionality.
These come through the Sail and real number libraries and require review.
Next derive the register updates for every permitted choice of Sail's
undefined intermediate value, then connect the stores to store_digits.

DecimalUdiv.divide_ten passed coqc and coqchk -norec after correcting a
missing bitvector import. It uses reaches_bind and any_int to cover every
legal undefined-integer choice in the Sail division operation. Given R4
equal to 10, the residual operation is X_set of the low 64 quotient bits
to R3. The proof reports sig_forall_dec and dependent functional
extensionality. The actual write, PC increment and establishment of R4
from the linked immediate remain open. The three architectural modules
have separate incremental evidence pending a combined run.

Terra 4 found no circular dependency in the local composition on review
of 480ba93 and 6d37b5b. The reviewer confirmed that the local model still
leaves architectural execution and compiler correspondence open.

### Quotient and remainder · 14 December 2026

The combined run decimal_gw9nyyi3 passed the first 18 modules and three
controls. Four subsequent modules passed coqc and coqchk -norec separately
in decimal_l9hoipyg. DecimalTen establishes the linked MOV immediate's
register effects. DecimalQuotient and DecimalRemainder establish the exact
successor state and the permitted write list for each decoder. The first
quotient proof attempted a redundant rewrite after simplification. The
corrected proof passed. DecimalPair composes the two decoder operations
with PC advances and proves their unsigned outputs are u / 10 and u mod 10
for every 64-bit u when R4 holds 10, A64 is selected and the branch flag
is clear. The proofs report the same three foundational assumptions as
DecimalWords. This pair lemma alone does not establish the input PC or fetch.

The older recursive replay graduation_srnjop62 finished with exit zero
for ParserBridge, StoreBridge, DispatchBridge and Graduation, including
their retained dependencies. This is binary-profile evidence. It does
not qualify the decimal application or a clean build.

DecimalFetch.digit_pair_exact passed incremental coqc and coqchk -norec.
The first attempt needed the register lookup law to establish the cleared
branch flag. Given A64 mode, PC 0x102a64 and R4 equal to ten, the two
instructions fetched from the decimal PT_LOAD view admit an execution.
Every execution in this fragment reaches the same state at 0x102a6c
with quotient in R3 and remainder in R1. This includes clearing the branch
flag and advancing the PC twice. It uses the three DecimalWords assumptions.
The next instruction adds ASCII 48. The proof still needs the loop entry
and the backwards store to establish the formatted bytes in actual RAM.

### ASCII and the pending byte store

The combined decimal_njfpx487 replay passed through DecimalFetch, including
the three controls. Four further modules passed separate incremental checks
in decimal_l9hoipyg. DecimalAscii and DecimalStore establish arithmetic
through the ASCII addition, then fetch and decode STRB at both the digit
and sign sites. They report the three DecimalWords assumptions.
DecimalIssue covers the legal choices and descriptor creation under
user_branch and labels up to the pending Mem_set and writeback continuation.
The proof required specializing the fixed opcode fields before the constraint
choice. It reports sig_forall_dec. DecimalFrame proves the backwards store
model matches the decimal output for all signed inputs and preserves
all memory outside the written suffix, closed under the global context.
The RAM model update must still be derived from all permitted successful
architectural replies. No memory reply is assumed by issue_byte.

DecimalByte.store_preserves_suffix passed incremental coqc and coqchk
-norec with no reported axioms. Explicit unsigned bounds resolved an
initial arithmetic tactic failure. For a positive cursor and byte-valued
R1 it relates the actual pre-indexed address and truncated data to the
one-byte update in DecimalFrame. This is a theorem about the effect of
that update. Proving Mem_set performs it is still open.

### Decimal memory response

The decimal_writeback incremental build strengthened DecimalIssue to
plain_gpr using plain_access, then rechecked DecimalByte. DecimalReply
and DecimalWrite passed coqc and coqchk -norec. An initial ambiguous
write_reg exception type required an explicit M unit annotation.
The response proof reports sig_forall_dec. The decoder proof reports
the three assumptions listed for DecimalWords.

decimal_write_exact establishes the exact updated RAM and R5 for all
OutputRun executions of the STRB decoder under ready_at and an address
in the existing 64-byte result window. It also proves existence by the
reverse implication. OutputRun permits legal choices and successful
one-byte write replies. Its error branch is outside this policy.
The proof reuses result_store to derive the translation and actual request
before applying that policy. Justification of this environment for all
permitted launches remains open.

### Loop control

DecimalMove and DecimalInduction passed separate incremental compiler and
kernel checks. The first proves the fetched MOV X2,X3 at 0x102a74, with
the same three assumptions as DecimalWords. The second is closed under
the global context. It uses induction over the actual formatter fuel and
an inductive termination judgment that requires progress and covers every
successor. Rocq rejected an initial non-positive conditional definition.
The checked version uses implications for both branch outcomes. Applying
it requires a complete single-iteration proof, including the actual branch.

The decimal_6iz12osg check rejected changed inputs after DecimalIssue was
strengthened while it was running. Its results are excluded. The follow-up
run decimal_fkm3adwy uses a frozen archive of 7cd94f6.

The frozen 7cd94f6 replay exited zero through DecimalWrite, including
the three negative controls. It reused compare_option_replay dependencies.
DecimalBranch and DecimalTurn subsequently passed incremental coqc and
coqchk -silent -norec in decimal_control. Their sources match the checked
copies. The branch proof handles both outcomes at 0x102a78. The turn
proof preserves readiness and the buffer cursor and determines the next
PC from the quotient moved into R2. The initial proof left the branch
flag lookup unreduced. Explicit boolean reduction before a second
register simplification discharged it. The same three Sail assumptions
remain. These results cover the two control instructions only.

### Continuous magnitude loop

DecimalCommit, DecimalEmit and DecimalLoop passed incremental coqc and
coqchk -silent -norec in decimal_writeback. The initial store composition
exited unsuccessfully after the outer observer timed out. Explicit decoder
arguments and local opacity kept reduction bounded. The subsequent error
exposed the modulo 256 in FrameBytes.store. The proof now uses the byte
range to identify that store with the OutputRun update.

Each body_step threads registers and RAM through UDIV, MSUB, ADD, STRB,
MOV and CBNZ. loop_complete proves progress and inductive termination for
every successor of this relation. It preserves the original R6 and proves
the accumulated suffix and frame up to the sign test. The relation uses
DecimalLoaded for instruction fetch and OutputRun for successful stores.
An independent architectural execution still needs a refinement proof
covering all permitted choices and excluding faults and divergent prefixes.

DecimalMagnitudeLoop also passed incremental coqc and coqchk -silent
-norec in decimal_writeback. magnitude_loop discharges the store_digits
premise for every I64 value, with at most 19 magnitude bytes. Its initial
R5 is caller_slot. allocated_suffix shows the frame for up to 20 bytes
fits the 32-byte allocation ending at that address, within the wider
64-byte translation window. The same three Sail assumptions remain.
Establishing that R5, stack allocation, R6 and magnitude at entry from
the actual prologue and executing the sign and send paths remain open.

### Negative sign store

DecimalMinus and DecimalPrefix passed incremental coqc and coqchk
-silent -norec in decimal_minus and decimal_writeback respectively.
Word 34 loads ASCII 45 into R1. Word 35 is the identical pre-decrement
STRB encoding as word 30. sign_store_fetch checks its own PC and is
closed under the global context. prefix_minus_exact composes these
instructions from PC 0x102a80 to 0x102a88 for every suffix of length
at most 19 under the same store policy and three Sail assumptions.
The sign test deciding entry into this path is a separate obligation.

### Formatter entry

DecimalBuffer, DecimalCursor, DecimalSaveSign, DecimalSetup and
DecimalReserve passed incremental coqc and coqchk -silent -norec in
decimal_writeback and decimal_minus. The checked cursor decoder uses
destination X5 and source SP with sp0 derived from ready_at. The
initial draft reversed the operands and omitted sp0.

reserve_exact proves progress and the postcondition for every execution
of words 21 through 24 starting at 0x102a4c with SP_EL0 = caller_slot.
The resulting SP_EL0 is 32 bytes below the caller slot. R5 equals the
slot, R4 is ten, and R6 and R0 both contain the incoming result at
0x102a5c. The same three Sail assumptions remain. The preceding return
and success branch still need to establish this entry state.

The frozen 8b4b952 check in decimal_sg7xtocq passed all 38 modules
through DecimalMagnitudeLoop and rejected WrongDivisor, WrongOutput
and WrongSite. It used the existing compare_option_replay dependencies.
This result predates the minus path and stack setup.

### Comparison and magnitude

DecimalCompare, DecimalNegate, DecimalSignBit, DecimalFlags and
DecimalAbsolute passed incremental coqc and coqchk -silent -norec
in decimal_minus. The decoder proofs for CMP and CSNEG retain the
three Sail assumptions. The flag and magnitude arithmetic proofs are
closed under the global context. CSNEG uses SPESampleInFlight = false.
The CMP result has N equal to bit 63 and V clear, so comparison with
zero selects the correct half of CSNEG. The low word of the negation
represents the unsigned magnitude even for the minimum signed value.
The initial proof attempted to reason about an unrestricted Sail bit,
including BU. The checked proof derives that bit from a boolean.

### Continuous formatter

DecimalPrepare, DecimalEntry, DecimalSignWord, DecimalTestFields,
DecimalSignBranch, DecimalSelect and DecimalFormatted passed incremental
coqc and coqchk -silent -norec across decimal_control, decimal_minus
and decimal_writeback. The sources match the checked copies. The final
theorem reports the same three Sail assumptions as DecimalWords.
The first sign branch attempt timed out at the observer and the
container later exited 1. Unrestricted reduction of the decoder fields
used over 5 GiB and was stopped. Checking the five fields separately
and using the resulting execution equation succeeded. Rocq rejected
recursion through a conjunction projection in continue_loop. Destructing
the successor evidence first exposed the structural decrease.

formatter_from_success starts at 0x102a4c with a ready A64 state,
SP_EL0 at caller_slot and the encoded signed result in R0. It proves
progress through words 21–26 and termination of every modeled digit
loop, followed by sign selection and an optional minus store. At
0x102a88 the suffix contains exactly decimal_output z. RAM outside
the allocated 32 bytes is unchanged. This is a memory postcondition.
It does not establish a console observation. Carry SP_EL0 through the
loop before proving the length passed to the console. Launch through
success entry, coverage of arbitrary permitted execution prefixes and
the separate overflow and exit obligations remain open.

### Stack preservation

The eight modules from DecimalTurn and DecimalEmit through DecimalFormatted
were strengthened and rechecked in decimal_sp using coqc and coqchk
-silent -norec. enter_digits_exact derives the allocated SP. Both branch
outcomes, all iterations and the optional prefix preserve it. send_ready
now retains SP_EL0 = caller_slot minus 32 as an unsigned equality.
No additional premise is required by formatter_from_success.

### Console request and host reply

DecimalLimit, DecimalPointer, DecimalLength, DecimalCount, DecimalArguments,
DecimalConsoleCall, DecimalPayload, DecimalConsoleRoute, DecimalWriteRequest,
DecimalHostReply, DecimalSendPayload and DecimalSend passed incremental
coqc and coqchk -silent -norec in decimal_minus, decimal_control and
decimal_sp. All twelve generated or copied sources matched inputs().
The first console call proof missed the PC premise after clearing the
branch flag. The corrected proof supplies both direct mode and PC.

check_decimal.py specializes the existing console proof templates.
Every fetch on this route including the write boundary uses DecimalLoaded.
request_exact covers words 36–39 and the console stub to the host call.
R1 receives the result pointer and R2 receives the exact length at the
write boundary. The payload has 1 to 20 bytes. A short write cannot
produce it. A full-write host produces it exactly once per modeled
reply and preserves RAM. This host restriction needs separate launch
justification. The same three Sail assumptions remain.

### Release and exit

The three DecimalRelease modules and six generated modules from
DecimalRuntimeReturn through DecimalQuietWrapper matched the checked
sources in decimal_control and decimal_minus. Incremental coqc and
coqchk -silent -norec passed in both directories. The release now adds
32, clears R0 and jumps to the decimal wrapper's restore at 0x102ad4.
The return at 0x102ad8 uses the shared RET semantics with a fetch from
the decimal image. DecimalQuietWrapper uses the decimal exit projection.
The projection computes the exit slice with log level zero. Its input
still needs to be connected to startup. These proofs retain the same
three Sail assumptions. The combined decimal replay has a 90-minute
observation budget for the enlarged module set.

### Decimal success and host response boundary

The incremental decimal_sp replay passed coqc -time -q for DecimalObserve.v
and DecimalSuccess.v followed by coqchk -silent -norec DecimalObserve
-norec DecimalSuccess with the same three Sail foundations. Starting at
0x102a4c with an I64 result in R0, ready state, A64 encoding, caller SP
and saved runtime link, decimal_success proves progress and termination
of the modeled loop, exact decimal bytes under full_write and progress
through the quiet zero exit. DecimalDispatch, DecimalReturn and DecimalTotal
also have individual compiled objects. The last defines an inhabited,
universal choice and successful byte-write judgment. The combined replay
is pending. Launch reachability, overflow composition and coverage of all
permitted architectural prefixes remain OPEN.

Run the bounded host check from the repository root with
`nix --extra-experimental-features 'nix-command flakes' shell .#maude -c python3 verification/add-image/check_host_replies.py build/graduation-decimal-2/image`.
Maude 3.5.1 exhausted 1,066 terminal cases for the manually modeled
decimal.S calls. The script checks the image and wrapper hashes and
compares the entire terminal set with independent enumeration. Decimal
lengths range from 1 through 20. Overflow requests 15 then 46 bytes.
Negative replies form one class. Only 21 cases deliver all bytes.
The other 1,045 include a zero-byte reply for decimal zero with status
zero and a complete header followed by an error with status one and no
location. This supports retaining full_write. The abstraction assumes
each call returns, tracks only counts and status, and provides no
architectural or liveness proof. No Maude dependency enters kernel replay.

### Short writes and zero status

DecimalShort.short_zero_exit lifts the bounded finding to any signed I64
reply less than the decimal request length. Given send_ready and the
saved runtime link, a constant reply host admits a modeled write path
with the wrong chunk followed by release progress to zero_exit. The
proof keeps the same request, constructs the alternate console_reply
and checks the console return and release. It assumes neither full_write
for the alternate host nor that a deployed host behaves this way.
The exact requirement is full acceptance on reachable requests. The
existing full_write for all requests of at most 64 bytes is sufficient
and stronger. This is a conditional counterexample outside that contract.

Incremental decimal_sp replay passed `coqc -time -q DecimalShort.v`
and `coqchk -silent -norec DecimalShort` with the three Sail foundations
and previously compiled dependencies. Maude is outside the proof chain.

### Dispatch, stores and overflow boundaries

Incremental decimal_sp coqc and coqchk -silent -norec passed for the
following groups, with inherited dependencies and the same Sail foundations.

* DecimalWriteAll, DecimalHeaderCall, DecimalSiteCall, DecimalSuccessDispatch.
  The first dispatch draft failed to expose pc_next. After unfolding it,
  the successful R1=0 branch reaches formatter entry and decimal_success.
  write_all records SEE, InGuardedPage and R5 plus the physical byte
  address and value for every choice and successful RAM response of
  word 30. Applying this stronger judgment throughout the loop is open.
* DecimalHeaderPointer, DecimalHeaderLength, DecimalOne. The correct PC
  for status one is 0x102ad0. It follows the site call at 0x102acc.
* DecimalConsoleRound proves progress, exact payload, stack preservation
  and the return PC for a ready console with a full-write host.
* DecimalStrings, DecimalHeaderEntry, DecimalFailureExit. After exposing
  pc_next in the encoding proof, the three header instructions compose.
  The loaded bytes at app+228 and message yield the prefix and NUL-bound
  site given RAM agreement. The status-one path uses the original caller
  SP directly. It does not perform the formatter's 32-byte stack release.

The two overflow BL modules now come from DecimalConsoleCall.v via
diagnostic_calls. Their proof tokens matched the incrementally checked
drafts after comment and whitespace normalization. Replay of the exact
generated files together with all dependencies is pending. The two writes
still need the intervening site-pointer load and byte scan on this image.

### Two diagnostic writes

DecimalReport passed incremental coqc -time -q and coqchk -silent
-norec DecimalReport in decimal_sp. The first draft needed explicit R30
simplification for the console links. report_header now takes a ready
state at 0x102aa4 through the exact 15-byte write to the resume point
0x102ab0 with the same stack and RAM. report_location takes the site
pointer and length at 0x102acc through the exact 46-byte write and
status-one quiet path. Both quantify over every modeled round and
construct progress under full_write. The intermediate load and loop
must still establish the second theorem's entry conditions. The site
address changed from 0x102b08 to 0x102b28 in the decimal ELF.

### Site load and scan

The 21 generated decimal_scan.py sources matched the incremental inputs.
coqc -time -q passed in three batches, then coqchk -silent -norec passed
for stages 1–12 and 13–21 in decimal_sp. The scan reuses the generic
byte reply and all_scans semantics. It preserves its incoming SP, reads
the linked location pointer at 0x108058, counts the 46 characters plus
NUL in the matching RAM and subtracts one before the call. The negative
control WrongScan substitutes 0x102a94 for 0x102ab4 and failed against
DecimalWrapper.addr 47 as expected. The immutable fetch and successful
memory reply boundaries remain. DecimalFailureDispatch and
DecimalAfterHeader passed the same incremental checks. DecimalPreserve
proves string and link preservation conditional on the spill and slot
frame and is closed under the global context.

### Replay input comparison

Before an incremental replay, run
`python3 -B verification/add-image/check_decimal_sources.py build/graduation-decimal-2 build/add-image/build/final/compare_option_replay --export build/decimal-inputs.json`
from the checkout root. Retain the snapshot separately and repeat with
`--verify` in place of `--export` to compare the generated sources,
module ordering, native receipt, driver and inherited proof objects.
An export and comparison passed at de84219. Local fixture controls
detected source drift, object drift, reversed order, duplication and
omission. A matching snapshot only establishes equality to that snapshot.
Its provenance, the imported Sail libraries and fresh recursive replay
remain independent requirements.

### Conditional source and continuation agreement

The latest conditional result is DecimalFromReturn.decimal_process_from_return.
For each signed I64 pair, given returned_pair and the local model's stack
and host conditions, the same status and chunks appear in the source
process specification and in returned_outcome after every modeled
dispatch. The overflows use all_scans with a decreasing NUL-terminated
trace and an exact concatenation of both console chunks. The in-range
case uses terminates for the decimal loop. Neither judgment proves that
the authored relations cover every permitted architectural execution.

The proof assumes ready registers at 0x102a48 with the correct flag,
caller SP and saved link, plus either the reduced result or the two
diagnostic regions and pointer in RAM. It does not establish their
reachability, the local application's RAM identity or a concrete
process launch. Terra 4 found no circularity and flagged those gaps.
The incremental decimal_sp runs passed coqc -time -q followed by
`coqchk -silent -norec DecimalOverflow -norec DecimalOutcome -norec DecimalFromReturn`.
Early drafts needed SailGuarded.increment and a corrected case split.
The three Sail assumptions persist. Independent recursive replay is OPEN.

### Arithmetic call and return state

The decimal body begins at 0x102af0. The call at 0x102a44 uses BL
0x9400002b. DecimalCallEntry.success_from_call starts at the call with
signed operands in R1 and R0, caller SP, ready A64 registers, the saved
runtime link and full_write. For an in-range sum it derives returned_pair
from the decoded arithmetic and normal return, then applies dispatch and
the decimal continuation through quiet status zero. DecimalCell additionally
identifies the local cell with the eight-byte RAM value at the slot, given
returned_pair and unchanged memory on success. The old cell is taken from
the initial RAM argument. Neither result proves a complete launch.

The decimal_sp incremental coqc and coqchk -silent -norec groups passed
for DecimalBodyTarget, DecimalBodyBranch, DecimalBodyInvoke, DecimalAddCall,
then DecimalBodyRoute and DecimalRestore, then DecimalCell, DecimalInRange
and DecimalCallEntry. Generated inputs matched the checked copies. Early
drafts exposed numeral scope and missing bitvector and next qualifications.
The combined driver includes these proofs. The previous source snapshot
predates the driver change. A fresh combined replay is still pending.

### Decimal reporter instruction relocation

The incremental decimal_sp checks ran `coqc -time -q` for DecimalMaterialize
and DecimalResume and then `coqchk -silent -norec DecimalMaterialize -norec DecimalResume`.
Both passed with retained imports. The generated sources match the replay
driver byte for byte. Materialization decodes the changed low address word
0x912ca000 and relocated helper call. The return fragments cover the
helper return and final return. The spill, slot write and reload must still
be connected to these fragments. DecimalLinkStrings passed both commands
separately and its assumption report is closed under the global context.
It preserves the loaded decimal header and site across the entry link save.
The full replay and independent audit remain OPEN.

### Decimal parser and prepared state

The first decimal parser run failed at DecimalEndPath.checked_request.
SignedPair.compiled_operands expected the original InputAdvance.command_ready.
Specializing SignedPair and rebuilding EndLoad and EndPath fixed the mismatch.
The first 31 generated files matched the first run exactly. All 34 generated
modules passed incremental `coqc -time -q` and one grouped `coqchk -silent`
with `-norec` for each module. DecimalStartup, DecimalMemory and DecimalPrepared
also passed individual incremental compilation and object checks.

DecimalStartup passes each state reached after the wrapper store and input
read to a continuation. DecimalPrepared.prepared_pair gives a concrete
register and memory witness for all I64 pairs, including the request,
decimal strings, and quiet parse result. This builds a state after option
handling. Proving the runtime reaches that state from launch is OPEN.

### Prepared wrapper through parsed call

DecimalAtWrapper.decimal_wrapper_witness uses prepared_pair, the startup
continuation and DecimalParsed.parsed_arithmetic. For all I64 pairs under
full_write it starts at the runtime call at 0x1000ec. It covers both
operands, the checked call, modeled success exit or overflow reporter
entry, and preserves the diagnostic strings across the wrapper save.
This is a witness at a constructed post-option state. It still needs
architectural coverage of each stage and reachability from boot.

Incremental `coqc -time -q` passed for DecimalParsed and DecimalAtWrapper.
`coqchk -silent -norec DecimalParsed -norec DecimalAtWrapper` passed with
retained imports. Both assumption reports contain sig_not_dec,
sig_forall_dec and functional_extensionality_dep. No independent full
replay is claimed.

### Reporter save, source location and return

The incremental decimal_sp runs passed `coqc -time -q` for DecimalSpill,
DecimalStoreSite, DecimalHelperReturn and DecimalReload, and
`coqchk -silent` with `-norec` for each of those modules. Generated sources
match the driver. The helper proof originally unfolded the old fetch
definition during simplification. That run was stopped and the corrected
decimal fetch passed. A naming conflict in the store proof was resolved
by qualifying TotalEffects.total.

The proof now takes the parsed reporter entry conditions, accounts for
the two-word spill, materializes the relocated message and stores its
pointer, follows the helper return and reloads the saved pair. The final
return lemma preserves readiness and instruction encoding. The shared
word_ok predicate still uses the earlier image layout for global writes.
DecimalStoreSite.decimal_slot_bytes checks the corresponding decimal
segment permission and initial byte at each of the eight slot addresses.
This is local stage evidence. Architectural coverage remains OPEN.

### Source and wrapper observations

Incremental `coqc -time -q` passed for DecimalReporterEnd, DecimalPaths and
DecimalSourcePaths, followed by `coqchk -silent -norec DecimalReporterEnd -norec DecimalPaths -norec DecimalSourcePaths`.
The final assumption report lists sig_not_dec, sig_forall_dec and
functional_extensionality_dep. Terra 4 reviewed the statement and
confirmed that reporter_end is derived from report_start. The local
verdict selects a case of the modeled observation. This leaves universal
machine coverage open. The decimal replay budget is now four hours for
182 modules, object checking and negative controls.

### Quiet argument comparison and memory handoff

The frozen replay of 88a48ac passed using a Git archive and retained
compare_option_replay imports. All 182 source and object digests matched
the recorded run, and the preflight snapshot verified after replay.
WrongScan, WrongDivisor, WrongSite and WrongOutput failed as expected.
This replay used `coqchk -norec` and trusts inherited objects.
The following work is newer than that snapshot.

DecimalQuietCopy checks the linked instruction words and the two
overlapping loads and stores of the quiet literal at the byte level.
DecimalOptionMatch proves exact agreement in a single memory containing
the 143-byte command and stack copy. DecimalQuietCompare evaluates a
147-step register projection of the linked strncmp path for the 13-byte
match. This model takes the call return address and two bounded byte
windows as fixed inputs. DecimalOptionRun matches the separator, uses
the decimal-linked setter and proves the wrapper preconditions after
publishing the suffix pointer. DecimalOptionRam preserves the request
and diagnostic strings in this memory.

Incremental compilation and grouped object checks passed for
DecimalQuietCopy, DecimalOptionMatch, DecimalOptionRam, DecimalQuietCompare,
DecimalQuietSetter and DecimalOptionRun with retained imports.
The local comparison and quiet_to_prepared reports are closed under the
global context. The byte copy, selection of the call, creation of the
stack frame, intervening runtime calls, publication of the pointer and
the caller register state still need continuous architectural execution.

## Matching observations and wrapper startup

Incremental `coqc -time -q` and `coqchk -silent -norec` passed with retained
imports for DecimalClassified, DecimalFinalFrame, DecimalMust,
DecimalMustStartup and DecimalMatchedPaths. The manifest order and
retained source comparisons passed for the newly listed files.
The four DecimalMust reports are closed under the global context.
The composed theorem reports sig_not_dec, sig_forall_dec and
functional_extensionality_dep. These results do not qualify the full
application. The separate replay of 88a48ac predates these changes.

## Dispatch memory and Sail traces

[wrapper_ram_paths](DecimalRamPaths.v) gives both branches the same
dispatch memory expression used to check the application slot. The normal
branch retains the saved link RAM as the argument to dispatch. On overflow
[reporter_must](DecimalMustReporter.v) threads the spill, location store
and reload through the decoded instructions. Their final memory must equal
the reporter's computed bytes. The intervening register fragments and
parser still use the existing segment relations.

[all_ram_traces](DecimalRuns.v) gives a witness for each successful
universal instruction judgment. Every modeled run satisfies its postcondition
and has a matching pure Sail trace with sequential register reads.
The trace theorem is closed under the global context. Terra 4 reviewed
the composition and identified the remaining coverage obligation.
The actual environment must justify the allowed RAM replies and legal
choices. A register-consistent Sail trace alone permits arbitrary memory
answers. No application commit has passed independent qualification.

Incremental compilation and nonrecursive object checks passed for
DecimalRuns, DecimalMustReporter, DecimalRamPaths and the revised
DecimalMatchedPaths with retained imports. Manifest ordering and retained
source comparison passed. The composed assumption report is unchanged.

## Instruction-level input and output

[argument_read](DecimalMustDigit.v) covers a selected bit position or the
terminating byte under the request buffer and cursor premises. Every
modeled RAM run gives the exact digit register and unchanged memory.
[formatter_write](DecimalMustWrite.v) gives the exact stored state and
updated byte memory for a valid formatter address. Both include existence.
Incremental compilation and nonrecursive object checks passed with
retained imports. A proof for each instruction under its local premises
still needs composition over the parser and formatting loops.

## Búri execution replies

[answered_all](DecimalReplies.v) relates an instruction proof to the
upstream sequential execution relation. It constructs a run and proves
the postcondition for every result with legal choices and successful
flat memory replies. The reply condition leaves other events unrestricted.
The instruction proof excludes unsupported events. The report is closed
under the global context.

[prepared_runs](DecimalAnsweredStartup.v) establishes existence and
universal continuation from the prepared wrapper. The input load consumes
the memory produced by the link store. Both are decoded Sail operations
with those reply conditions. The startup call and PC updates retain their
fragment definitions. Incremental compilation and nonrecursive object
checks passed for both modules. The initial register file, host responses,
address mappings and arrival from boot still need justification.

## From the prepared call to the projected exit

[wrapper_run](DecimalExecution.v) composes four relations. The witness
includes the actual intermediate registers and memory at each boundary.

1. [Startup](DecimalAnsweredStartup.v) calls the wrapper, saves the link and
   reads the input pointer. The byte reads in [the generated
   parser](decimal_parser.py) use the same Búri reply policy for both
   operands and the trailing zero. If a read changed memory, read_reply
   would allow any next register state. The uniqueness argument uses the
   proof of unchanged memory for each reply. The first generator attempt
   omitted load_fields and failed to typecheck against the new relation.
2. [Arithmetic](DecimalCallRun.v) uses the fetched instruction after the
   shared opening to rule out a competing branch. [The reporter](DecimalReporterRun.v)
   passes the actual registers and memory between its spill, location store,
   reload and two returns.
3. [Terminal execution](DecimalTerminal.v) uses distinct first instructions
   to separate success and diagnostic delivery. On success the loop may
   stop only when its branch permits it. On failure the diagnostic scan
   recovers the bytes through the terminating zero.
4. [The return](DecimalAnsweredExit.v) reads the saved link from the output
   memory. The result includes the exact concatenated bytes, R0 and the
   observation of the quiet exit slice. The final slot and log level match
   the application. This is a projection of exit behavior.

Terra 4 reviewed the modeled composition. There is no independent sign-off
on the full theorem. The next proof must account for permitted prefixes,
including fault and environmental behavior outside these fragments.
The reachability and executable source correspondence gates remain open.

The three new mutation checks ran against retained imports. WrongRAMReply
changed the read value by one, WrongReadPosition selected the following
byte and WrongByteUpdate claimed the store left RAM unchanged. Rocq rejected
each at the corresponding equality. These tests supplement the image,
site and output controls. The frozen replay of 88a48ac contains
only the earlier controls.

Incremental `coqc -time -q` and `coqchk -silent -norec` checks passed for
the ten changed modules from DecimalAnsweredParser through DecimalMatchedPaths
in the 209-module manifest. Fresh export and verification agreed on source
hashes, order and retained imports. Both execution_result and
matched_source_paths report sig_not_dec, sig_forall_dec and
functional_extensionality_dep. The checks trust the retained dependencies.

### Continuations from every parser prefix

The prepared wrapper proof now accepts any register state satisfying
`decimal_prepared`. [DecimalProgress](DecimalProgress.v) fixes the actual
startup result and any prefix of the parser transitions. Every remaining
parser choice can continue to a call, and each completed call has a terminal
continuation. This leaves boot reachability and coverage of architectural
steps outside the modeled relations open.

The incremental check recompiled DecimalAnsweredStartup, DecimalAnsweredCall,
DecimalExecution, DecimalProgress and DecimalMatchedPaths and ran
`coqchk -silent -norec` on the group. The 210-module source manifest passed
export and verification. The assumption policy now checks 17 reports across
five modules. The first 11 are closed. The other six list sig_not_dec,
sig_forall_dec and functional_extensionality_dep. The retained rejection
logs for WrongRAMReply, WrongReadPosition and WrongByteUpdate match their
current mutations. This check reused imported objects.

### Fresh interpreter readback and formatter termination

[captured_wrapper](DecimalCaptured.v) now uses both the initial interpreter
state rendered from JSON and the function store restored from the packet.
[readback_injective](DecimalOperands.v) separates the two input positions
even when the sum cannot distinguish them. [wrapper_finite_digits](DecimalFinite.v)
excludes an infinite stream of continuing formatter iterations after every
modeled startup, parser segment, call and digit entry. It uses the successor
branch and the actual memory carried by the loop.

The 0.18 comparison passed incremental kernel checks of CaptureWire,
LivePacket, LiveInitial, DecimalFinite, DecimalCaptured and DecimalOperands.
The readback equality and operand lemmas are closed. The formatter and
wrapper reports list the same three assumptions as matched_source_paths.
The binary digest differs from the original receipt. The comparison
retains the old receipt and trusts inherited objects. After adding
preflight checks for sys.kl, writer.kl and core.kl, the newly generated
packet, readbacks, checker script and six proof sources matched the checked
run byte for byte. Mutating any one of those kernel files was rejected.

This discharges readback identity within the captured interpreter model.
The JIT capture boundary, the correctness of production compilation, native
boot, and coverage of faulting and incomplete architectural runs remain open.

### From heap return to the wrapper

[DecimalBootMove](DecimalBootMove.v) checks the loaded move at 0x1000e8,
including its Sail decode, permitted register writes and successor.
[DecimalBootJoin](DecimalBootJoin.v) proves that the heap-return register
contract is inhabited. For every state satisfying it, the move can run
and every successor satisfies the wrapper contract on the published RAM.
The input pointer comes from X20. No assumption about the old X0 remains.
The capture theorem exposes this step before quantifying over prepared
wrapper states.

The two boot modules passed incremental kernel checking together. A fresh
capture then checked the updated DecimalCaptured and DecimalOperands with
the already checked boot and formatter objects. The heap-return witness
is closed and the step to wrapper readiness uses the three assumptions
listed above. The witness establishes consistency of that intermediate
state. Reachability through runtime initialization remains open.

### Runtime memory at heap return

[DecimalRuntimeFrame](DecimalRuntimeFrame.v) transports readiness to any
memory preserving the five wrapper read ranges. It proves preservation
for the three modeled heap-field stores and for stores entirely above
the command buffer or between the pointer and the buffer. The frame
allows changes elsewhere. It cannot establish an absence of unexpected
writes. [DecimalFrameControls](DecimalFrameControls.v) proves that a
different pointer stored one word too early violates the frame, as does
clearing the command pointer when it points at the request.

[DecimalLive](DecimalLive.v) uses that later RAM for the move, parser,
digit termination and wrapper observations. The arithmetic verdict and
source configuration stay fixed across the quantified memories and
registers. Success preserves the live diagnostic cell. Overflow sets it
to the message address.

All three additions passed incremental kernel checking with retained
imports. Fresh readback and all eleven capture proof sources matched the
checked stages. The assumption reports matched the declared policy.
The store range lemma and both controls are closed. The move through
live RAM and captured_live use the same three assumptions listed above.
Terra 4 reviewed the composition and identified no circularity. The
outstanding runtime obligation is to derive heap_return and runtime_frame
for the actual same execution starting at the image entry. The independent
clean replay of the complete theorem remains open.

### Heap frame and return instruction

[DecimalHeapStack](DecimalHeapStack.v) proves that the four saved 64-bit
values survive the modeled heap-field writes. [DecimalHeapReturn](DecimalHeapReturn.v)
checks the loaded RET at 0x101a48 and derives 0x1000e8 from X30.
[DecimalHeapBoundary](DecimalHeapBoundary.v) connects those proofs to
captured_live for every state whose restored registers agree with the
saved memory and whose PC, stack and readiness meet the return contract.
The abstract witness proves consistency only.

The four actual pair instructions in [DecimalHeapPairs](DecimalHeapPairs.v)
decode to the shared [frame_transfer](DecimalHeapTransfer.v). The offset
form uses SP+16 and leaves SP unchanged. The post-index load advances SP
by 32. In particular the offset load has tagchecked false, so requiring
the earlier plain_gpr descriptor with tagchecked true would exclude it.
[DecimalHeapReload](DecimalHeapReload.v) handles both descriptor values.
Given the two word-read derivations, alignment and register premises,
heap_load_must covers all modeled replies and proves exact destination
registers and unchanged RAM.

The remaining link is to establish those word reads from the live stack
and execute both loads in sequence to derive reload_boundary. The earlier
stores, runtime calls, entry and complete machine coverage remain open.
The staged kernel checks passed with retained imports. Fresh capture data
and all 17 module sources matched the checked stages. Assumption reports
matched the policy. The byte-frame proof, loaded word identities, reload
tail and consistency witness are closed. The descriptor stage and universal
reload use sig_forall_dec. The Sail decodes, return composition and
captured_live use the three previously listed assumptions.
