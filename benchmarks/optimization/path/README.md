# Fusing one owned parent and child update

A function matches an owned node and rebuilds it with one field changed. In that field it calls a [checked scalar updater](../fields/README.md) with the old child and the same scalar arguments. [Shen](propose.shen) proposes the selector from the shape of the integer expression and a candidate leaf. The [verifier](check.mjs) proves each possible route separately, including the unchanged fields, scalar argument order and selected child. Only the parent entry is modified.

For nonnegative key `k`, the product `m * (k / m)` lies between zero and k when m is positive. Subtracting it gives a remainder strictly below m. The rule requires m to equal the number of children times the stride, both powers of two. The index is the remainder divided by the stride. A bit extract therefore selects the right field. The verifier evaluates source comparisons for every value in this finite index range. Only pure comparisons of the index to constants are permitted. Both parent and child must have reference count one and the expected tags. A child shared by two fields fails this test.

The proposal holds the parent in x15, which is excluded from input and temporary registers. The leaf checks arithmetic before writing. On success the parent already points to the updated child, so only the leaf fields change. On any guard failure the parent argument is restored and the original code receives all its arguments intact. This relies on the ordinary RC ownership contract. It does not authorize mutation of arbitrary reachable graphs.

The [probe](probe.c) covers 20 keys, four sharing arrangements and four arithmetic outcomes. Run in the same environment as the [attribution experiments](../../../verification/solo5-speed/README.md).

```sh
set -e
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/path/run.py build/parent
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-fields.py
```

## Composition with checked byte summation

After the standalone path experiment, apply the [byte reduction](../sum/README.md) to the checked output. Each pass retains its own decision. The [composition driver](combined.py) requires unchanged inputs, compares the generated output with the full stream oracle, and runs the same block checks on ordinary, combined and C guests before timing.

```sh
set -e
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/path/combined.py build/parent build/combined
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-stream.py
```
