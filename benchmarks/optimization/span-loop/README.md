# Short length-prefixed keyed folds

[Shen](propose.shen) proposes a fast path for a pure, direct tail loop over flat bytes, grouped by a one-byte key. The input records use a big-endian two-byte size that includes the key. The recognized family maintains one, two or four owned group roots. The key domain and width of each partition must be powers of two. This is a restricted loop rule. It does not generalize to arbitrary parsers, shared updates or external callbacks.

[The checker](check.mjs) first validates the [scalar record](../fields/README.md), [parent](../path/README.md) and [sum](../sum/README.md) dependencies against the actual typed artifact. It then reconstructs the complete iteration through the tail call. It checks every eligible byte key, including the update's arguments, the routing of unchanged roots and the two cursor increments. It validates all code in the proposed prefix and the RC adapter. This argument relies on the ordinary direct-call ABI and runtime representation. It is translation validation, with no machine-checked whole-loop preservation claim.

## When the shortcut can run

* The bytes must be an immortal flat external leaf, with length below 2³¹ and a nonnegative initial index below that length. The loop requires at least eleven readable bytes at the current index. This covers all header reads and the eight-byte unaligned payload load.
* Only payloads from one through eight bytes are selected. In little-endian order, shifting the loaded word left by `(-8 * payload_size) mod 64` discards unused high bytes. For size eight the shift is zero. The unsigned byte reduction fits in 16 bits. Starting at zero, every prefix sum fits in signed I64.
* The record consumes a positive byte count. If the final checked offset fits, the intermediate offset after the three-byte header also fits. Neither the cursor nor the offset advances before the update succeeds.
* A unique parent and child, correct tags and all checked arithmetic are required. A decline restores the arguments for the **current** iteration and enters the original body. Completed records stay committed exactly once. Partial records, bad keys, zero lengths, long payloads and final short buffers are handled by ordinary code.

## Reproduction

Run after the [parent and combined experiments](../path/README.md). The [SPT measurement](run.py) uses the exact same C guest, workload and ordinary assembly as the preceding combined experiment. [Additional controls](cases.py) run fixed lengths, mixtures and malformed records after valid prefixes on both targets. The Mac cases use three input chunk capacities.

```sh
set -e
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/span-loop/run.py build/parent build/combined build/short
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/span-loop/cases.py build/parent build/short build/short-cases
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-stream.py
```

The application builder uses checked selection by default on eligible RC programs. Set `FENRIR_SPAN_LOOP=ordinary` to disable it or `required` to reject an unsupported program. Set `FENRIR_SPAN_EVIDENCE` to a fresh directory for artifacts and run `fenrir verify-span DIR` to check them. Replay checks the proposal against the supplied ordinary assembly. Independently regenerate or match the ordinary build before trusting its provenance.
