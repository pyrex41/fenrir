# Development rechecks on 12 December 2026

These are local Darwin ARM64 results. The clean native test checkout was `b423f066b9a65937c837bdd4ec2b772d208d399d`. The subsequent changes through `fa550e6` affected proof files, CLI proof dispatch, package contents and pure synthesis caching. The native emitter, runtime, typing and service code were unchanged. Node was 22.23.3. The Solo5 SPT arm64 image was `sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409`. The standalone profile is `fenrir-native-standalone/1`.

## P0–P2

Set `FENRIR_SHEN_JIT` to the absolute locked build directory. The original source build of Shen/JIT 0.16 had executable SHA-256 `b3ba966c117636709fe5ed96a8f20cb8db3fa700f80264c803387969e149d96b`. The channel and typing reports include the relevant hashes.

```sh
set -e
mkdir -p build
python3 tests/native/check-channels.py build/mac.json --target macos-arm64
python3 tests/native/check-channels.py build/solo.json --target solo5-arm64-spt
sh tools/aarch64/check-memory-modes.sh macos-arm64
sh tools/aarch64/check-memory-modes.sh solo5-arm64-spt
node tests/typing/matrix.mjs
node --test tests/typing/typing.test.mjs
bin/fenrir explain --replay verification/shen-roadmap/cancellation.json
node --test --test-concurrency=1 tests/aarch64/profile.test.mjs tests/typing/explain.test.mjs tests/modules/modules.test.mjs tests/typing/protocol.test.mjs tests/synthesis/synthesis.test.mjs
```

- All five channel cases passed in both layouts on [Mac](mac.json) and [Solo5](solo.json). Each memory suite passed the three negative groups, 75 annotated programs per layout and 84 RC/GC comparisons. The [Mac log](memory-mac.log) and [SPT log](memory-solo.log) retain the artifact digests with temporary directory prefixes removed.
- The [typing matrix](matrix.json) contains 11 source rows. All [ten groups](typing.tap) passed, including 3,600 C1 grammar cases, schema negatives and forged derivations. The [explanation replay](p2.log) checked input zero. The [combined run](regression.tap) passed all 29 groups.

## P3–P4 and extension controls

