# Checked addition from source to Solo5

The [goal](../../GOAL.md#next-proof-milestone) is universal over both signed
operands. Use the established Shen semantics and Búri's KLambda contract
calculus. Reconstruct proofs with Rocq. Shen/JIT, THORN, ELF tooling and
native tests supply evidence that requires checking.

## Plan and evidence matrix

| Boundary | Acceptance condition | Status |
|---|---|---|
| Request | One immutable source, parsed and dual-validated, two independent signed words, no performed effects | Open |
| Capture | Prove the selected source and artifact reach the actual checked arithmetic definition and propagate its result through the Shen machine | Open |
| Arithmetic | Búri evaluates captured decimal addition for every canonical signed pair | [Existing conditional theorem](../decimal/README.md) |
| Register call | Decode actual linked words, prove both exits including location, stack, return and frame conditions, connect to arithmetic | Open |
| Architecture | Check instruction effects against Búri's pinned Armv9.4 Sail model and audit dependencies | Open |
| Loaded application | Bind ELF segments, launch, input, runtime, console writes and exit to the observation relation, prove progress and exhibit a valid launch | Open |
| Replay | Rebuild independently and reject changed source, projection, opcode, target and location | Open |

The standalone CLI accepts a single I64. Two independent operands require a
different input contract. Use the existing TC1-D1 tuple request interface with
an empty inferred entry effect set. The declared host capability must be
unused. Keep the ordinary CLI and its input semantics unchanged. The pair
profile must reject every unsupported body before lowering.

Use the same locked Coq 8.18 checker that already checks the decimal proof.
Build the separate Sail dependencies pinned by Búri for that checker.
Record any model axioms separately from arithmetic and local execution proofs.
