# The Fenrir guide

Start with a function that adds numbers. Then give a function a way to talk
to its caller, and see what changes when two tasks run at once.

## Learn by running programs

1. [Run your first program](start.md) — build a native executable and predict its output.
2. [Functions and data](functions.md) — read a type, build a list and take it apart with `match`.
3. [Effects and handlers](effects.md) — change a countdown without changing its definition.
4. [Tasks and channels](tasks.md) — explore two possible endings and a cancellation bug.
5. [From a function to a service](applications.md) — retry a job after a crash.

The code is in the [examples directory](https://github.com/pyrex41/fenrir/tree/master/examples).
Run shell commands from the checkout root. You can follow the examples on
the page without installing a compiler.

## Look inside

- [Compiler](compiler.md) — how the same source reaches the model and the machine.
- [Verification](verification.md) — what a proof of checked addition must establish.
- [Developer preview](status.md) — supported targets, measurements and open release work.
- [Reference desk](reference.md) — language rules, build commands and project maps.
