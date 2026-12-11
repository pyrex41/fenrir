# Perceus RC Performance Plan: Closing the Gap with Koka & Upstream C++

Target benchmark suite: `benchmarks/koka-suite/` (upstream `koka-lang/koka` Perceus-paper programs: `rbtree`, `cfold`, `nqueens`, `deriv`).

## Baseline (Before Optimization)

| Bench | Fenrir-RC (ms) | Upstream C++ (ms) | Ratio | Fenrir MB | C++ MB |
| --- | ---: | ---: | ---: | ---: | ---: |
| `rbtree` | 2,260 | 340 | 6.65× | 321.8 | 194.7 |
| `cfold` | 250 | 210 | 1.19× | 228.6 | 394.9 |
| `nqueens` | 1,910 | 530 | 3.60× | 310.9 | 144.6 |
| `deriv` | 1,720 | 650 | 2.65× | 1,446.9 | 890.6 |

## Diagnostic Findings from Generated ARM64

1. **Zero inline allocation, reuse, or drop fast-paths (`backends/arm64/rc-emit.shen`, `runtime/native/managed.c`, `heap.c`)**:
   - Every allocation calls `bl _fen_allocate_full`, which crosses `.s -> .c`, `memset`s 64 bytes of `fields[8]`, and then `rc.zero-tail-fields` zeroes unused tail fields a second time.
   - Every `construct-reuse` calls `bl _fen_split_reuse`, which loops over `i = 0..8` checking `(mask >> i) & 1` even when `mask == 0` (all pointer children were extracted or scalar).
   - Every `split_drop` calls `bl _fen_split_drop` even when `mask == 0`.
2. **Fixed 80-byte `fen_object` (`runtime/native/heap.h`)**:
   - `fields[8]` (64 B) + `rc/next` (8 B) + `tag/mask/live/marked` (8 B) = 80 bytes for every heap object.
   - `Cons`, `SCons`, `Val`, `Var`, `Ln`, `Add`, `Mul`, `Pow` use 1–2 fields (32 B with 16 B header) — currently 2.5× bloated, thrashing cache bandwidth and RSS.
3. **Missing Reuse Across Nested Matches + No TRMC (`frontend/elaborate.shen`, `backends/arm64/perceus.shen`, `hotpath.shen`)**:
   - `match` only supports 1-level flat patterns, forcing `rbtree`, `cfold`, and `deriv` to use helper predicates (`is-red`, `is-val`, `is-add-val-left`) that break hollow-token reuse.
   - `rbtree`'s `ins` calls `balance-left`/`balance-right` across function boundaries, preventing `ins`'s matched `Node` token from being reused.
   - `nqueens` (`append-safe`, `extend`), `deriv` (`nest`), and `rbtree` (`ins`) allocate on the way back up the call stack instead of using Tail Recursion Modulo Cons (TRMC).

---

## Phase 0: Add Real Koka Compiler to `benchmarks/koka-suite/bench.py`
- Install `koka` and compile upstream `benchmarks/koka-suite/ref/koka/{rbtree,cfold,nqueens,deriv}.kk` so we track **Fenrir-RC vs. Koka vs. C++** side-by-side at every phase.

---

## Phase 1: Inlined ARM64 Allocator, Reuse & Specialized Drop Fast-Paths
*Zero changes to frontend or IR schema; keeps GC/Solo5 mode untouched.*

1. **Export RC heap state (`runtime/native/managed.c`, `heap.h`)**:
   - Export `fen_rc_heap` (`free_head`, `bump_cursor`, `bump_limit`) under `FEN_MEM_RC`.
   - Keep `fen_allocate_full` and `fen_drop_slow` as cold slow-paths only.
2. **Inline bump + free-list pop in `rc.aggregate` (`backends/arm64/rc-emit.shen`)**:
   - Pop `free_head` if non-null, else bump `cursor < limit`, initialize `rc = 1`, `tag`, `pointer_mask`, `live = 1`, and write only the `Arity` fields (eliminating both the 64-byte `memset` and `rc.zero-tail-fields` in RC mode).
