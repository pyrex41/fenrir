# The raccoon has one sandwich

Fenrir's RC emitter tracks locations as empty, full, either or untracked.
Can the Boolean cover search used for the checked-add reporter recover a
merge function that supports a valid move after two control paths meet?

Run from the repository root with the locked Shen/JIT 0.16 binary in
`SHEN_JIT` and the pinned Búri toolchain prepared by the
[add-image replay](../add-image/README.md).

```sh
python3 -B verification/ownership/generate.py
python3 -B verification/ownership/replay.py build/add-image/build/final
```

The first command runs the actual `own.join-one` from
`backends/arm64/ownership.shen` on all 16 ordered pairs. It checks the
observations, binary and input hashes, generated definitions and witnesses
against retained files. Use `--write` only when deliberately regenerating
and reviewing those files. Binary hashes are specific to the recorded build.

The generator encodes empty, full, either and untracked as 00, 01, 10 and
11. The same Shen Prolog search as the reporter explores 81 partial
assignments per output bit. The independently checked covers contain
four and three patterns. The multi-output generator is vendored from
meta-spec prooflab/implicants at 6e8e2224. No sibling checkout is required.

The second command repeats generation, compiles in a fresh directory and
runs coqchk. The independent specification orders empty and full below
either, with untracked above all states. The first five closed results cover
least upper bounds, move eligibility, transfer through a join, exclusion
of a second move in the same direction and conservation of full locations.
A corrupted merge fails the bound theorem. Keeping the source full after
filling the destination fails conservation. Leaving both locations as
they started fails exclusion of a second move.

[TransferPath](TransferPath.v) adds six results using the six shared
segment theorems from meta-spec 1eeab690. For every finite direction
list, the joined state accepts exactly when both inputs accept. Every
accepted list has an execution. Every completed execution preserves
the number of full locations. Two successive moves in the same direction
are impossible. The proof uses the same progress judgment as the input
parser in [CounterPath](../add-image/CounterPath.v). All 17 results are
checked in one fresh replay.

This is a theorem about generated Boolean definitions and a separately
specified two-location move. Its connection to live Shen uses exhaustive
observations on the stated domain. The Shen evaluator, observation bridge,
instruction classification, heap aliasing and correspondence to emitted
move sequences still need separate justification. Untracked states grant
no move permission in this model. The emitter can skip checks on them.
