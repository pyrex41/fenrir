# How the compiler works

After the frontend checks a program, you can follow it in two directions.
The model runs the language rules. The compiler builds a native executable.
Running both lets you compare the events they produce, as in the
[cancellation example](tasks.md#can-a-cancelled-child-still-produce-an-event).

Fenrir uses Shen/JIT 0.18 to run the frontend and model. The Nix flake
selects this version automatically. If you set `FENRIR_SHEN_JIT`, point it
at the installation directory containing `bin/shen-jit` and `lib/`.

Older proof records identify the exact executable used for each run.
A matching compiler output on 0.18 lets us compare results, but those
records still describe the original run.

| Step | Example question |
| --- | --- |
| Check the source | Does every arm of a match return the same type? |
| Run the model | Can a child task still emit after cancellation? |
| Build and run | What did the ARM64 program actually emit? |
| Compare | Is that sequence of events allowed by the model? |

## Follow a file through the repository

1. **Read the source.** The frontend is written in Shen. It reads a `.fen` file, resolves names, checks types and effects, and emits a JSON representation of the program. By default the JavaScript validator checks the bytes and the [fixed Shen checker](https://github.com/pyrex41/fenrir/blob/master/typing/checker.shen) verifies a derivation from [proof search](https://github.com/pyrex41/fenrir/blob/master/typing/search.shen) for the same artifact and input. Source locations travel with the artifact. [Frontend](https://github.com/pyrex41/fenrir/tree/master/frontend)
2. **Run the rules or build an executable.** Two independent Shen implementations read the validated program. The model executes its rules one step at a time. The compiler selects ARM64 instructions and emits assembly. The target toolchain assembles and links that code with the C runtime to produce a Mac executable or a Solo5 guest image. The standalone profile specifies the entry point and resource limits. [Models](https://github.com/pyrex41/fenrir/tree/master/models/tc1) · [Compiler](https://github.com/pyrex41/fenrir/tree/master/backends/arm64) · [Runtime](https://github.com/pyrex41/fenrir/tree/master/runtime/native) · [Execution profile](https://github.com/pyrex41/fenrir/blob/master/spec/native/standalone-v1.json)
3. **Compare executions.** Gleipnir explores bounded sets of programs and schedules, checks observations against the model, and retains counterexamples for replay. The harness also runs deliberately broken implementations to check whether its tests can detect the difference. [Gleipnir harness](https://github.com/pyrex41/fenrir/blob/master/harness/README.md)

## Why prove a program as small as addition?

Imagine asking Fenrir to print the sum of `-1` and `1`. The arithmetic gives
zero. What if the host accepts **zero bytes** when the program tries to
print the digit? You could see a successful exit and an empty screen.

That case turned up in a [Maude model of host replies](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/check_host_replies.py).
It explains why our current proof assumes the host writes every requested
byte. The other branch matters too. Adding one to the largest signed
64-bit integer should report overflow and point to `pair.fen:3:10`.

We use Rocq to check proofs about [this one program](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/pair.fen).
Connecting its source to every allowed run of the compiled image is
[still in progress](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/GRADUATION.md).
For a different question, [our TLA+ model](https://github.com/pyrex41/fenrir/blob/master/verification/tc1/RemoteEffect.tla)
explores what happens when a request to another task arrives twice.

## Where the ideas come from

- **Koka** is the main language influence. Its effect types make a function’s interactions with its environment visible in its type. Fenrir’s current frontend infers a finite set of effects for each function. [Koka language book](https://koka-lang.github.io/koka/doc/book.html)
- **Shen** supplies the language for writing the frontend, executable rules, and ARM64 backend. Its pattern matching lets a rule describe a machine state and the step it can take next. [Shen](https://shenlanguage.org/) · [Task machine](https://github.com/pyrex41/fenrir/blob/master/models/tc1/task-machine.shen)
- **Elixir and Erlang/OTP** informed task ownership, supervision, and recovery. OTP also supplies the supervisor in the durable-service example. [Elixir task supervision](https://hexdocs.pm/elixir/Task.Supervisor.html)
- **MirageOS and Solo5** informed the deployment goal of shipping an application and its runtime in one image with a small interface to the host. Solo5 is already a native target. [MirageOS](https://mirage.io/) · [Solo5](https://github.com/Solo5/solo5)

## Open experiments

An independent Maude model explores bounded crash-and-retry histories for the job service and compares them with Shen. A separate experiment draws on Perceus to ask when an immutable update can reuse storage in place. Even if a program uniquely owns a parent cell, another parent can still share its child. Fenrir’s native runtime defaults to Perceus reference counting with in-place reuse (`FENRIR_MEMORY=rc`), with tracing garbage collection available via `FENRIR_MEMORY=gc`. The reference-counting emitter's output passes a [frame ownership check](https://github.com/pyrex41/fenrir/blob/master/backends/arm64/ownership.shen) before it is written: a function that reads an emptied slot, overwrites a live reference or returns still holding one is rejected (`FENRIR_OWNERSHIP_CHECK=warn` reports instead; `off` skips). [Maude comparison](https://github.com/pyrex41/fenrir/blob/master/verification/maude/README.md) · [Perceus paper](https://www.microsoft.com/en-us/research/publication/perceus-garbage-free-reference-counting-with-reuse/) · [Constructor reuse experiment](https://github.com/pyrex41/fenrir/blob/master/models/compiler/README.md)

The longer-term question is whether reusable pieces of executable semantics can themselves be specialized into efficient implementations. There are smaller questions to tackle today. Which programs benefit from specialization after we check the proposed rewrite? Can you find another program whose native history disagrees with Shen? [Design direction](https://github.com/pyrex41/fenrir/blob/master/docs/design/04_DIRECTION_AMENDMENT.md) · [Preview review and reproducers](https://github.com/pyrex41/fenrir/blob/master/verification/developer-preview-review.md)
