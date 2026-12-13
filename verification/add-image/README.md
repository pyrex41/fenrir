# Checked addition from source to Solo5

The [goal](../../GOAL.md#next-proof-milestone) is universal over both signed
operands. Use the established Shen semantics and Búri's KLambda contract
calculus. Reconstruct proofs with Rocq. Shen/JIT, THORN, ELF tooling and
native tests supply evidence that requires checking.

## Plan and evidence matrix

| Boundary | Acceptance condition | Status |
|---|---|---|
| Request | One immutable source, parsed and dual-validated, two independent signed words, no performed effects | [Pair source](pair.fen), two validators, [ten bounded comparisons](native.json). Universal source execution open |
| Capture | Prove the selected source and artifact reach the actual checked arithmetic definition and propagate its result through the Shen machine | Open |
| Arithmetic | Búri evaluates captured decimal addition for every canonical signed pair | [Existing conditional theorem](../decimal/README.md) |
| Register call | Decode actual linked words, prove both exits including location, stack, return and frame conditions, connect to arithmetic | [Proved in the local model](Call.v) with an abstract frame and global slot |
| Architecture | Check instruction effects against Búri's pinned Armv9.4 Sail model and audit dependencies | Open |
| Loaded application | Bind ELF segments, launch, input, runtime, console writes and exit to the observation relation, prove progress and exhibit a valid launch | [ELF layout](Loaded.v) and [application summaries](Application.v) checked. Architectural memory, bootstrap and process exit open |
| Replay | Rebuild independently and reject changed source, projection, opcode, target and location | [Call](call.json) and [application](application.json) checked. Source translation still open |

The standalone CLI accepts a single I64. Two independent operands require a
different input contract. Use the existing TC1-D1 tuple request interface with
an empty inferred entry effect set. The declared host capability must be
unused. Keep the ordinary CLI and its input semantics unchanged. The pair
profile must reject every unsupported body before lowering.

Use the same locked Coq 8.18 checker that already checks the decimal proof.
Build the separate Sail dependencies pinned by Búri for that checker.
Record any model axioms separately from arithmetic and local execution proofs.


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
