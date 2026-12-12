# Programming with Shen in Fenrir

**Design proposal · 11 December 2026.** The breakfast experiment runs on the [existing tools](../../verification/shen-roadmap/README.md). The syntax, judgments and compiler changes below are proposals. The [roadmap](SHEN_ROADMAP.md) retains the delivery order and [owner decisions](04_DIRECTION_AMENDMENT.md).

**Implementation checkpoint, 12 December 2026.** Try [synthesis](../../examples/synthesis/README.md), [resource protocols](../../examples/protocols/README.md), [interchangeable queues](../../examples/modules/README.md), [checked optimizations](../../examples/optimization/README.md) and the [checked-add proof](../../verification/decimal/README.md). The experiments below describe the original design. The [implementation plan and evidence matrix](../../verification/extensions/README.md) record the delivered syntax, failure controls, scope and remaining obligations.

Give a library author two ways to help the compiler. They can teach Shen how to **find** a solution, and they can describe what evidence a caller must provide. The compiler should be able to discard the entire search procedure and still check the answer.

Start with a question that forces us to be precise about the answer.

[Programmable typing](#1-let-a-library-explain-why-the-second-send-would-block) · [Relational search](#2-run-the-rules-backwards-to-synthesize-a-program) · [Language extensions](#3-make-the-same-library-work-in-two-real-programs) · [Checked optimization](#4-let-the-optimizer-propose-a-rewrite-and-make-it-earn-acceptance) · [Formal reasoning](#5-prove-a-property-of-the-shen-code-that-actually-runs)

## Can the baker feed both raccoons?

In [The Last Doughnut](../../examples/raccoons/last-doughnut.fen), the baker puts one doughnut in a one-slot bag and closes it. Bandit and Waffles each try to take one. Suppose we can change only the capacity and the number of sends before the bag closes. Find the cheapest program in which both eat, regardless of who runs first.

| Slots | Sends | Completed production schedules | Observable endings |
|---:|---:|---:|---|
| 1 | 1 | 15 | Either Bandit or Waffles eats |
| 1 | 2 | 1 | Deadlock on the second send |
| 2 | 1 | 15 | Either Bandit or Waffles eats |
| 2 | 2 | 15 | Both eat |

All four typecheck. With one slot and two sends, the baker blocks before spawning the first customer. The schedule count includes executions ending in deadlock. The counts describe paths, not probabilities.

Reproduce from the repository root with Python 3 and the locked Shen/JIT. This small driver enumerates edits. Shen checks the candidates and explores production choices. The measured runs using the CLI at `440c09b` completed within 1,000 steps per path, 128 paths and 20,000 transitions per candidate.

```python
from itertools import product
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
import json

base = Path("examples/raccoons/last-doughnut.fen").read_text()
with TemporaryDirectory() as work:
    for capacity, sends in product((1, 2), repeat=2):
        source = base.replace("channel Breakfast 1", f"channel Breakfast {capacity}")
        source = source.replace("(send bag Doughnut)", " ".join(["(send bag Doughnut)"] * sends))
        candidate = Path(work) / "case.fen"
        candidate.write_text(source)
        out = Path(work) / f"{capacity}-{sends}.json"
        result = run(["bin/fenrir", "explore", str(candidate), "-o", str(out)],
                     capture_output=True, text=True, timeout=120)
        if result.returncode == 4:
            print(capacity, sends, "UNKNOWN")
            continue
        result.check_returncode()
        search = json.loads(out.read_text())["exploration"]
        assert search["complete"] and search["witnesses"]
        endings = [w["observation"]["lines"][-1] for w in search["witnesses"]]
        print(capacity, sends, search["completed_paths"], endings)
```

### 1. Let a library explain why the second send would block

The useful generalization is a protocol for filling a bounded buffer **before publishing it**. Losing track of the phase is a real bug. A send to a full buffer can be fine when a consumer is already running.

Proposed library declarations, in mathematical notation, with natural numbers `n` and `k` and a fresh identity `b` for each buffer.

```text
new(n)       -> exists b. Filling(b, n, 0)
put          : Filling(b, n, k) × Snack -> Filling(b, n, k+1)   requires k < n
publish      : Filling(b, n, k) -> Shared(b, Snack)             requires k = guests
```

The library chooses the stronger policy that there must be one snack per guest. The underlying channel still permits crumbs. For an ordinary nonblocking fill guarantee, drop the guest-count requirement. These are different library contracts over the same primitive.

**How to implement this.**

1. Add a pass after name resolution and before [monomorphic elaboration](../../frontend/elaborate.shen). Start with literal capacities, straight-line code, fresh identities and a finite list of binder states. Store the source span of each transition.
2. Libraries can declare state transitions and constraints in a closed grammar. Start with equality, order and successor on bounded naturals, membership and subset on finite effect sets, and consume-once binder transitions. Use the sequent machinery in [typing/search.shen](../../typing/search.shen) to find witnesses. Keep the first version free of arbitrary library code execution.
3. A separate, fixed pass checks the source operations, binder identities, substitutions, arithmetic and output core nodes. Recompute each obligation from the declaration and call site. A proof producer cannot omit a difficult premise. The existing [core checker](../../typing/checker.shen) and independent byte validator still check the generated artifact. Neither currently checks this new source contract.
4. Restrict the initial implementation to a private, single-owner builder. Forbid copying, storing, capturing, passing to unknown code or using the old binder after a transition. Reject unsupported control flow. Publishing consumes the builder and exposes only the specified operations. A persistent queue alone would let the caller keep an old snapshot and serve the same snack twice.

A library signature cannot certify its own implementation. Check each wrapper against a fixed primitive protocol or report its behavior as an explicit assumption. A declaration that claims `put` sends one item while its body sends two must fail verification. If the verifier cannot establish the wrapper's behavior, it cannot advertise a checked occupancy guarantee.

A rejection of the second send in the one-slot variant should point back to the first send.

```text
put #2 needs one free slot in bag b.
new established capacity 1. put #1 established occupancy 1.
The required comparison 1 < 1 is false.
The first consumer starts after publish.
```

**Test the boundary.** Reject a forged inequality, a stale builder, a certificate for another bag and an untrusted blanket rule. Use [the deliberately unsound search extension](../../typing/unsound.shen) as a pattern for the last test. A false constant is a failed obligation. A bounded solver running out of work produces UNKNOWN. A consumer already running is outside this particular protocol.

### 2. Run the rules backwards to synthesize a program

Generalize [the current inverse search](../../harness/counterexample.shen), which constructs a pending receive from a desired waiter-removal event. Let the caller provide a typed program with holes, a grammar of allowed edits and a predicate on **observable histories**.

```text
holes       capacity in {1,2}, sends in {1,2}
fixed       one producer, two guests, each consumes once, close before spawn
require     every maximal run ends Ok (Doughnut, Doughnut)
forbid      deadlock, trap, cancellation, missing guest
minimize    capacity, then sends, then core node count
```

Work backwards. Two distinct successful receives require at least two queued items in this grammar. Both sends precede any consumer, so capacity must be at least the send count. Only `(2, 2)` survives. Emit a candidate **and** a reason for every pruning decision. Check the pruning rules against unrestricted enumeration of the four cases. Drop the capacity inequality as a control and require the deadlocking candidate to reach the model.

**Now let the solver move the spawn.** I tested [a fifth program](../../examples/raccoons/seconds.fen) that starts Bandit before the baker fills a one-slot bag. Both raccoons ate in **all 110 production schedules**. If the second send blocks, Bandit can already run and free a slot. The observed macOS ARM64 and Solo5 SPT executions also matched. This fifth program was written by hand. Automatically finding it is the first synthesis goal.

```sh
bin/fenrir explore examples/raccoons/seconds.fen --paths 256 --budget 50000
```

The first puzzle's capacity argument depends on both sends preceding any consumer. A solver that still prunes all one-slot bags has encoded the answer to the first puzzle. Keep a proof of the ordering premise next to the pruning rule. Reject sharing a private builder in this case. The earlier consumer needs a different protocol that allows concurrent draining.

Use simple Shen relations over the existing expression vocabulary. Search by increasing cost, cache normalized subgoals including the effect and binder environment, and limit proposals, depth, elapsed time and output size. Pass candidates through both validators, then [explore](../../frontend/explore.shen). Feed a failing schedule back as a cheap first test of the next candidate, checking each choice for runnability again after edits.

| Question | Sufficient evidence |
|---|---|
| Can this history happen? | One validated program and one completed, replayed model witness |
| Must every history satisfy the predicate? | Nonempty, complete exploration of the stated finite problem with no failing history, or a separate theorem |
| Is this the cheapest solution? | A passing solution plus checked rejection or sound pruning of every cheaper candidate |
| Did this image behave legally on this run? | One native observation admitted by the model under the declared policy |

A cutoff can leave minimality UNKNOWN even when a candidate works. Preserve that distinction in the report. Keep native dispatch IDs separate from model step choices. The current [comparator](../../frontend/compare.mjs) checks one image execution for membership. It cannot establish the universal row.

**Second use.** Ask for the smallest cancellation history with a removed receive waiter and no child emission after abandonment. Compare search against the [task-aware forward generator](../../tools/tc1/task-generate.mjs) with equal size and time limits. Record attempts, completed runs, rule combinations, time to first failure and minimized size. The earlier H2 generator cannot produce tasks, so the earlier comparison tells us little about relative efficiency.

### 3. Make the same library work in two real programs

The [prover](../../benchmarks/prover/formula.fen) currently exposes `Empty` and `More` directly. Its [search](../../benchmarks/prover/search.fen) inspects those constructors. Start with a generic, immutable FIFO, separate from the live channel in the breakfast example.

```text
opaque Queue<A>
empty     : Unit -> Queue<A>
push      : Queue<A> × A -> Queue<A>
pop       : Queue<A> -> Empty | Next(A, Queue<A>)
each      : Queue<A> × (A -> Unit ! e) -> Unit ! e
```

1. Resolve qualified names to stable module and declaration IDs. Check the interface before reading a client. Bind opaque types to their defining module so two queues with the same representation remain distinct. Permit constructor access only in the implementation.
2. Write one implementation with a single list and one with front and reversed rear lists. Test FIFO order across rear reversal, persistence of old snapshots and traversal order. A stack can satisfy the signatures. Check it fails the FIFO laws with two distinguishable elements.
3. Migrate the prover once to `Queue<(Bool, Formula)>` and the dispatcher to `Queue<Job>`. Then switch implementations **without changing either client**. Compare proof tapes, job order, events and traps. Keep the dispatch queue distinct from the durable record of an accepted job.
4. Instantiate reachable closed uses into today's core. Key instances by interface, implementation, type arguments and effect substitution. Allocate fresh IDs, preserve definition and call-site spans, and stop growing recursive instances. Count the expanded program against the active profile's node cap. Exceeding it is a limit.
5. Start `each` with one effect variable. A pure callback gives `e = {}`. A logger gives `e = {Emit}`. A callback performing a declared `Audit` operation gives `e = {Audit}`. Enclosing the traversal in a handler removes Audit from the handled body and includes the handler clauses' own effects. A clause that emits still leaves Emit. Use the existing effect fixed point after substitution and replay the core T-Apply and T-Handle rules.

Reject an imported private constructor, mixed element types, an incompatible interface, a callback capturing a resumption and a logging callback passed to a transaction requiring purity. An effect-polymorphic traversal earns its place if both clients need it and the checker can explain each substitution. Defer open effect rows until a client needs two independently unknown tails.

### 4. Let the optimizer propose a rewrite and make it earn acceptance

Use **translation validation**. For each candidate, check a small relation between the original program and the proposed replacement before emission. Bind the evidence to the artifact hash, source node IDs, pass and checker versions, profile, memory layout and replacement. Expose a checked decision or a reason for declining in compiler diagnostics. Preserve ordinary lowering when the check fails. In a test requiring a specific optimization, fallback must fail that test.

**Start with the byte scanner.** [scan.match](../../backends/arm64/byte-scan.shen) recognizes a loop and computes actions for all 256 bytes. Both [RC](../../backends/arm64/rc-emit.shen) and [GC](../../backends/arm64/managed.shen) call it. That is an unusually small domain for an independent check.

- Split recognition from emission. Have the recognizer emit the loop and operand IDs, helper body hashes, boundary test, table, proposed vector range and layout assumptions. Start with a closed fragment of pure comparisons, branches and resolved calls.
- A second checker reads the original artifact directly. Recompute the action for each byte without calling `scan.eval`. Check each leaf returns −1, returns the current index, or recurs on the same buffer with checked index + 1. Reject any skipped effect, possible trap or reordered operand. Require every byte in the proposed vector range to advance.
- Check the end test before reading, the fallback for negative and past-end indices, and the 16-byte load bound. Compare the emitted offsets with C layout assertions in [heap.h](../../runtime/native/heap.h). Checking the table alone leaves the loop, loads and emitter outside the claim.
- Flip one action, widen the vector range over a terminating byte and move the end test after the read. Each must disable the rewrite. Compare ordinary and specialized builds at lengths 0, 1, 15, 16 and 17, invalid starts, overflow and effectful near misses. Use the HTTP parser and a second independently written parser without adding a workload name check.

**Then attack a harder rewrite.** For one match followed by reconstruction in [Perceus](../../backends/arm64/perceus.shen), check a per-branch ledger of owned fields, aliases, drops and the hollow token on normal and trapping exits. Reuse the parent only under the runtime uniqueness guard. Its child needs separate justification. The [shared-child program](../../models/compiler/shared-child.fen) at input zero must keep the other parent's observation unchanged. Omit a trap-path drop and falsely mark the shared child unique as independent controls. Compare to ordinary RC with leak checks and to GC for visible behavior.

Measure only after correctness checks pass. Use matched outputs, at least ten paired samples and the [existing scorecard](../WORK_FILE.md#4-performance-gates-and-measurement). Report validation cost separately from execution time. A checked rewrite still leaves ARM64 instruction selection and linking open.

### 5. Prove a property of the Shen code that actually runs

Start at [tc0.arithmetic](../../models/tc0/i64.shen), called by the [pure-call machine](../../models/tc0/pure-call-machine.shen). For canonical signed I64 strings A and B, define the mathematical integer s as value(A) + value(B). Under the specified KLambda environment and sufficient resources, require termination with exactly

```text
[ok canonical(s)]   when -2^63 <= s < 2^63
[trap overflow]     otherwise
```

**First lemma.** For little-endian decimal digit lists X and Y, with carry c in {0, 1}, the digit value of `tc0.i64.add-carry X Y c` is value(X) + value(Y) + c. Every output digit must be between 0 and 9.

There is a concrete trap in the induction. The clauses for one empty operand first pad it with `[0]`. The sum of the lengths increases. Try the lexicographic measure `(max(length X, length Y), exactlyOneEmpty(X,Y) ? 1 : 0)`. Padding drops the second component. Consuming two digits drops the first. A strictly natural measure is twice the first component plus the second. A carry lemma still leaves mixed-sign subtraction, comparison, parsing, canonical zero, printing and the asymmetric bounds to prove.

**Use Búri in stages.** The [Búri contract logic](https://github.com/pyrex41/buri/blob/47491e21b0747f6d62623aa9fc445c229838aa8c/docs/CONTRACT-LOGIC.md) is pinned here to the document at `47491e2`. Its certificate checker reports semantic premises and obligations. It checks the presence of a totality measure. Its acceptance alone does not prove the measure decreases.

1. Capture the actual expanded KLambda definitions and resolved dependencies under the locked Shen toolchain. Preserve the source-to-term mapping and hashes. Identify unsupported primitives or expansion steps before attempting induction. Keep the KLambda theorem conditional on the mapping until that correspondence is established.
2. Replay Búri's existing recursive map example. Then try to express the carry contract and measure on the captured term. Pin theory, evaluator, checker, host assumptions and resource policy. Use Búri's existing logic, keeping its development in its own repository.
3. Generate the derivation skeleton in Shen. Replay it with Búri's Shen and Rocq checkers. Discharge each semantic side condition in the sound contract calculus and connect the derivation to its semantic theorem. Report skeleton acceptance, remaining obligations and the actual theorem separately.
4. Change the term after capture to test identity rejection. Separately change the carry threshold from `> 9` to `> 10` and regenerate identities. The latter must fail the arithmetic claim on 9 + 1 even if the skeleton still fits. Remove the decrease argument to test the totality proof.
5. If a step is inexpressible, retain the minimal term, failing judgment and exact missing lemma. Keep checked add open. Only after that result closes should we attempt a universal claim about one-shot resumptions.

## What to build first

| Change | Deliverable | Decision test |
|---|---|---|
| 1. Bounded synthesis | A Shen relation for the breakfast holes, a concrete source printer and a model replay per candidate | Reproduce the four cases, find a one-slot solution when spawn can move, and keep truncated answers UNKNOWN |
| 2. Library obligations | A fixed source checker for fresh identities, occupancy and use, with source-linked explanations | Refuse the forged proof and stale builder even if search approves them |
| 3. Reuse | An opaque FIFO, two representations, two clients and one effect variable | Swap representations with byte-identical client sources and reject interface and effect violations |
| 4. Checked specialization | An independent scanner validator, then one ownership rewrite | Corruption blocks specialization and triggers a visible fallback |
| 5. Arithmetic | Captured KLambda, measured carry lemma and checked-add contract | Replay a theorem with disclosed assumptions or preserve the first unsupported obligation |

This is an experiment order for the five ideas. The [durable cancellation milestone](SHEN_ROADMAP.md#p4-deliver-one-service-guarantee-end-to-end) remains a separate delivery requirement. Its retry problem is a second synthesis target once the combined contract exists. Ask for a history that loses a receipt after commit and ends with a second job for the same tenant and key. A bounded failure to find one cannot certify exactly-once delivery.

Keep each answer replayable. Share identities, source spans, rule versions and input formats. Keep each judge independent of the heuristic it evaluates. A type derivation, a schedule witness, a checked rewrite and a theorem answer four different questions.
