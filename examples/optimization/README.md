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
