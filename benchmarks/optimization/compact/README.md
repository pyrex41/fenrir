# Compacting a validated region

This pass applies only after a successful [scalar region check](../../region/README.md).
The [proposer](propose.shen) scans tokenized assembly in Shen and records disjoint
windows in the original line numbering. Tokens do not authorize rewrites. The
[checker](check.mjs) re-reads the exact assembly, checks the operands and
reconstructs each replacement.

| Rewrite | Premises |
|---|---|
| Adjacent loads to LDP | Same base, distinct destinations, consecutive aligned field offsets, first load leaves the base intact. The input region only reads these fields from initialized immutable values. |
| Register or Boolean choice to CSEL or CSET | One zero test, one move in each arm, common destination, no additional edge into the alternative, same join. The newly written flags are dead. |
| Remove unconditional jump to next label | Preserve the exact destination immediately after the jump. |
| ADRP and ADD to ADR | Same register, same byte label and relocation pair, literal in the same text section. The region size bound and fixed-size directives put the literal within the signed 21-bit displacement. Constructor constants can use other sections and remain unchanged. |

The [image selector](image.mjs) reconstructs the complete baseline region from
the typed artifact, unmodified ordinary assembly, original proposal and bitset
evidence. A failed base check cannot authorize a compact result. An invalid
optional window retains the exact previously checked region. The outer
`verdict` records region acceptance. The separate `outcome` records compaction.
A failure at runtime still restores the original scalar argument and starts
ordinary execution.

Use `FENRIR_COMPACT=checked` (the SPT default), `ordinary` (keep the validated
region) or `required` (refuse a missing or invalid compaction). This control
applies to standalone region builds. Set `FENRIR_REGION=ordinary` to disable
the entire region. To require both transformations and keep a replayable
decision, set `FENRIR_REGION=required FENRIR_COMPACT=required` and give
`FENRIR_REGION_EVIDENCE` a fresh path. Run `fenrir verify-region DIR`.
The ordinary input and the native runtime remain trusted. No runtime
performance or instruction-set theorem follows from the receipt.

The diagnostic reproduces the old installed inputs on both targets and times
100,000 rounds to isolate the pass. The installed scorecard retains its own
original repetition counts and reference programs. Run under the locked
toolchain with the stock Solo5 image and new output directories.

```sh
export FENRIR_BENCH_CPU=1
python3 benchmarks/optimization/compact/run.py build/compact
python3 benchmarks/optimization/compact/cases.py build/compact-cases
python3 tests/optimization/replay-compact.py
```
