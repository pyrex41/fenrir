# Local preservation results

Run the [checked-add rebuild](../decimal/README.md#replay-from-the-checkout-root) first. Keep its working directory, including the Búri archive, installed compiler and compiled objects. The retained JSON files alone cannot serve as the input.

```sh
bin/fenrir prove-sides --from build/checked-add -o build/checked-add/paths \
  --replay verification/extensions/preservation
```

Use the same JIT, runner sources and proof dependencies as the base. Give each invocation a fresh directory directly under the base. The [runner](verify.py) checks the input hashes, captures the installed helpers and emitted text again, compiles the proofs, requires eight closed assumption checks and invokes `coqchk` over the transitive dependencies. A reversed overflow branch must fail for the [expected reason](../extensions/preservation/invert/failure.log). Replaying a [report](../extensions/preservation/sides.json) additionally requires matching identities and outputs.

## Carry lowering

The original [structural checker](../extensions/carry/CarryTerm.v) still rejects the raw special forms and returns residual obligations for the nested conditionals. [Derive](Derive.v) builds Búri Total derivations for literals, conditionals, bindings and argument lists. Primitive steps and recursive calls use the calculus's semantic application rule. The recursive evidence comes from induction on the measured rank. The context is empty.

[Transport](Transport.v) proves `checked_lowering`. For **all** proper finite lists of decimal digits, carry zero or one, and profiles with unbounded stack and heap, the raw and proposed bodies have Total application contracts for exactly the same returned digit list. This includes trailing zeros in little-endian storage. Each store retains its original definition and primitives. Both executions are silent and normal. The proof applies Búri's `deriv_sound` to the lowered body. It covers every recursive case by padding or advancing both arguments. No invocation of the unreachable host error function is assumed. The [direct signed theorem](../decimal/CheckedAdd.v) requires only the unbounded stack premise.

This is a separate derivation for this particular accepted body. The structural checker still cannot turn arbitrary accepted skeletons into proofs. The strings in its obligation list have no semantic force. No general lowering correctness theorem or JIT correspondence follows.

## Three local results

| Proof | Statement | Next obligation |
|---|---|---|
| [Branches](Branches.v) | Captured `tc.same-lengths?` agrees with the counts of all static branch uses. If the prefix and first arm total one use, any selected arm also totals one. | Relate static uses to dynamic handler continuations, including abandonment. |
| [Storage](Storage.v) | Captured Perceus size, byte and slot helpers agree with the C table for arities 1 through 8. Reconstruction in the same class fits. | Prove uniqueness and live-field transfer, including aliases, drops and traps. |
| [AddFlag](AddFlag.v) and [Fragment](Fragment.v) | For every canonical I64 operand pair the sign test on the low word detects exactly signed overflow. Búri's result agrees with the three [captured register-add fragments](../extensions/preservation/Assembly.v) through their first outgoing transfer. | Connect instruction encoding, operand placement and the trap reporter to the full generated program. |

The [capture](emit.shen) invokes the actual register emitter at site 17, with a managed origin of 23. Rocq interprets its literal lines with a local, partial assembly semantics. The inputs are already in x1 and x0. A return or branch to a reporter ends the fragment. The result records the status register, restoration flag and unexecuted suffix, including the managed unwind branch. The proof omits the immediate-add specialization, assembler, linker, instruction-set validation and physical execution. The same capture and translation trust boundary as checked addition applies throughout.
