# Checked byte scanning

Start with a scanner for comma-delimited decimal fields. The same pass recognizes the HTTP router's path and header value scans. With the locked Shen/JIT and Node, run from the checkout root using a fresh evidence directory.

```sh
mkdir -p build
FENRIR_SCAN=required FENRIR_SCAN_EVIDENCE=build/field-proof \
  bin/fenrir build --target macos-arm64 examples/optimization/fields.fen -o build/field
bin/fenrir verify-scan build/field-proof
build/field 0
```

The result is 16, the offset of the comma. Try `17` for end of buffer and `18` for the checked Bounds trap. Select `FENRIR_MEMORY=gc` for tracing collection. The default layout is RC. Use `--target solo5-arm64-spt` to build a Solo5 guest.

| FENRIR_SCAN | Decision |
|---|---|
| checked (default) | Try the transformation. If validation refuses it, report the reason and retain ordinary lowering. |
| ordinary | Skip recognition. |
| required | Reject the build when no checked scanner can be installed. Check the recorded function names if a test needs a particular loop. |

The [Shen pass](../../backends/arm64/byte-scan.shen) first lowers the ordinary function. It proposes a direct-entry prefix, table and vector interval as data. The [independent checker](../../tools/aarch64/check-scan.mjs) reads the original validated artifact. It resolves the tuple projections, helper arguments, end test and byte read. For each possible byte it evaluates only a limited pure predicate language. The possible actions are return −1, return this index and recur on the same bytes at index + 1. Helper hashes, operand IDs and every decision are recorded.

The checker validates instruction order and exact labels. Non-leaf bytes and indices above length under unsigned comparison, including negative starts, take the ordinary path. A vector load requires 16 remaining bytes. The entire inclusive vector interval must advance. The scalar read requires an index below length. The additions cannot exceed a valid signed I64 length. The fast RC entry requires a borrowed buffer. The emitter checks its inferred borrowing flag and the validator checks the boxed caller and direct-entry shape. Global ownership inference and callers remain assumptions. The header asserts offsets and tag widths in C.

`verify-scan` rebuilds the selected assembly from the supplied ordinary assembly, artifact and proposal. It compares the complete certificate and selected bytes before profile stamping. It does not prove the ordinary lowering, optimizer-wide correctness, assembler, linker or processor semantics. [Evidence and limits](../../verification/extensions/README.md#checked-byte-scans) include mutations and paired timings.

## Checked constructor reuse

Run from the repository root with the locked Shen/JIT. The example gives two parents a reference to the same cell, changes one parent, then observes both.

```sh
FENRIR_REUSE=required FENRIR_REUSE_EVIDENCE=build/shared-proof FENRIR_RC_CHECK=1 \
  bin/fenrir build --target macos-arm64 models/compiler/shared-child.fen -o build/shared
bin/fenrir verify-reuse build/shared-proof
build/shared 0
```

Expect `(tuple true false)`. The second parent must keep the original bit. In [rebuild.fen](rebuild.fen) the maximum I64 input instead traps at addition before the constructor can consume its token. With leak checks enabled, a live object on either return or trap fails the run.

| FENRIR_REUSE | RC lowering |
|---|---|
| legacy (default) | Preserve the existing Perceus policy. It carries no new validation claim. |
| ordinary | Disable hollow-cell pairing throughout the artifact. |
| checked | Emit ordinary and proposed variants. Use the proposal only on acceptance, otherwise emit ordinary assembly. |
| required | Require successful validation. No fallback. Use this in tests expecting reuse. |

The [proposer](../../backends/arm64/perceus.shen) records the rewritten body used by the emitter. The [checker](../../tools/aarch64/check-reuse.mjs) reads the original artifact, ordinary and candidate assembly, and proposed IR. The fragment has an owned argument, one variant per matched type, one or two fields per object, a chain of consumed matches and pure constructor expressions. Pointer fields must move exactly once. The checker follows each hollow token to its destination in the same size class. It checks dynamic reference counts separately at every split, the static and shared alternatives, register clearing, masks, the null-token allocation path and the unwind drops. The parent and child may exchange storage.

The ledger records live drops for each checked arithmetic or allocation trap. The slow split helper and the remainder of the emitter, including scalar computations, register allocation, general control flow and linking, remain assumptions. This validates a restricted ownership rewrite. It does not prove instruction semantics or validate other Perceus optimizations. The optional evidence directory must be fresh. `verify-reuse` independently reconstructs the decision and compares all hashes before scan insertion and profile stamping. Use GC with ordinary mode for a separate behavior comparison. [Cases and paired timings](../../verification/extensions/README.md#checked-constructor-reuse) are retained.
