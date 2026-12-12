# Checked increments of scalar records

This isolated RC experiment recognizes functions taking one owned record followed by scalar arguments. In a case arm the function must rebuild the same variant, keeping each field unchanged or adding an argument or small positive constant to it. A second supported form selects between two such rebuilds on the parity of an argument. The proposer does not know any application names.

[Shen](propose.shen) emits the proposed instructions and addition sites. The [independent checker](check.mjs) validates the typed artifact, tuple projections, arithmetic, field identities, sites and code. It requires the ordinary direct entry and evidence that existing ownership lowering consumes and reuses the matched value on these branches. It trusts ordinary RC lowering and the managed ABI. The first parameter is the only pointer argument. Every candidate field must be an I64. Each increment can see only its own original field and an input or literal. Signed truncation makes twice the quotient by two equal the original precisely on even inputs, including the minimum signed value.

Only a reference count of one and a matching tag permit the fast path. On success the existing object is returned, so no constructor allocation, retain or release is needed. Checks and additions precede **all** stores. On failure the argument registers and object remain unchanged. The original body handles non-unique, immutable and other variants and reproduces the original overflow trap. This does not address arbitrary sharing, pointer updates, GC or the cost of traversing a parent node.

The [probe](probe.c) checks ten signed inputs, four arithmetic outcomes and three ownership states per binary. Both direct and ordinary paths are linked into separate stream builds. The mixed timing driver reuses the sum experiment's workload, expected output and paired estimator. The controls check the saved assembly and corrupt the arithmetic, ownership, layout and dependency evidence. Use the same environment as [prover profiling](../../../verification/solo5-speed/README.md).

```sh
set -e
"$d/bin/fenrir-toolchain" python3 benchmarks/optimization/fields/run.py build/fields
"$d/bin/fenrir-toolchain" python3 tests/optimization/replay-fields.py
```