These runs used the Nix JIT from `663b878`, SHA-256 `7cefe322dd52be290864e0b24bee8ff867b68a847878e160d44f8ac2d67f4508`, built from the same locked source and kernel. Maude was 3.5.1. The Mac adapter used the Homebrew SQLite prefix. Run the following commands from a clean checkout with Maude available on PATH or through `MAUDE` and the [service prerequisites](../../../host/service/README.md#cancelling-a-wait).

```sh
set -e
export FENRIR_SHEN_JIT="$(nix build --no-link --print-out-paths .#shen-jit)"
python3 tests/native/discover.py macos-arm64 build/identify-mac --family
python3 tests/native/discover.py solo5-arm64-spt build/identify-spt --family
python3 host/service/check-cancellation.py build/refresh-cancellation
python3 verification/maude/check-wait.py >build/wait.json
cmp verification/extensions/refresh/wait.json build/wait.json
node --test --test-concurrency=1 tests/synthesis/synthesis.test.mjs tests/typing/protocol.test.mjs tests/modules/modules.test.mjs tests/optimization/reuse.test.mjs tests/optimization/scan.test.mjs
```

The [Mac](identify-mac/report.json) and [SPT](identify-spt/report.json) campaigns each completed 31 RC trials at input zero. The channel defect shrank from 31 to 20 nodes, retaining 11 instead of 22. The cancellation mutant shrank from 23 to 17, retaining deadlock. Both corrected cases and all 18 family cases matched on both platforms. See the reports for budgets, image identities and the distinction between shrinking and global minimality.

The new [wait graph](wait.json) agrees with the [previous run](../wait.json) except for the executable hash. The duplicate-job query on the correct model remains UNKNOWN. The [four service runs](cancellation.json) passed all ten ordinary orderings per configuration, killed three mutants and verified SQLite state across abrupt BEAM termination and retry. JIT, recovery image and Mac adapter and worker hashes changed. Case observations, durable state and control outcomes matched the earlier report.

The [30 extension controls](locked.tap) at `fcc0b1f` passed without skips, including cached refinement with a checked trap and multiple bindings. The new temperature search regenerated the [original record](../synthesis/temperature/synthesis.json) byte for byte.

## Installed CLI and applications

The local install test used a new directory outside the checkout. This is a developer rehearsal. The independent clean-machine installation gate remains open. Use an absolute package path and fresh output directories on Apple Silicon with Docker and the Solo5 image.

```sh
set -e
package=$(nix build --no-link --print-out-paths .#fenrir)
src="$package/libexec/fenrir"
work=$(mktemp -d)
cd "$work"
"$package/bin/fenrir-toolchain" sh "$src/tests/native/check-package.sh" "$package/bin/fenrir" "$work/cli"
FENRIR_TEST_WITHOUT_JS_EMITTER=1 "$package/bin/fenrir-toolchain" \
  sh "$src/tests/native/check-package-apps.sh" "$package" "$work/apps"
"$package/bin/fenrir-toolchain" sh "$src/tests/native/check-application-layouts.sh" "$work/layouts"
```

| Result | Source and evidence |
|---|---|
| Installed CLI | `fa550e6`, package `x92hi5zavraia8i346f7l8w7zpxykz39-fenrir-0.1-dev`. Profile admission, diagnostics, receipt replay, rebuilds, handler round trips and task quotas passed on both targets. [Log](installed/cli.log) |
| First application failures | At `fa550e6`, Clang rejected the narrowing conversion of the framed input leaf tag from 32 bits to 16. At `f39fb0b`, the guest linker exposed missing RC runtime symbols including `fen_drop`. Both attempts stopped before passing the rehearsal. |
| Both heap layouts | `399a0ad` uses the heap tag constant, passes matched runtime flags to each application, drops owned HTTP decisions before the next call and checks zero outstanding objects in the RC test. Both wire suites and stream fixtures passed in both modes. [Log](installed/layouts.log) |
| Installed applications | `399a0ad`, package `g8nqbxzn8kbwf1m10dcf7fn2z1a5d7d4-fenrir-0.1-dev`. The editable installed source had both JS emitters removed. Four persistence fixtures, prover searches and certificates, framed input, HTTP wire and concurrency tests, edited route rebuild and supervised worker and store recovery passed. [Log](installed/apps.log) and [summary with 26 file hashes](installed/summary.json) |
| Recovery | [Mac](installed/mac-history.json) and [SPT](installed/spt-history.json) matched all 18 events. The summary preserves original temporary paths. [Combined replay](../README.md#combined-replay) checks the archived histories at their current paths, validates the associated timing digests and compares accepted event streams. |

The logs omit ephemeral artifact paths. The summary and both history and timing pairs are unchanged. These runs check selected histories and workloads. They do not establish capacity, service p99 or unbounded delivery.

## Installed proof replay

On 12 December 2026 the [full replay](../README.md#combined-replay) used the installed CLI from `399a0ad` with the checkout driver from `4877228`, Maude 3.5.1, the cached pinned proof packages and the kernel 43.7 archive. It returned 0. The [verdict lines](installed/proof-replay.log) preserve the sequence. The carry-only stage leaves signed addition open. The signed and local stages subsequently compiled the additional theorems, ran the independent kernel checks and reproduced the retained reports. The driver checked source and JIT identities before and after rebuilding. Complete local output including temporary paths had SHA-256 `bb857439aee2b6542ee63e4f414c27402c24f174c6c33bf4d19c287a3c96cd82`.

Set `kernel` to the pinned archive and `cache` to the absolute package cache from the [arithmetic prerequisites](../../contracts/README.md#replay). Run from the checkout with Maude available and Búri in the sibling directory.

```sh
package=$(nix build --no-link --print-out-paths .#fenrir)
"$package/bin/fenrir-toolchain" python3 verification/extensions/replay.py \
  --fenrir "$package/bin/fenrir" --proofs build/installed-proof-replay \
  --buri ../buri --kernel "$kernel" --debs "$cache"
```

## Final package comparison

The 12 December rebuild at `4ead709` produced `scnhv36cbk0cr6dcxvggy079d4mlkllf-fenrir-0.1-dev`. A recursive comparison of its installed `libexec/fenrir` tree with the package at `399a0ad` found only documentation, the kernel scorecard's archived header handling and the new isolated byte-sum benchmark. The CLI, proof runners, mathematical sources, compiler and runtime were identical. [Installed development replay](installed/final-checks.log) used `--checks-only` and a separate digest preflight. The full proof rebuild is the previous row of evidence. No new native or theorem result is inferred from this comparison.

The [three sum tests](installed/final-sum.tap), all four ordinary regenerations and all eight intervals passed. The following [workflow](../../../.github/workflows/native-memory-modes.yml) commands passed locally at `b8256b0`. Results were [11 optimizer groups](installed/optimization.tap), five evidence tests and both original scorecard verdicts. The evidence tests include rejecting a swapped HTTP header between the archived and current layouts on both targets. The macOS hosted job has not been run here.

```sh
set -e
nix develop --no-update-lock-file -c node --test --test-concurrency=1 tests/optimization/scan.test.mjs tests/optimization/reuse.test.mjs tests/optimization/sum.test.mjs
nix develop --no-update-lock-file -c python3 -m unittest discover -s tests/evidence
nix develop --no-update-lock-file -c python3 verification/extensions/replay-benchmarks.py
```
