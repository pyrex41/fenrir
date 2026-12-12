# Installed kernel rebaseline

On 12 December 2026, all four kernels produced the expected work on each target. The existing [scorecard](../../../benchmarks/kernel-scorecard.py) accepted matched host, input and shared source identities. The thresholds are 1.5× elapsed geometric mean, 2× per elapsed row and 2× peak memory. Smaller ratios are better. Intervals are the scorecard's 10,000 bootstrap draws with seed 1147.

| Target | Kernel | Pairs | Elapsed median | 95% interval | RSS ratio |
|---|---|---:|---:|---:|---:|
| macOS ARM64 vs Rust | Search | 20 | 0.909 | 0.850–0.937 | 0.813 |
| | Certificate check | 20 | 0.812 | 0.676–0.898 | 0.824 |
| | Router | 15 | 1.180 | 1.034–1.370 | 0.908 |
| | Stream | 80 | 1.912 | 1.811–1.972 | 0.925 |
| Solo5 SPT vs C | Search | 12 | 5.045 | 4.032–6.239 | 1.000 |
| | Certificate check | 12 | 4.932 | 4.739–5.575 | 1.000 |
| | Router | 12 | 1.807 | 1.659–1.909 | 1.000 |
| | Stream | 12 | 5.882 | 5.600–6.643 | 1.014 |

[macOS](macos-arm64/score.json) met the kernel thresholds at 1.136× (1.077–1.191). [Solo5](solo5-arm64-spt/score.json) exceeded them at 4.032× (3.792–4.332). Solo5 RSS includes the tender. The router passes on both. Service throughput and p99 remain unqualified. Performance alpha fails.

## Replay and reproduction

Each adjacent `reports.tar.gz` contains the three original JSON reports. This recomputes the scorecards including identities, hashes, reference choices and intervals. A successful replay includes the failing Solo5 verdict.

```sh
python3 verification/extensions/replay-benchmarks.py
```

For fresh measurements use a writable copy of the installed sources from `399a0ad`, package `g8nqbxzn8kbwf1m10dcf7fn2z1a5d7d4-fenrir-0.1-dev`. Supply Koka 3.2.3 as an absolute path in `KOKA`, Nim 2.4.0, Rust 1.99.1 and the native Solo5 ARM64 image. The Koka macOS ARM64 archive had SHA-256 `ffe84e8c679876894ac67da23066ceae1fd433e244038a7c884a4ca8b4698eb8`. Its link emitted deployment target warnings for macOS 15 objects targeting 14. We retained the benchmark flags and checked results. The package supplied Clang 21.1.8, Python 3.14.7, Node 22.23.3 and the [locked JIT](../refresh/README.md). The Solo5 image ID was `sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409`.

```sh
set -e
package=$(nix build --no-link --print-out-paths .#fenrir)
work=$(mktemp -d)
cp -R "$package/libexec/fenrir" "$work/src"
chmod -R u+w "$work/src"
cd "$work/src"
export FENRIR_MEMORY=rc FENRIR_NATIVE_BACKEND=shen
for target in macos-arm64 solo5-arm64-spt; do
  "$package/bin/fenrir-toolchain" python3 benchmarks/run-kernels.py "$target" "$work/$target"
done
```

The two runs were serial from 13:04 to 13:07 CST on a shared host with starting load averages of 12.07 and 15.85. They used default checked scanning, legacy reuse and the mixed stream. The standalone byte-sum experiment is excluded. The stream result motivates isolating work inside frame processing. Even a successful stream rewrite would leave search and certificate checking above threshold on Solo5.
