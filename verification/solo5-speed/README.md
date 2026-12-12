# Closing the Solo5 performance gap

The starting tree is `7d59cea`, clean on Apple Silicon on 12 December 2026. The [installed scorecards](../extensions/kernels/README.md) place search, checking and streaming over the Solo5 gate. Keep the [thresholds](../../docs/WORK_FILE.md#4-performance-gates-and-measurement) and [semantic contract](../../docs/design/04_DIRECTION_AMENDMENT.md#6-what-the-compiler-must-preserve) fixed. The [extension results](../extensions/README.md) and [migration counters](../backend-migration/README.md) apply at their own revisions.

## Installed scorecard at 369c9f7

On 12 December 2026 the [clean installed package](kernels/369c9f7/build.json) ran both unmodified kernel drivers serially on Mac17,2. The [Solo5 ARM64 SPT scorecard](kernels/369c9f7/solo5-arm64-spt/score.json) passed with **1.154×** elapsed geometric mean (0.996–1.283). All individual elapsed and memory intervals passed. The closest result was search at an unrounded upper endpoint of 1.975766. This is a narrow margin under load.

| Kernel | Original Solo5 / C | Final Solo5 / C | Paired 95% | Peak RSS / C |
|---|---:|---:|---:|---:|
| Search | 5.045 | 1.515 | 1.355–1.976 | 1.000 |
| Certificate checking | 4.932 | 1.424 | 0.906–1.778 | 1.000 |
| HTTP routing | 1.807 | 0.949 | 0.905–0.980 | 1.000 |
| Framed log | 5.882 | 0.866 | 0.605–1.090 | 1.000 |

The [original Solo5 campaign](../extensions/kernels/solo5-arm64-spt/score.json) measured 4.032× overall on guest CPU 0. The final campaign used CPU 1, chosen by the [C-only placement experiment](#placement-control). Every C guest and the container image matched the original hashes. The [replay](../../tests/optimization/replay-placement.py) also compares both prover guest hashes to the paired compaction trial and confirms unchanged router and stream guests since the preceding CPU 1 campaign. A between-campaign change includes host variation. Use the isolated paired trials below for causal estimates.

The separate mixed stream profiler timed a median of 5.575 ms outside reads and writes originally and 0.415 ms in this package. Median reads were 0.509 and 0.453 ms. Both RC heap profiles recorded 1,270 allocations. The evidence supports changing how the compiler processes and updates records. It supplies no reason to replace the allocator, modify the tender or change the I/O protocol. The score uses the regular guest samples. Profiler medians are per field and need not add to the median elapsed time.

The same installation passed the [macOS ARM64 scorecard](kernels/369c9f7/macos-arm64/score.json) at **0.825×** (0.732–0.952). The scorecard selects its comparator separately per kernel. This result does not compare all four Mac rows with C.

| Mac kernel | Selected reference | Elapsed | Paired 95% | Peak RSS ratio |
|---|---|---:|---:|---:|
| Search | Koka | 0.933 | 0.656–1.185 | 0.637 |
| Certificate checking | Shen | 0.922 | 0.706–1.406 | 0.042 |
| HTTP routing | Rust | 0.505 | 0.446–0.565 | 0.900 |
| Framed log | Rust | 1.066 | 0.963–1.179 | 0.941 |

Both targets passed the six identity and work checks. The runs were serial on a shared development Mac with one-minute load averages of 39.40 and 39.98 at the start of the Solo5 and Mac measurements. Koka emitted deployment-target linker warnings about macOS 15 objects when linking for 14. The binary ran on the measurement host. Compatibility with older macOS releases is untested.

[Rebuild instructions](#rebuild-and-measure) use the locked Shen/JIT, RC, stock Solo5 SPT image and guest CPU 1. Run `python3 verification/solo5-speed/kernels.py` from the checkout to replay every retained verdict. The earlier uncertain results below remain part of the evidence. The performance claim is limited to the four installed kernel gates. Independent installation, service capacity, p99 and general compiler correctness remain open.

### Installed replay and controls

The [load-pair proof](../theorems/README.md) covers all ten pair rewrites in the two measured Solo5 prover regions. The full replay relinks both variants and checks their hashes before reconstructing the THORN derivation in Rocq. Reachable heap validity and whole-guest equivalence remain open.

All eight [required-pass builds](installed-compact/report.json) matched the local campaign. The [retained bundles](installed-compact/code.tar.gz) include both SPT compaction decisions. The two SPT prover assemblies and proposals match the earlier paired trial exactly. Seven identities also appear in the raw benchmark reports. Mac stream executable identity was checked locally because its report omits that digest. Both RC and GC installations passed the HTTP wire and concurrent-client checks on both targets. The Mac suite, 13 optimization tests, eight evidence tests, model differentials and earlier scorecard replay passed locally. No hosted CI result is claimed.

Use the checkout for replay. To repeat the original execution, build revision `369c9f7` as described below. Use a fresh output path per command. The last two commands need the local campaign and installed package from that build.

```sh
set -e
python3 verification/solo5-speed/kernels.py
python3 tests/optimization/replay-placement.py
python3 tests/optimization/replay-compact.py
python3 tests/optimization/replay-installed-kernels.py 369c9f7
python3 tests/optimization/installed-kernels.py "$work" build/required-compact --compact
sh tests/optimization/installed-http.sh "$package" build/final-http
```

## Plan

1. Match workloads and clocks before changing code. Cross the same Fenrir and compact C prover with macOS, ARM64 Linux and stock Solo5 SPT. Check mutations, result counts, emitted and linked code, dynamic work and input identities. Compare memory layouts. Keep profiling separate from timing.
2. Rank the observed costs. Test isolated changes to call and frame handling, representation, heap management and checked arithmetic. Measure the stream's input, decode, sum and persistent update separately. Preserve the router result. Require measured benefit on real applications before selecting a new lowering.
3. For each transformation retain independent validation, ordinary fallback, required mode, adversarial controls and regression cases. Preserve trap sites, resource order, one-shot and cancellation behavior. Compare both layouts and targets with Shen. Keep proof and execution claims separate.
4. Rebuild the installed package and run both unmodified kernel campaigns. Require the scorecard to pass on each target, including memory, per-row and aggregate intervals. Keep raw reports, source identities, build times, executable sizes, startup, and workload checks. Recheck affected application and service paths. Assess service qualification separately.
5. Continue until the evidence closes the gates. Record inconclusive results as UNKNOWN. Never replace an installed measurement with a diagnostic estimate.

## Experiment ledger

| Question | Control | Decision |
|---|---|---|
| Does SPT account for the prover slowdown? | Same generated source, oracle, C table and timed entry calls across the three environments | Gap also present on Mac and Linux |
| Are root-frame costs still dominant? | Compare current RC and GC code and dynamic work against the historical GC evidence | No root frame calls in RC. Prioritize recursive state traffic. |
| Does faster summation solve streaming? | [Existing mixed and wide trials](../../benchmarks/optimization/sum/README.md) | Mixed improved at most 34% in the guest. Profile the remaining work before enabling any rewrite. |

## Matched prover entry experiment

The [driver](../../benchmarks/attribution/prover.py) at `8af510b` uses the same validated prover source (including the mutation preflight), C source, generated C input table, result checks and 5,000-round entry boundary everywhere. The first invocation checks one search round or all 18 invalid certificates. After a warmup, each of the six execution orders occurs twice. Numbers below are median milliseconds per invocation. Ratios use the median of 12 paired ratios and a 10,000-draw bootstrap. [Raw observations and build identities](prover.json) include the pinned Shen/JIT digest, source hashes, compiler, linked sizes, disassembly digests and image ID.

| Kernel | Environment | RC | GC | C | RC / C (95%) |
|---|---|---:|---:|---:|---:|
| Search | macOS | 11.16 | 19.11 | 1.81 | 6.37 (5.42–9.29) |
| Search | Linux | 10.98 | 24.46 | 2.27 | 4.66 (3.78–5.33) |
| Search | SPT | 13.02 | 22.87 | 2.32 | 5.07 (3.47–8.42) |
| Check | macOS | 5.79 | 15.01 | 1.39 | 4.46 (3.49–6.40) |
| Check | Linux | 5.85 | 14.79 | 1.15 | 5.37 (3.60–7.81) |
| Check | SPT | 6.16 | 15.69 | 1.43 | 4.74 (3.53–5.98) |

On 12 December 2026 the shared Mac was under heavy load. The median Mac process wall times including launch for RC checking and compact C were 70.28 and 71.97 ms. Their respective internal times were 5.79 and 1.39 ms. The release Mac comparison uses Rust. The internal measurements against C establish a large gap even without SPT. Linux and SPT shared an ARM64 VM, CPU 0, GCC 14.2 and identical Fenrir ELF assembler inputs. Neither timer includes tender startup. The wide intervals cannot establish a precise SPT penalty. Darwin uses Clang, Mach-O and its own scheduler, so the comparison does not isolate a virtualization tax.

The [block counter](../../benchmarks/attribution/blocks.py) inserts flag-preserving probes into separate Linux builds. It refuses assembly using x16/x17. Counts below are executed assembler instructions per corpus round, excluding linked runtime and library bodies and the probes. Memory counts are load/store instructions, counting a pair once. SP counts include only explicit SP operands. C counts use GCC assembly, distinct from the SPT link. The uninstrumented linked binaries were disassembled separately. Search RC assembler matched the release campaign byte for byte. Both generated search and check functions save six register pairs and reserve additional scratch storage. The SPT C search entry reserves 480 bytes and uses compact inline queues in the traversal.

| Kernel | Mode | Instructions | Loads and stores | Explicit SP | Calls |
|---|---|---:|---:|---:|---:|
| Search | RC | 21,940 | 9,071 | 1,950 | 249 |
| Search | GC | 32,882 | 15,141 | 776 | 508 |
| Search | C | 5,415 | 1,844 | 504 | 30 |
| Check | RC | 15,419 | 5,414 | 1,144 | 218 |
| Check | GC | 23,238 | 11,316 | 504 | 353 |
| Check | C | 3,804 | 1,295 | 382 | 24 |

RC calls no `fen_enter`. GC calls it 100 times in search and 52 in checking. Root registration cannot explain the RC miss. Search and checking spend 2,740 and 2,462 generated instructions respectively just in arithmetic set operations. Their main recursive functions account for 15,163 and 10,736 instructions. Test guarded scalar simplification first and then attack the much larger cost of moving and owning recursive state.

Run on Apple Silicon with Rust and the stock ARM64 Solo5 image. For exact historical driver identity use revision `8af510b`. The current driver explicitly selects `FENRIR_REGION=ordinary` because the default changed after that measurement. Use a new output path. The first development attempt stopped on a zero-duration empty Mac search and inspection exposed undotted GCC conditional branches. The recorded rerun uses a nonempty search preflight, a raw monotonic Mac timer and counts both branch spellings.

```sh
set -e
d=$(nix build --no-link --print-out-paths .#fenrir)
"$d/bin/fenrir-toolchain" python3 benchmarks/attribution/prover.py build/prover-profile
"$d/bin/fenrir-toolchain" python3 tests/evidence/test_attribution.py
```

## Guarded arithmetic

On 12 December 2026 [Shen](../../backends/arm64/bitset.shen) identified an arithmetic encoding of testing and setting a bit. The [checker](../../tools/aarch64/check-bitset.mjs) validates the two parameters, their types and identities, exact operations, membership dependency, ABI, instructions and source sites. Both direct arguments remain intact at fallback. The fast path requires a nonnegative mask and a positive power of two. Division by that operand yields a nonnegative quotient whose parity tests the bit. The doubled half cannot exceed the quotient. If the bit is absent, setting it by addition cannot overflow into the sign bit. Other inputs run the original arithmetic at its original source positions. This argument assumes correct ordinary lowering and target instruction semantics.

The [native probe](../../benchmarks/attribution/bit-probe.c) checked 197 × 197 operand pairs, including duplicates at small powers, per binary and both operations per pair. It compared values and statuses against independent signed arithmetic and compared a rolling checksum of all trap site strings between builds. Every checksum was `735957e74bc7bcfa`. The first attempt needed a static array because the freestanding linker lacked an implicit memset. After this change both targets and both layouts passed. [Controls](bits/controls.tap) include a near miss, forged predicate, changed operands, inverted result, missing sign check, stale assembly and exact optional fallback. The first control fixture used a reserved word and was renamed.

[Measurements](bits/times.json) at `9c072b4` use the [original builds](prover.json), 5,000 rounds, one warmup and 24 alternating pairs per cell. Smaller is better. Intervals resample the ratios 10,000 times. All counts and checker mutations matched. Host load average was 37.60 at the start.

| Target | Layout | Search selected / ordinary (95%) | Check selected / ordinary (95%) |
|---|---|---:|---:|
| Solo5 | RC | 0.949 (0.800–1.093) | 1.032 (0.963–1.374) |
| Solo5 | GC | 0.858 (0.824–0.926) | 0.856 (0.771–0.944) |
| macOS | RC | 0.912 (0.796–1.104) | 0.920 (0.774–0.976) |
| macOS | GC | 0.992 (0.850–1.102) | 0.844 (0.700–1.034) |

**Decision.** Solo5 RC improvement is UNKNOWN. Keep the pass outside the default pipeline. Optimize recursive state traffic and repeat the measurement on a quieter host. These diagnostic ratios cannot replace the installed comparison against C.

The [replay](../../tests/optimization/replay-bits.py) binds the [bundles](bits/code.tar.gz) to the ordinary artifact and assembly hashes in the profile, reconstructs all eight decisions and checks each paired summary. Rebuild the native probe to repeat execution. Run after generating a fresh prover profile as above.

```sh
set -e
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-bits.py
"$d/bin/fenrir-toolchain" node --test tests/optimization/bitset.test.mjs
"$d/bin/fenrir-toolchain" python3 benchmarks/attribution/bitset.py prepare build/prover-profile build/bits
"$d/bin/fenrir-toolchain" python3 benchmarks/attribution/bitset.py time build/prover-profile build/bits
```

## Register passing and temporary storage

On 12 December 2026 the [region experiment](../../benchmarks/region/README.md) moved pure temporary data into a bounded arena and kept live values in registers. The [first trial](region1/times-20000.json) at `2e7ce7c` cut RC search and checking to 0.374× and 0.391× ordinary on SPT. At 2.319× and 2.005× C it still missed both limits. [Build identities](region1/builds.json) include 8,743 and 6,168 generated instructions per round.

The [second trial](region2/times-20000.json) at `2c018eb` inlined guarded bit primitives and reduced the fixed short byte copies. These two changes were tested together. The [builds](region2/builds.json) executed 6,767 and 5,059 generated instructions per round on Linux, excluding native helpers. Each timing cell used one warmup triple followed by four repetitions of each of six orders, shuffled with a fixed seed. Each invocation processed 20,000 rounds. Intervals resample the 24 paired ratios 10,000 times.

| Target | Kernel | Region / ordinary RC (95%) | Region / compact C (95%) |
|---|---|---:|---:|
| SPT | Search | 0.291 (0.274–0.305) | 1.565 (1.442–1.701) |
| SPT | Check | 0.288 (0.245–0.356) | 1.338 (0.975–1.835) |
| macOS | Search | 0.278 (0.256–0.300) | 1.720 (1.485–1.942) |
| macOS | Check | 0.301 (0.280–0.359) | 1.368 (1.197–1.565) |

[Replay](../../tests/optimization/replay-region.py) binds the [retained proposals](region2/code.tar.gz) to the original artifact and ordinary assembly in the cross-platform report. Independent checking **followed** timing for this run. Reconstructed assemblies matched the timed inputs byte for byte. New runs check before linking. All 44 [mutations](../../tests/optimization/region-controls.mjs) were rejected. Controls include changed register cycles, stack and arena guards, byte bounds, parity, static and dynamic headers, dependencies and arithmetic overflow. Required refusal, stale selection and exact optional fallback also passed.

**Decision.** Advance the RC experiment to native differential testing. Restrict it to a pure scalar boundary. The stock guest timings clear both individual limits here. Installed qualification, aggregate and memory results remain open.

## Mixed stream attribution

[Linux counters](stream.json), 12 December 2026, measured the 1 MiB mixed workload after verifying each output against the algebraic oracle. The driver compiled the same C reference with the image's ARM64 Linux compiler at `-O2`. It instrumented each emitted basic block in separate untimed builds. The common I/O driver and code inside runtime helpers are excluded. This gives dynamic work estimates. The Solo5 linker and compiler, timings and the installed scorecard remain separate.

| Per eight-byte frame | RC instructions | GC instructions |
|---|---:|---:|
| Sum five payload bytes | 246 | 269 |
| Decode and advance | 161 | 307 |
| Update group | 159 | 260 |
| Update pair | 120 | 185 |
| Whole program including summary | 688 | 1,023 |

C used 71 instructions per frame, including summary. Both Fenrir layouts called the index helper 1,048,576 times. GC also called the root entry helper 394,840 times and the allocator 262,529 times. RC already has an ownership fast path. Prioritize eliminating per-byte calls on checked flat spans and simplifying the unique update path. Reproduce with the locked environment used for prover profiling.

```sh
"$d/bin/fenrir-toolchain" python3 benchmarks/region/stream.py build/stream-counts
```

### Generated pure program

The [generator](../../benchmarks/region/differential.py) at seed 1763 constructs a program containing 16 random arithmetic chains, register cycles, stack and arena exhaustion cases, short and oversized concatenations, signed extrema and ordered pairs of failing operations. [The model adapter](../../benchmarks/region/model.shen) runs the actual Shen machine with a 100,000-step limit per input. Budget exhaustion aborts the test as UNKNOWN.

On 12 December 2026 [the 69 inputs](region2/differential.json) agreed with the model on values and trap kinds across eight builds, including ordinary RC, region RC, zero-space RC and ordinary GC on both targets. Every native result and source location agreed byte for byte. Seven inputs trapped. The RC probe checked for live objects after each call. This run covers one generated program. The model comparison covers outcomes and the native comparison covers trap location strings. GC still uses ordinary code.

The first generator used a negative literal outside the emitter's direct range. It now constructs negative two by subtraction. The original native parser treated a trap site's trailing newline as an extra row. The fixed parser requires both the location and the record terminator.

\`\`\`sh
"$d/bin/fenrir-toolchain" python3 benchmarks/region/differential.py build/region-differential
\`\`\`

## Checked leaf updates

On 12 December 2026 [a guarded owned-record update](../../benchmarks/optimization/fields/README.md) eliminated the frame and redundant field movement in the stream's scalar leaf updater on uniquely owned pairs. The parent still has to select the child, transfer ownership and rebuild itself. The decoder and summation loop are unchanged.

The [measurements](fields/report.json) use one warmup and 24 alternating mixed-stream pairs. All native probes passed 120 cases per variant per target, including shared records and late overflow. Both targets passed 14 rejection controls and exact fallback. [Replay](../../tests/optimization/replay-fields.py) rechecks the [assemblies](fields/code.tar.gz), reruns rejection controls and recalculates intervals. It does not rerun native workloads.

| Target | Selected / ordinary RC | Bootstrap 95% |
|---|---:|---:|
| Solo5 SPT | 0.975 | 0.810–1.068 |
| macOS ARM64 | 0.914 | 0.761–0.957 |

**Decision.** The SPT gain is UNKNOWN. Keep this rewrite out of the installed compiler. Next measure a guarded fast path spanning the parent and child, and remove repeated byte helper calls on flat spans. Maintain separate controls for each change. Mac timing here includes process startup.

## Installed opt-in path

On 12 December 2026 [the rebuilt package](region2/installed.json) ran one round of both generated prover sources with `FENRIR_REGION=required` and replayed all four decisions. SPT and macOS each returned 10 for search and 6 for checking. The installation was built from the staged changes in `a6f5809`. Nix flagged the uncommitted tree. The driver compared the installed CLI, region scripts, producer and checker against the working files. The follow-up check matched all four source hashes, typed artifacts, proposals and both assembly prefixes against the earlier timed builds. Each CLI image appended a standalone profile section. The appended bytes were identical before and after selection on that target.

```sh
set -e
d=$(nix build --no-link --print-out-paths .#fenrir)
sh tests/optimization/installed-region.sh "$d" build/prover-profile build/installed-run
"$d/bin/fenrir-toolchain" python3 tests/optimization/check-installed-region.py "$d" build/installed-run
```

The opt-in CLI is a validation step. Default standalone and application drivers still use their original lowering. Release elapsed, memory, router and service gates remain open. Use the unmodified installed scorecard after default selection. The direct comparison to compact C above cannot count as the Mac release comparison against Rust.

## Indexed parent and child update

On 12 December 2026 the [parent experiment](../../benchmarks/optimization/path/README.md) changed only the parent entry, incorporating the validated child update. [Both target bundles](path/code.tar.gz) passed replay and 15 corruptions per target. The ordinary and selected RC builds on both targets passed all 320 ownership and overflow cases per binary. The probes include a repeated pointer within the parent and an external reference to the child.

| RC mixed workload | Selected / ordinary | Bootstrap 95% |
|---|---:|---:|
| Solo5 SPT | 0.699 | 0.493–0.797 |
| macOS ARM64 | 0.945 | 0.806–0.987 |

[Measurements](path/report.json) use the same alternating 24 pairs and one warmup as the leaf experiment. The export used by the probes differs between the two experiments. Only within-experiment ratios are paired. The parent experiment reduced SPT time on this workload. The next comparison must measure the combined pass against the same C guest and ordinary lowering. Do not multiply isolated improvements to estimate a score.

## Combined stream control

On 12 December 2026 the [combined driver](../../benchmarks/optimization/path/combined.py) linked the checked parent and child update followed by the existing checked byte reduction. Both ownership probes and the three complete Solo5 block tests passed, including large input, sector padding, split frames and malformed streams. The [timings](path/combined.json) cover warm blocks, the 1 MiB mixed workload and one warmup followed by all six orders four times each. The guest clock measures the stream and its I/O.

| SPT mixed workload | Median ratio | Bootstrap 95% |
|---|---:|---:|
| Combined / ordinary RC | 0.413 | 0.370–0.489 |
| Combined / C | 2.707 | 2.487–3.227 |

[Replay](../../tests/optimization/replay-stream.py) chains the parent's selected bytes to the [sum decision](path/sum.tar.gz), checks the final assembly digest, and reconstructs the timing intervals. This is a diagnostic build with an extra probe export. The C comparison still misses the target. Next isolate the remaining decoder loop's frame, flat-input reads and division of work between the decoder, reducer and tree update. The default compiler is unchanged.

[Recounting the timed assembly](path/counts.json) on ARM64 Linux cut the mixed run from 90,130,659 to 33,253,695 generated instructions. C remained at 9,328,484. The decoder still executed 21,115,910 instructions and made 393,216 index helper calls. The reducer executed 7,602,176 instructions, and the combined tree update used 4,330,093. This puts the decoder at 63.5% of the remaining generated work. Helper interiors are separate. Reproduce with `python3 benchmarks/region/stream.py build/recount build/combined` in the locked environment.

## Short-span loop selection

At `e4c1a52` on 12 December 2026, [short-span fusion](../../benchmarks/optimization/span-loop/README.md) reduced mixed SPT time to **0.183× ordinary RC** (0.159–0.207) and **0.973× C** (0.819–1.253). The [report](span/spt.json) uses the same C binary and ordinary assembly as the preceding combined run. One warmup preceded 24 shuffled triples. All 24 Solo5 stream checks and the ownership probes passed. This interval includes C parity.

[Additional cases](span/cases.json) covered 12 input families generated with seed 4835, including malformed suffixes after completed records. Both builds on both targets passed. Mac ran each at capacities 31, 8,192 and 65,536. The regular Mac suite also passed. [Replay](../../tests/optimization/replay-stream.py) reconstructs the [proposals](span/code.tar.gz) for both targets and rejects 21 mutations per target, including widened payloads, stale dependencies, a wrong key partition, shifted loads, changed arithmetic and restoration of the wrong cursor.

At `4574c4b` the default standalone RC driver began proposing pure scalar regions and the application driver began proposing short-span folds. Explicit ordinary, required and evidence controls are documented with each pass. GC, proof profiles, effectful paths, debug RC and conflicting explicit optimizations retain their own lowering. The old optional and isolated results above remain observations at their own revisions. The [old scorecards](../extensions/kernels/README.md) retain their historical source registry and dispatchers. The scorecard itself is unchanged.

## First installed campaign with both defaults

The [installed package at 4574c4b](kernels/4574c4b/build.json) ran the unchanged four-kernel driver on 12 December 2026. All six identity and work checks matched on each target. The [macOS scorecard](kernels/4574c4b/macos-arm64/score.json) passed at 0.808× (0.753–0.875). The [Solo5 scorecard](kernels/4574c4b/solo5-arm64-spt/score.json) remained **undetermined** at 1.464× (1.351–1.568). Its medians against C were 1.594× search, 1.553× checking, 2.066× routing and 0.897× streaming. Routing and the aggregate both need more margin. Keep this campaign intact when testing routing changes.

Run `python3 verification/solo5-speed/kernels.py` to re-score all installed campaigns from the original reports. Each campaign preserves the registry that defined the source set at build time. The script uses the live scorecard with its unchanged thresholds and requires identical complete results. This replays the analysis without rerunning the binaries.

## Byte comparisons

The [Linux instruction counters](prefix/counts.json) on the first installed router assembly saw 112,201 generated instructions and 1,746 calls to the index helper per 27 heads. The prefix comparator accounted for 39,154 instructions. GCC emitted 99,278 executed instructions for the same C workload. These counts exclude helper interiors. The [paired guest experiment](prefix/times.json) added the three checked leaf rewrites together. Across 24 shuffled triples, selected RC took **0.498×** the original guest time (0.411–0.524) and **0.960×** C (0.708–0.980). This isolates the group of transformations. It does not measure the contribution of each helper separately.

[The model differential](prefix/cases.json) used new function names, all 256 byte values, late suffixes, lengths zero and one, extreme indices, inline and joined strings and both fold settings. All 278 outcomes matched executable Shen in ordinary RC, selected RC and GC on each target. The six binaries agreed on native trap sites and RC reported no outstanding objects. [Replay](../../tests/optimization/replay-prefix.py) checks the [retained code](prefix/code.tar.gz) against both archived application inputs, rejects 23 changes per target, checks fallback and resamples the timings. See the [driver commands](../../benchmarks/region/README.md#byte-prefix-comparisons) for fresh execution.

## Rebuild and measure

Use a clean checkout of the recorded revision on Apple Silicon. Install Rust and Nim, set `KOKA` to the absolute path of the Koka 3.2.3 executable and prepare the stock Solo5 SPT image. Use a fresh shell with no optimization overrides. Both targets use the same installed source tree. The writable copy lets reference compilers create temporary files. Keep compilation and timing serial and avoid other work on the benchmark host.

```sh
set -eu
export FENRIR_SOLO5_IMAGE=sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409
export FENRIR_MEMORY=rc FENRIR_NATIVE_BACKEND=shen FENRIR_BENCH_CPU=1
work=$(mktemp -d)
package=$(nix build --no-link --print-out-paths .#fenrir)
printf '%s\n' "$package" >"$work/package"
cp -R "$package/libexec/fenrir" "$work/src"
chmod -R u+w "$work/src"
(
  cd "$work/src"
  for target in solo5-arm64-spt macos-arm64; do
    "$package/bin/fenrir-toolchain" python3 benchmarks/run-kernels.py "$target" "$work/$target"
  done
)
```

To archive a new measurement from a checkout with the [archive script](kernels.py), run `python3 verification/solo5-speed/kernels.py --archive "$work" --revision "$revision"` with the source revision used to build the package. Use `--run 2` for a second run of the identical installation. Each target's three raw reports, including warmups and all samples, are compressed without rewriting the JSON. Replaying a failed or uncertain verdict is a successful reproduction of that verdict.

### Installed byte comparisons at 929a883

On 12 December 2026 the [Solo5 campaign](kernels/929a883/solo5-arm64-spt/score.json) passed the aggregate elapsed interval at 1.236× (1.041–1.467) and all memory checks. Its overall verdict was **undetermined**. Certificate checking was 1.559× C (1.389–2.878). The [Mac campaign](kernels/929a883/macos-arm64/score.json) passed at 0.742× (0.652–0.815). The checker guests on Solo5 had identical hashes to the preceding campaign. Fenrir checker times ranged from 1.034 to 2.371 ms, and C from 0.651 to 1.601 ms. Several C samples near 0.65 ms were paired with Fenrir samples near 2 ms. No pair was discarded or reclassified.

The shared Mac had a load average of 37.68 at the Solo5 start. A separate local proof check overlapped part of that campaign. This observation cannot establish the cause of the timing dispersion. We scheduled one complete repeat of both targets from a new writable copy of the exact same package, with other Fenrir tests and proofs deferred until both drivers finished.

### Placement control

To separate pair noise from compiler changes, [the control](../../benchmarks/attribution/placement.py) runs the exact C search and checker binaries against themselves. Each pair uses a fresh container, the stock tender, the original guest clock, 5,000 rounds and checked counts. It tests logical CPU 0, CPU 1, the midpoint and the last CPU. Every shuffled block covers all placements and both kernels. After one warmup block the next 12 blocks give 24 pairs per CPU.

Before observing any results, the selection rule is the smallest 75th percentile of slower / faster C time within pairs. Ties use the median and then CPU number. The rule never reads Fenrir timings. The result is diagnostic. Qualification must run an entire fresh campaign using the existing `FENRIR_BENCH_CPU` control with one fixed CPU for all Solo5 rows. Retain every earlier score and every sample. The scorecard, references, round counts and thresholds stay fixed.

### Repeat and required-pass verification

The repeat at a starting load of 38.36 gave **undetermined** on [Solo5](kernels/929a883-2/solo5-arm64-spt/score.json) at 1.292× (1.161–1.518). Search and checking upper bounds reached 2.428× and 2.038×. The [Mac repeat](kernels/929a883-2/macos-arm64/score.json) passed at 0.733× (0.647–0.798). Both runs used guest CPU 0. Removing other Fenrir work during measurement was insufficient.

[Mandatory selection](../../tests/optimization/installed-kernels.py) rebuilt all eight kernels through the installed tools in required mode and matched the repeat. Both router assemblies, both Solo5 prover assemblies, the Solo5 stream guest, both Mac prover executables and the Mac stream executable were byte-identical. The Mac stream driver omits the executable digest, so only the local rebuild could compare that last binary. The [replay](../../tests/optimization/replay-installed-kernels.py) reruns all eight validators on the [code bundles](installed/code.tar.gz), checks their [digests](installed/report.json), and compares the seven available identities to the installed reports. It does not repeat linking or execution.

The [installed HTTP smoke test](../../tests/optimization/installed-http.sh) passed exact response bytes, pipelining, fragmented writes, malformed requests, abandoned requests, slow readers and concurrent clients on macOS and through the Solo5 guest devices under RC and GC. The Rust service passed the same corpus. These checks cover correctness. Service throughput and p99 still require separate measurements.

```sh
"$package/bin/fenrir-toolchain" python3 tests/optimization/installed-kernels.py "$work" build/required
sh tests/optimization/installed-http.sh "$package" build/wire
"$package/bin/fenrir-toolchain" python3 tests/optimization/replay-installed-kernels.py
```

## Local proof for guarded comparisons

On 12 December 2026 the [proof runner](prove-prefix.py) rebuilt [Prefix.v](prefix/Prefix.v) with the locked packages from the checked-add lane. Four assumption checks reported closed terms. The independent object check `coqchk -silent Prefix` passed. [Changing the comparison bound](prefix/bad.log) from 25 to 24 made the last uppercase letter fail to fold as expected. The [receipt](prefix/proof.json) binds the positive and negative inputs, launcher, lock file, container and failure log.

The index theorem equates an unsigned comparison with the signed interval for every signed I64 index and representable nonnegative length. The increment theorem bounds the checked addition and proves that remaining length decreases. The scalar theorem proves ASCII folding on every signed I64 input. The prefix theorem proves short-buffer rejection and 32-bit folding against the structurally recursive comparison for arbitrary lists of bytes. It assumes that the two valid remaining slices have already been obtained. The link from these mathematical definitions to the selected instructions, object layout, addresses and executable Shen semantics still rests on review, validation and differential tests.

Use the [local checked-add workspace](../decimal/README.md#replay-from-the-checkout-root) for its pinned package cache. The runner extracts a fresh toolchain and requires an unused output directory.

```sh
python3 verification/solo5-speed/prove-prefix.py build/checked-add build/prefix-proof --replay
```

### Calibrated campaign

The [C/C pairs](placement.json) on the ten-vCPU ARM64 VM gave 75th-percentile spreads of 1.976× on CPU 0, 1.312× on CPU 1, 1.552× on CPU 5 and 1.326× on CPU 9. [Replay](../../tests/optimization/replay-placement.py) verifies both guest hashes and reproduces CPU 1 from the schedule and observations. The large spread between executions of the same binary shows that the compiler cannot explain all of the within-pair variance. The experiment does not identify a physical core or the cause of host scheduling decisions.

With `FENRIR_BENCH_CPU=1`, the [installed Solo5 campaign](kernels/929a883-3/solo5-arm64-spt/score.json) at 929a883 measured **1.171×** (0.998–1.319), starting load 38.95. Only search remained **undetermined**, at 1.437× (0.894–2.009583). The unrounded upper endpoint exceeds 2.0. The [Mac run](kernels/929a883-3/macos-arm64/score.json) passed at 0.600× (0.544–0.659). Keep CPU 1 fixed for subsequent measurements and investigate how to reduce the generated work further.

```sh
python3 benchmarks/attribution/placement.py "$work/solo5-arm64-spt/prover" build/placement.json
python3 tests/optimization/replay-placement.py
```

## Region instruction selection

The [checked pass](../../benchmarks/optimization/compact/README.md) pairs adjacent field loads, shortens intra-section literal references, replaces simple branch diamonds with conditional moves and removes jumps to the next instruction. The first Mac assembly attempt also shortened addresses of constructor data, which the assembler rejected across sections. The final rule permits only byte literals in the current text section. An early proposal mistook literal moves for register moves. The checker rejected it. Boolean moves now use their own rule.

The [trial](compact/times.json) on CPU 1 on 12 December 2026 linked the same selected region with and without the new rules. Timings use one warmup and 24 alternating pairs of 100,000 rounds. The separate instrumented Linux binaries trap if execution leaves the region. They counted 6,494 generated instructions for search and 4,870 for checking, down from 6,767 and 5,059. Guest mutations and completed-work checks passed. These observations cover the four rules together.

| Target | Search / prior region (95%) | Check / prior region (95%) |
|---|---:|---:|
| Solo5 SPT | 0.934 (0.884–0.985) | 0.807 (0.740–0.957) |
| macOS ARM64 | 0.965 (0.906–1.043) | 0.953 (0.841–1.074) |

Both SPT intervals favored compaction. Mac improvement remains UNKNOWN. At `369c9f7` only the SPT standalone RC driver gained default compaction. The [seven native builds](compact/cases.json) matched the executable model's 69 outcomes and one another's trap locations. [Replay](../../tests/optimization/replay-compact.py) checks the baseline decisions and original instruction windows, reconstructs the four assemblies, recomputes paired intervals, and rejects 12 corruptions per SPT lane. It includes exact fallback, stale output and required-mode checks.
