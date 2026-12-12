# A total carry contract on installed KLambda

The [checked-add goal](../../docs/design/SHEN_EXTENSIONS.md#5-prove-a-property-of-the-shen-code-that-actually-runs) starts inside the actual [I64 implementation](../../models/tc0/i64.shen). This command covers the carry stage. The [full checked-add proof](../decimal/README.md) builds on this audit.

## Replay

Use the locked Shen/JIT, Python 3.12 or newer, a local Git checkout of Búri containing commit `47491e21b0747f6d62623aa9fc445c229838aa8c`, and Docker with Linux amd64 support. The default repository is a sibling named `buri`. The compiler reads a fresh Git archive of the pinned revision, ignoring working tree changes. Give the command a new work directory. Expect several minutes and allow 10 GiB for the container. The locked Coq 8.18 packages are for amd64, including on Apple Silicon.

```sh
export FENRIR_SHEN_JIT="$(nix build --no-link --print-out-paths .#shen-jit)"
kernel=$(nix store prefetch-file --json \
  https://github.com/Shen-Language/shen-sources/releases/download/shen-43.7/ShenOSKernel-43.7.tar.gz \
  | python3 -c 'import json,sys; print(json.load(sys.stdin)["storePath"])')
bin/fenrir prove-carry --kernel "$kernel" --buri ../buri --fetch -o build/carry
bin/fenrir prove-carry --kernel "$kernel" --buri ../buri --debs build/carry/debs \
  -o build/carry-recheck --replay build/carry
```

The runner checks the kernel archive digest, extracts six packages after matching Búri's lock and runs the proof tools with container networking disabled. Docker may need to pull the pinned Ubuntu image. Use `--debs DIR` for an offline package cache. No partial result produces a passing report. A different executable digest, JSON library or generated binder identity prevents identical replay. For the [recorded run](../extensions/carry), use `--replay verification/extensions/carry` with its exact inputs. A new build can independently prove a new capture even if its report differs.

## What is being proved

1. [Capture](capture.shen) loads Fenrir first in a fresh JIT and reads back the installed definitions with `ps`. It retains literal strings and numbers separately from symbols. [Source mapping](capture.py) binds the 37 names, source lines, installed terms and call graph to file digests. The inventory follows the add arm, including 21 other Fenrir definitions. Kernel file blocks cover the direct helpers and relevant support code. They do not certify the kernel's full dynamic call closure. In particular, higher-order map, printing and error paths require more work. The loader, `ps`, source correspondence and Python-to-Rocq rendering remain trust boundaries.
2. [Shen](carry-cert.shen) resolves lexical variables in carry and proposes a skeleton. Python independently reconstructs the raw body. [Rendering](render.py) emits literal Búri syntax and checks the exact obligations and verdicts by computation in Rocq. The raw body uses `ECond` and `EAnd`, which the pinned structural calculus does not cover. The checker reports `body-shape`. The separate proposal replaces those constructs with nested `EIf`. Its accepted skeleton names five recursive decreases, the unreachable error case and the `shen.f-error` hypothesis. The [lowering proof](../preservation/README.md#carry-lowering) now gives identical results and a separate Búri Total derivation for the accepted body under unbounded stack and heap.
3. [Machine lemmas](Machine.v) prove continuation rules for Búri's inductive `term` using the real `KLSemantics.next`, including short-circuiting and case selection. [Carry](Carry.v) uses the **raw** term. The theorem quantifies over finite little-endian digit lists, both carry values and any Búri profile with unbounded continuation stack. The initial store contains the captured carry function and the standard primitives. Integer operations use the exact integer semantics. Neither heap allocation nor a host error function is needed.
4. For inputs X, Y and carry c, the returned list Z contains only digits 0 through 9 and satisfies `value(Z) = value(X) + value(Y) + c`. The induction rank is twice the longer length plus one when exactly one list is empty. Either padding call removes that extra one. The two arithmetic branches consume a digit from both inputs. The final partial-function error branch is unreachable. `carry_total` gives a Búri Total application contract with unchanged store, empty trace and no exceptional outcome. `carry_run` applies Búri's `term_run` to show that for any deterministic oracle and initial world some finite fuel yields that silent normal result in its executable evaluator. The proof does not use the skeleton as a premise.
5. The upstream fingerprint code overflows the locked JIT in `buri.cc-multiples`. [The adapter](narrow-hash.shen) replaces only the Horner step with repeated modular doubling and subtraction. [NarrowHash](NarrowHash.v) proves the arithmetic recurrence agrees with Búri's `lh_go` for in-range inputs. The executable adapter is tested on Búri's 19 map checks and both carry captures. Its implementation correspondence remains open. The independent Rocq checker uses the original arithmetic.

## Controls and remaining obligations

- Applying the proposed certificate to the raw term yields `stale-program`. Omitting its measure yields `missing-measure`.
- Removing the padding component from the actual rank prevents a proof of strict decrease for the left padding call.
- Changing the threshold from 9 to 10 **before capture** regenerates the program identity and produces an accepted skeleton in both checkers. On 9 + 1 the JIT now returns a single invalid digit 10. The original high-carry proof fails at the comparison. The runner requires those particular failures.
- Two signed overflow witnesses exercise the real entry point. The follow-on signed proof handles parsing canonical inputs, signed magnitude comparison and subtraction, normalization, canonical rendering and asymmetric I64 limits. Further obligations include Shen expansion and kernel correspondence, one-shot resumptions, ownership and compiled-code preservation. No universal native claim follows from this result.