3. **Compile-time specialized `split_reuse` and `split_drop` (`backends/arm64/rc-emit.shen`)**:
   - When `DropMask == 0` (~90% common case): inline `rc == 1` check + in-place reuse or free-list push with **zero C call and zero loop**.
   - When `DropMask != 0`: unroll the 1–3 unextracted pointer drops inline.

---

## Phase 2: Size-Classed Objects in RC Mode
*Cuts heap footprint and memory bandwidth 2×–2.5× while keeping GC/Solo5 uniform.*

1. **Header-first 16-byte layout (`runtime/native/heap.h`, `heap.c`, `managed.c`)**:
   - Offset `0`: `union { fen_object *next; uint64_t rc; }`
   - Offset `8`: `uint32_t tag`
   - Offset `12`: `uint8_t pointer_mask`
   - Offset `13`: `uint8_t size_class` (`0..3` -> 2, 4, 6, 8 fields = 32 B, 48 B, 64 B, 80 B)
   - Offset `14`: `uint8_t live`
   - Offset `15`: `uint8_t marked`
   - Offset `16..`: `uintptr_t fields[]`
   - GC/Solo5 mode uses uniform 80-byte slots with the exact same header-first offsets (`0..15` header, `16..79` fields).
2. **4 Segregated Free-Lists + Byte-Arena Bump Allocator (`FEN_MEM_RC`)**:
   - Class 0 (32 B, 0–2 fields): `Cons`, `SCons`, `Val`, `Var`, `Ln`, `Add`, `Mul`, `Pow`, 2-tuples.
   - Class 1 (48 B, 3–4 fields): 3/4-tuples, closures.
   - Class 2 (64 B, 5–6 fields): `rbtree` `Node` (exact 1 cache line).
   - Class 3 (80 B, 7–8 fields): max-arity tuples/variants.
3. **Size-matched Reuse (`backends/arm64/perceus.shen`, `rc-emit.shen`)**:
   - Pair matched constructors with constructed variants of equal `size_class` (so `Add(2) -> Val(1)` reuses the same 32 B cell in-place).
4. **Update all fixed offsets** across `backends/arm64/*.shen`, `tools/aarch64/managed-image.mjs`, and `runtime/native/*.{h,c}`.

---

## Phase 3: Nested Pattern Matching, Cross-Call Reuse & TRMC
*Closes the algorithmic/allocation-count gap with Koka.*

1. **Frontend Nested Pattern Desugaring (`frontend/elaborate.shen`) + Multi-Token Reuse (`backends/arm64/perceus.shen`)**:
   - Support nested constructor patterns + wildcards in `match`, desugaring into decision trees of standard 1-level `match` nodes.
   - Collect multiple live reuse tokens across nested matches (e.g. 3 `Node` tokens in `rbtree` rotation -> 3 in-place `Node` constructions, zero allocations).
   - Port `rbtree.fen`, `cfold.fen`, `deriv.fen` to idiomatic nested `match` matching `ref/koka/*.kk`.
2. **Inlining Small Rebalancing Helpers (`backends/arm64/hotpath.shen`)**:
   - Inline non-recursive constructor-rebalancing helpers (`balance-left`, `balance-right`, `set-black`) before `perceus.shen` so `ins`'s matched `Node` token pairs directly with replacement `Node` constructions.
3. **TRMC — Tail Recursion Modulo Cons (`backends/arm64/hotpath.shen`, `rc-emit.shen`)**:
   - Transform tail-modulo-constructor recursion (`append-safe`, `extend`, `nest`, `ins` black spine) into a zero-stack-frame loop carrying `(acc_root, hole_addr)` with leak-free trap unwinding via `fen_drop(acc_root)`.

---

## Verification Gates (Run After Every Phase)
- `frontend/test.sh`
- `npm test` + `tests/aarch64/*.test.mjs`
- `tests/native/rc-*.fen` regression suite + App 1–4 parity/leak checks
- `benchmarks/koka-suite/bench.py` (byte-for-byte output verification + Fenrir-RC vs Koka vs C++ timing & RSS)
