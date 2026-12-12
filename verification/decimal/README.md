# Total checked addition on captured KLambda

[CheckedAdd.v](CheckedAdd.v) starts at the installed definition of [`tc0.arithmetic`](../../models/tc0/i64.shen) on the symbol `add` and a two-element list of canonical signed I64 strings. The theorem concerns Búri's KLambda machine, with the linked global functions, exact integer primitives and no continuation stack bound. The trust boundary includes the capture and translation to KLambda. It does not reach the JIT machine code, either Fenrir native backend or the pure-call machine surrounding this call.

## Statement

A nonempty little-endian list of decimal digits represents its usual positional magnitude. The most significant digit must be positive. The empty list represents zero. Negative zero is excluded. The independently defined spelling maps each digit to its ASCII code point, reverses the digit order and adds a minus sign for negative numbers. Zero is exactly `"0"`. Inputs are these spellings for mathematical values in [−2⁶³, 2⁶³−1].

For every such pair with values x and y, put s = x + y over mathematical integers.

| Theorem | Conclusion |
|---|---|
| `checked_add_total` | Búri's Total application contract. A normal return, unchanged store, empty event trace, no exception. In range the result is `[ok canonical-text-of-s]`. Otherwise it is `[trap overflow]`. |
| `checked_add_run` | For any deterministic environment and initial world, some finite evaluator fuel returns that result. |
| `unique_spelling` | Any two canonical texts for the same signed I64 value coincide. |
| `overflow_iff` | The overflow result occurs exactly when s lies outside the signed interval. |

The overflow marker is data returned by this KLambda function. The Fenrir caller interprets it as a language trap. The proof uses induction and Búri's actual `next`, `term`, `app_sem` and `term_run`. Testing input pairs, checking a certificate skeleton and proving this statement are separate checks.

## Replay from the checkout root

Use the [carry prerequisites](../contracts/README.md#replay). Set `kernel` to the pinned kernel archive. Use a fresh directory and the same JIT and JSON library as the report for exact identity replay.

```sh
bin/fenrir prove-add --buri ../buri --kernel "$kernel" --fetch \
  -o build/checked-add --replay verification/extensions/checked-add
```

Use `--debs build/checked-add/debs` instead of `--fetch` on a second run. Omit `--replay` to qualify a new capture. Every invocation rebuilds the [carry audit](../contracts/README.md), including the upstream Búri checks, from the pinned archive. The intermediate carry report leaves signed addition open. The final stage builds the linked terms and all the additional proofs, requires closed assumption audits and checks the compiled objects with `coqchk`. Only that stage writes `checked-add.json`. A missing tool, interrupted run or resource failure gives no theorem result.

## Proof chain

1. [Resolution](terms.py) uses installed JIT terms for Fenrir and exact definition blocks in the pinned kernel archive for the list and text helpers. [Linking](link.py) builds a store of 22 Fenrir definitions and 16 kernel definitions alongside Búri's primitives. Each lookup is discharged by reduction. Only the add arm needs to run. Other arithmetic entry points and unreachable printer branches can mention globals outside this store.
2. [Lists](Lists.v) proves the tail-recursive reverse and length functions on proper lists. [Order](Order.v) and [Compare](Compare.v) justify length comparisons on stripped magnitudes and most-significant-first comparison on equal lengths. This supplies the comparison premises of [Bounds](../contracts/signed/Bounds.v).
3. [Magnitudes](Magnitudes.v) proves stripping preserves value and supplies both length and value preconditions for [borrow](../contracts/signed/Borrow.v). [Signed](Signed.v) joins magnitude addition and subtraction, with a separate canonical zero case.
4. [Strings](Strings.v) proves the kernel printer's string path and character splitting. [DigitMap](DigitMap.v) applies the lexical closure passed to the kernel's higher-order map. [TextIO](TextIO.v) proves parsing and printing for every canonical spelling. [CheckedAdd](CheckedAdd.v) combines these results with the exact asymmetric bounds.
5. The altered upper bound accepts `9223372036854775807 + 1` as `9223372036854775808` on the locked JIT. The replay requires that observation and the failure of `upper_exact` at the changed digit. The carry controls remain mandatory.

## Remaining trust and proof obligations

The [signed report](../extensions/checked-add/checked-add.json) commits to the [base capture report](../extensions/carry/report.json). The kernel archive and JIT are identified separately. The kernel parser supports only the forms used by these captured blocks. Neither parser correctness nor correspondence between JIT built-ins and kernel source has a proof. Generated binder names are significant and the closure proof names the captured digit binder. Binder drift requires a reviewed update. The structural certificate checker still lacks rules for raw `ECond` and `EAnd`. A [separate derivation](../preservation/README.md) establishes carry lowering equivalence and applies Búri’s soundness theorem under an additional unbounded heap premise. Resource bounds for a physical port, one-shot resumptions, ownership and compiler preservation need their own statements.
