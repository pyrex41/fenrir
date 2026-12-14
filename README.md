# Fenrir

A native language with a specification you can execute.

Fenrir is an experimental, statically typed functional language that compiles ahead of time to ARM64 on macOS and Solo5. Its rules are written in Shen. You can run a Fenrir program through those rules to see when a task may run, what cancellation must clean up, and which failures a caller can observe.

The idea is to develop applications and their semantics together. Write down what a program should do, compile it, and compare what happened with what the rules permit. When the two disagree, the most useful bug report is a small program, the choices that led to the failure, and the first observable difference. An implementation agent can use that same evidence to check a repair.

[Walk the repository](docs/WALKTHROUGH.md) · [Build a native program](#build-a-native-arm64-program) · [Walk through a service](docs/PREVIEW.md) · [Explore the models](models/tc1)

## How far does the compiler proof go?

**The first end-to-end theorem is open as of 14 December 2026.** We are
following [one three-line program](verification/add-image/pair.fen) from
Fenrir source to a linked Solo5 ARM64 image. It adds two signed 64-bit
integers. The target covers all 2¹²⁸ input pairs. Each pair must admit a
launch, and every permitted execution must terminate with the exact output
and exit status, without unexpected writes, effects or faults.

| Example inputs | Required observation | What Rocq has checked so far |
| --- | --- | --- |
| `-7` and `2` | Print `-5` and exit 0 | For every in-range sum, [the proof from the wrapper call](verification/add-image/DecimalCallEntry.v) derives the result and follows the modeled decimal output and exit path, given prepared registers, a saved return address and full console writes. |
| `9223372036854775807` and `1` | Report overflow at `pair.fen:3:10` and exit 1 | For every overflowing sum, [the call reaches the reporter](verification/add-image/DecimalToReporter.v). A [separate proof](verification/add-image/DecimalOverflow.v) covers both diagnostic writes and exit under its entry conditions. Connecting the reporter’s stack save, source location update and return remains open. |

The console assumption matters. Maude found a case where the console
accepts zero bytes and the program still exits successfully.
[A Rocq proof](verification/add-image/DecimalShort.v) generalizes that
example to short replies in the model.

The [proof dashboard](verification/add-image/GRADUATION.md) tracks the
remaining work. We still need to connect executable Shen semantics and the
compiler to this image, show how launch and parsing establish the call
conditions, and cover every permitted machine execution. The latest
fragments passed incremental checks using existing dependencies. Fresh
independent replay and review of the complete theorem are pending.

## Can both raccoons get breakfast?

[Bandit and Waffles](examples/raccoons) race for the last doughnut. The bakery closes the bag before they arrive. Closing a channel leaves its queued item available. Which raccoon gets it depends on the schedule.

From a checkout with the [locked Shen/JIT](harness/jit.sh) available, try the three questions below. The native comparison requires an Apple Silicon Mac and the Apple Command Line Tools.

```sh
src=examples/raccoons/last-doughnut.fen
bin/fenrir explain "$src"
bin/fenrir explore "$src"
bin/fenrir compare --target macos-arm64 "$src" --schedule examples/raccoons/bandit.json
```

- **Why is this legal?** `explain` shows the checked rules at each source location and a separate FIFO trace for task programs.
- **What can happen?** `explore` found 15 production schedules and two endings. Each gives exactly one raccoon the doughnut.
- **Did this executable follow the rules?** `compare` checks the observed events and result against permitted histories. A missed match with unfinished exploration stays UNKNOWN.

What would Shen have to change to **feed both raccoons under every schedule**? Adding a second send can deadlock. [Starting Bandit earlier](examples/raccoons/seconds.fen) feeds both in all 110 explored schedules with the same one-slot bag. [Run the four-case experiment and see the proposed language design](docs/design/SHEN_EXTENSIONS.md). It connects library-defined constraints, program synthesis, opaque modules, checked optimizations and proofs about the executable rules.

[Ask Shen to find the program](examples/synthesis/README.md) by choosing the capacity, send count and spawn order. The result includes a reason for every rejected cheaper choice.

```sh
mkdir -p build
bin/fenrir synthesize examples/synthesis/breakfast.json -o build/breakfast
cat build/breakfast/solution.fen
bin/fenrir synthesize examples/synthesis/breakfast.json --replay build/breakfast
```

## How Fenrir is built and checked

The directories are stages of one pipeline. [Walk the repository](docs/WALKTHROUGH.md) is a reading order and a map of those stages. Open [the drawn map](docs/walkthrough.html) in a browser if you want the same path as a picture.

```mermaid
flowchart TD
  fen[".fen"] --> frontend["frontend"]
  frontend --> validation["JavaScript validation + fixed Shen proof check"]
  validation --> artifact["validated artifact JSON"]
  artifact --> model["Shen model"]
  artifact --> native["ARM64 image"]
  model --> harness["harness compares them"]
  native --> harness
```

1. **Read the source.** The frontend is written in Shen. It reads a `.fen` file, resolves names, checks types and effects, and emits a JSON representation of the program. By default the JavaScript validator checks the bytes and the [fixed Shen checker](typing/checker.shen) verifies a derivation from [proof search](typing/search.shen) for the same artifact and input. Source locations travel with the artifact. [Frontend](frontend)
2. **Run the rules or build an executable.** Two independent Shen implementations read the validated program. The model executes its rules one step at a time. The compiler selects ARM64 instructions and emits assembly. The target toolchain assembles and links that code with the C runtime to produce a Mac executable or a Solo5 guest image. The standalone profile specifies the entry point and resource limits. [Models](models/tc1) · [Compiler](backends/arm64) · [Runtime](runtime/native) · [Execution profile](spec/native/standalone-v1.json)
3. **Compare executions.** Gleipnir explores bounded sets of programs and schedules, checks observations against the model, and retains counterexamples for replay. The harness also runs deliberately broken implementations to check whether its tests can detect the difference. [Gleipnir harness](harness/README.md)

### Can a cancelled child still produce an event?

A Fenrir task can start a child inside a scope. The scope owns the child. If the program abandons that scope, it must cancel the child and wait for it to finish before continuing.

A short test makes the order visible. The child waits on an empty channel and will emit `child` if it gets past the wait. The parent performs an effect called `Stop`. Its handler discards the suspended computation containing the child’s scope, closes the channel, lets another task run, then emits `after` and returns `42`. By the time the channel closes, the child should already be gone.

| Execution | Events in order | Return value |
|---|---|---|
| Shen model | `after` | `42` |
| Native runtime before the fix | `child`, `after` | `42` |

Both runs returned the expected answer. The extra event exposed the bug. The regression now checks the event sequence and the result on both native targets. [Read the program](tests/native/discontinue-joins-child.fen)

## From language rules to a real service

A client submits a job. The service commits it. The worker dies before the acknowledgement reaches the client. What should happen when the client retries?

Here is the transaction in the Fenrir worker:

```text
(define submit {(Tuple Cap I64 I64 Bytes) --> Response}
  cap key digest payload ->
    (decide cap key digest
      (atomic cap (once key)
        (lambda (u : Unit)
          (jobs-stage (Then (PutReport digest payload) (Then (RecordKey key digest) Done)))))))
```

The lambda describes the writes as data. It stores the report, records the request key and digest, and stages the job. The host checks the tenant’s key and applies the writes in one SQLite transaction. On a retry with the same digest, `decide` returns the original receipt and the database still contains one job. Reusing the key with a different digest produces a conflict.

An Erlang/OTP supervisor restarts the worker. In the recovery exercise, the Mac worker and the Solo5 guest produced the same 18 ordered events, and the Shen service model accepted both histories. [Worker source](examples/service/accepted-job.fen) · [Walkthrough and recorded histories](docs/PREVIEW.md)

## What runs today

The developer preview has immutable algebraic data types, exhaustive pattern matching, closures, checked integer arithmetic, and inferred effect sets. An effect handler can resume a suspended computation once or discard it. Tasks have scopes, and channels have bounded capacity. [Language reference](spec/tc1/SURFACE.md) · [Example programs](examples) · [Two raccoons race for the last doughnut](examples/raccoons)

| Application | What it exercises |
|---|---|
| [Prover and certificate checker](benchmarks/prover/README.md) | Recursive proof search with distinct outcomes for a proof, a countermodel, and an exhausted budget. |
| [HTTP service](benchmarks/http/README.md) | Parsing request bytes and routing requests behind a host transport. |
| [Framed-log processor](benchmarks/framed-log/README.md) | Decoding and aggregating records that cross input-chunk boundaries. |
| [Durable jobs](benchmarks/durable/README.md) | Transactional writes, retries, worker restart, and recovery. |

[December 2026 development measurements](docs/history/2026-12-13-performance.md)
cover HTTP saturation, framed-log aggregation, durable commits and compiler startup.

The core is monomorphic and shares declarations through textual includes. The standalone runtime supports 16 live child tasks. `fenrir profile` prints its limits, and `fenrir check --target TARGET SOURCE` checks whether a program can compile for that target. Durable services and remote peers use their own host runners.

## What Shen can check

| Question | Try it | What the result covers |
|---|---|---|
| Can both raccoons eat? | [`synthesize`](examples/synthesis/README.md) | A smallest solution within the supplied grammar and bounds, with cheaper candidates accounted for. |
| Why would the second send block? | [`protocol`](examples/protocols/README.md) | A library's rules for a private channel, checked against primitive transitions and source locations. |
| Can I change the queue without changing either client? | [`elaborate`](examples/modules/README.md) | Two opaque representations, the same prover and dispatcher, and the effects of each traversal. |
| Did this rewrite preserve the required checks? | [`verify-scan` and `verify-reuse`](examples/optimization/README.md) | Independent reconstruction of restricted byte scans and RC constructor reuse. |
| Can pairing two Solo5 loads change the result? | [Shen sequents, THORN and Rocq](verification/theorems/README.md) | Ten linked search and checker rewrites preserve the modeled register result or fault. Safety requires two readable cells. |
| Does signed addition terminate and trap exactly on overflow? | [`prove-add`](verification/decimal/README.md) and [`prove-sides`](verification/preservation/README.md) | A theorem about the captured KLambda program in Búri and local results on carry lowering, branch counts, storage and register arithmetic. |
| What if Waffles brings one doughnut too many? | [Checked addition on Solo5](verification/add-image/README.md) and [the plan](verification/add-image/PLAN.md) | Rocq checks the captured program and selected Arm instruction fragments for every signed pair. The overflow proof checks mapped stack bytes and the source pointer. It caught a one-bit address width in the constructed call. Successful translation and full guest execution remain open. |

[Replay the evidence](verification/extensions/README.md#combined-replay) from the checkout. The [cancellation campaign](verification/extensions/README.md#durable-cancellation) also checks what happens when a caller stops waiting after a durable commit. It leaves the accepted job intact.

## Other development checks

- [Frame ownership](backends/arm64/ownership.shen) checks reference-counted
  register and frame slots during emission. The check covers location use
  and cleanup on normal exits. Heap aliasing and unwind cleanup still need
  separate evidence.
- [Scalar equivalence](verification/smt/README.md) compares emitted ARM64
  assembly with a Python interpretation of the artifact using Z3. The
  [Linux ARM64 benchmark](tools/aarch64/BENCHMARK.md) exercises the
  restricted call compiler.
- [Remote effects](verification/tc1/README.md) covers same-key replay
  and signature mismatch refusal. Losing the entire supervisor VM can
  make a committed request appear undelivered. A peer can also change
  behavior without changing its signature. Both cases have reproducible
  counterexamples.

## Release status

The [installed rehearsal](verification/extensions/refresh/README.md#installed-cli-and-applications) ran all four applications on both targets with the JavaScript emitters removed.

On 12 December 2026, **both installed kernel scorecards passed** at `369c9f7`. The [Solo5 ARM64 SPT build](verification/solo5-speed/kernels/369c9f7/solo5-arm64-spt/score.json) took 1.154× optimized C time across the four kernels, down from [4.032×](verification/extensions/kernels/README.md). [macOS ARM64](verification/solo5-speed/kernels/369c9f7/macos-arm64/score.json) took 0.825× the selected reference times. Search was the narrowest Solo5 pass, with a 95% upper bound of 1.976× against a 2.0× limit. [Measurements and earlier trials](verification/solo5-speed/README.md) · [Inspect compiler decisions](docs/NATIVE_GUIDE.md#inspect-a-checked-optimization)

Independent clean-machine installation, service capacity and p99 remain open. The arithmetic proof assumes faithful capture and translation. JIT correspondence and whole-program native preservation remain open. [Alpha plan](docs/WORK_FILE.md) · [Original roadmap evidence](verification/shen-roadmap/README.md) · [Backend migration](verification/backend-migration/README.md)

## Build a native ARM64 program

On an Apple Silicon Mac with Nix and the Apple Command Line Tools, first build the Fenrir toolchain from a checkout:

```sh
git clone https://github.com/pyrex41/fenrir.git
cd fenrir
nix build .#fenrir
```

Nix puts the CLI at `./result/bin/fenrir`. Use it to compile the example into an executable, then run that executable with input `10`. It prints `55`, the sum of 1 through 10.

```sh
./result/bin/fenrir build --target macos-arm64 examples/recursive-sum.fen -o ./sum
./sum 10
```

On macOS ARM64, compile a set of programs into a new directory with one
toolchain lookup, one Shen frontend process and shared runtime objects.
Each source is independently elaborated and validated before lowering.
Output names must be distinct. The process and its scratch files last
only for this invocation.

```sh
bin/fenrir build-many --target macos-arm64 -o build/examples examples/*.fen
build/examples/recursive-sum --batch 3 5 10
```

This prints `6`, `15`, and `55` on separate lines. `--batch` runs signed
integer inputs in order in one process, including each program's normal
emits. It stops on the first invalid input or trap. It is available for
non-task reference-counted Mac executables from `build` or `build-many`.
Task schedules and live-clock suffixes require individual runs.

To reproduce the cancellation check above, run the same file through the model and the Mac runtime. Both emit only `after` and finish with `42`.

```sh
./result/bin/fenrir model --profile fenrir-native-standalone/1 tests/native/discontinue-joins-child.fen
./result/bin/fenrir run --target macos-arm64 tests/native/discontinue-joins-child.fen 0
```

The Solo5 target uses an ARM64 Linux Docker engine and the Solo5 toolchain image. The native guide covers setup, source-located traps, and recording and replaying runs. [Native guide](docs/NATIVE_GUIDE.md)

## Where the ideas come from

- **Koka** is the main language influence. Its effect types make a function’s interactions with its environment visible in its type. Fenrir’s current frontend infers a finite set of effects for each function. [Koka language book](https://koka-lang.github.io/koka/doc/book.html)
- **Shen** supplies the language for writing the frontend, executable rules, and ARM64 backend. Its pattern matching lets a rule describe a machine state and the step it can take next. [Shen](https://shenlanguage.org/) · [Task machine](models/tc1/task-machine.shen)
- **Elixir and Erlang/OTP** informed task ownership, supervision, and recovery. OTP also supplies the supervisor in the durable-service example. [Elixir task supervision](https://hexdocs.pm/elixir/Task.Supervisor.html)
- **MirageOS and Solo5** informed the deployment goal of shipping an application and its runtime in one image with a small interface to the host. Solo5 is already a native target. [MirageOS](https://mirage.io/) · [Solo5](https://github.com/Solo5/solo5)

## Open experiments

An independent Maude model explores bounded crash-and-retry histories for the job service and compares them with Shen. A separate experiment draws on Perceus to ask when an immutable update can reuse storage in place. Even if a program uniquely owns a parent cell, another parent can still share its child. Fenrir’s native runtime defaults to Perceus reference counting with in-place reuse (`FENRIR_MEMORY=rc`), with tracing garbage collection available via `FENRIR_MEMORY=gc`. The reference-counting emitter's output passes a [frame ownership check](backends/arm64/ownership.shen) before it is written: a function that reads an emptied slot, overwrites a live reference or returns still holding one is rejected (`FENRIR_OWNERSHIP_CHECK=warn` reports instead; `off` skips). [Maude comparison](verification/maude/README.md) · [Perceus paper](https://www.microsoft.com/en-us/research/publication/perceus-garbage-free-reference-counting-with-reuse/) · [Constructor reuse experiment](models/compiler/README.md)

The longer-term question is whether reusable pieces of executable semantics can themselves be specialized into efficient implementations. There are smaller questions to tackle today. Which programs benefit from specialization after we check the proposed rewrite? Can you find another program whose native history disagrees with Shen? [Design direction](docs/design/04_DIRECTION_AMENDMENT.md) · [Preview review and reproducers](verification/developer-preview-review.md)
