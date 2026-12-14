# Fenrir

Fenrir is an experimental functional language for ARM64. Write small, typed
functions, handle their effects, and run tasks that share work through channels.
Fenrir compiles to native programs on Apple Silicon and to Solo5 guest images.

[Read the guide](docs/guide/index.md) · [Preview the docs site](docs/README.md) · [Browse examples](examples) · [Language reference](spec/tc1/SURFACE.md) · [Project status](docs/guide/status.md)

```lisp
(define sum {I64 --> I64}
  n -> (if (<= n 0) 0 (+ (sum (- n 1)) n)))
```

This function adds the integers from 1 to `n`. The type says it takes a
signed 64-bit integer and returns one. Arithmetic is checked, so a result
that doesn't fit stops the program at the offending expression.

## Build a native ARM64 program

On an Apple Silicon Mac with Nix and the Apple Command Line Tools, run
these commands from the repository root.

```sh
nix build .#fenrir
./result/bin/fenrir build --target macos-arm64 examples/recursive-sum.fen -o ./sum
./sum 10
```

You should see `55`. [Walk through the example](docs/guide/start.md) or
[set up Solo5](docs/NATIVE_GUIDE.md).

## What makes Fenrir interesting?

- **Effects have handlers.** A function can ask for a configuration value or
  log a message. Its caller decides how to answer. [Try a countdown](docs/guide/effects.md).
- **You can explore different schedules.** Give two tasks one doughnut and
  find out who can get it. [Meet Bandit and Waffles](docs/guide/tasks.md).
- **The language rules run too.** Fenrir can compare a native run with
  the behavior allowed by its rules, written in Shen. This caught a bug
  where a cancelled task still produced an event. [See how it works](docs/guide/compiler.md).

## Where we are

Fenrir is a **developer preview**. The [example applications](docs/guide/applications.md)
include an HTTP service, a log processor and a worker that recovers after a crash.

Our first compiler proof follows [a three-line addition program](verification/add-image/pair.fen)
from source to a Solo5 executable. Starting with the arguments in memory,
we can follow the model through addition to printed digits or an overflow
message. We still need to prove that the real program reaches that starting
point and that every permitted run terminates with the right output. [Read the proof overview](docs/guide/verification.md)
or [follow the current work](verification/add-image/GRADUATION.md).
