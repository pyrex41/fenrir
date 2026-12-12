# Can replacing two loads introduce a fault or change a result?

The [simple theorems approach](https://theorem.dev/blog/simple-theorems-are-enough/)
asks for safety and observable equivalence over all permitted inputs. This first
application covers the ten new load pairs in the measured Solo5 RC search and
checker regions. The comparison starts immediately before compaction. Existing
paired instructions and other rewrites are outside it.

## What was proved on 12 December 2026

For example, at search PC `0x108234`, the scalar guest has
`ldr x2, [x0, #8]` then `ldr x3, [x0, #16]`. The compact guest has
`ldp x2, x3, [x0, #8]`. The first [site theorem](Sites.v) checks
`0xf9400402`, `0xf9400803` and `0xa9408c02`. Addresses for later sites
move as the region shrinks.

| Obligation | Evidence | Scope |
|---|---|---|
| Both fragments succeed and agree | `generic` in [Sites.v](Sites.v) | Every register file and heap with both reads defined, distinct destinations and first destination different from base |
| Neither introduces a new modeled fault | `all_states` in [Pair.v](Pair.v) applied in each site theorem | Equal optional register files for every state, including a missing first or second cell |
| Match the measured code | [Receipt](proof.json) and [link replay](linked.py) | All six search and four checker pair rewrites. The four linked image hashes match the [paired trial](../solo5-speed/compact/times.json) |
| Reject unsound evidence | [Full runner](check.py) and [fast replay](../../tests/optimization/replay-pairs.py) | Missing read, corrupt proof, instruction drift, aliased register, invalid offset and opcode controls |
| Both reads are valid on every reachable path | **Open** | Requires live object extent, layout, ownership and control-flow invariants at entry |
| Whole-guest safety or equivalence | **Open** | Requires the ISA bridge, fault behavior, context, remaining rewrites and runtime |

The [model](Pair.v) has an immutable, partial map of aligned, readable
eight-byte cells. It rejects addresses outside the unsigned 64-bit interval
and reads that cross its end. Register values and populated cells are
mathematical integers. Address arithmetic does not wrap. Success exposes
the entire updated register file. Faults expose only `None`, with no PC,
fault order or partial writeback. Device memory, data races, asynchronous
interrupts and instruction fetch are outside the model. No claim here
discharges [ARM-03](../aarch64/PLAN.md#arm-03-build-on-búris-arm-foundation).

## How the proof is produced and checked

1. Replay both installed region validators and relink the two variants of
   both guests with the original RC runtime and stock toolchain. Match their
   SHA-256 identities. Use the ELF symbol table and disassembly to locate the
   instructions. Check named labels, plan positions and region lengths.
2. The [Shen datatype](prove.shen) inverts the three words. Shared variables
   in its sequents require the same registers, base, adjacent offsets and
   noninterference. The proof runner records fields in base, first destination,
   second destination, byte offset order.
3. Load unmodified [THORN](https://www.shenlanguage.org/thorn.html) 20 from
   the pinned 43.7 kernel archive on Shen/JIT 0.16. Ask for a single state
   reached by both programs. THORN has to recover the base after the first
   write, compose the two reads and unify the results. Removing the second
   read fact must leave the goal unproved. Search failure stays UNKNOWN.
4. The [translator](reconstruct.py) accepts a small set of proof constructors.
   Each node of the [THORN proof tree](result.json) selects a proved Rocq
   lemma or hypothesis. Arguments from search cannot inject tactic text.
   Rocq checks every application, independently re-encodes the words and
   checks an inhabited read domain at every site. The runner requires eleven
   closed assumption audits, independent `coqchk` success and the expected
   failures for the wrong cell and a flipped destination bit.

The theorem depends on the reviewed definitions, encoding and observation
boundary. The ELF tools, linking and Python extraction tie statements to
artifacts outside Rocq. A proof for the model alone cannot establish the
hardware interpretation or the source program's invariants.

## Reproduce from the checkout

On ARM64 macOS use the [locked kernel and JIT](../contracts/README.md#replay).
The short check needs only Nix and the kernel archive. It reruns Shen and
THORN, checks that the generated proof script matches, exercises all 63
positive encodable offsets and flips every bit of each recorded triple.
This is the check in the native memory modes workflow.

```sh
kernel=$(nix store prefetch-file --json \
  --expected-hash 55911dd95b719aa0eaeff8fbd926fcbbb9cfafab04dc01f6e283750b9461e487 \
  https://github.com/Shen-Language/shen-sources/releases/download/shen-43.7/ShenOSKernel-43.7.tar.gz \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["storePath"])')
nix develop --no-update-lock-file -c python3 tests/optimization/replay-pairs.py "$kernel"
```

For full verification, use Docker with the [original Solo5 image](../solo5-speed/README.md#rebuild-and-measure)
and amd64 support. Reuse the [checked-add workspace](../decimal/README.md#replay-from-the-checkout-root)
for its locked Coq packages. Choose an unused output directory.

```sh
nix develop --no-update-lock-file -c python3 verification/theorems/check.py \
  --kernel "$kernel" --from build/checked-add -o build/pair-proof --replay
```

The full check writes the relinked images, disassemblies, THORN trace,
proof terms, checked objects, negative diagnostics and receipt under that
directory. The exact replay is tied to the JIT executable and measured images.
For an independent check of the retained mathematical statements alone, run
`coqc -q Pair.v`, `coqc -q Sites.v` and `coqchk -silent Sites` in a writable
copy of this directory with the locked Coq 8.18 toolchain.
