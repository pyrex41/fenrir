# Reference desk

## Language and tools

- [Language surface](https://github.com/pyrex41/fenrir/blob/master/spec/tc1/SURFACE.md) for syntax, types and expressions.
- [Native guide](https://github.com/pyrex41/fenrir/blob/master/docs/NATIVE_GUIDE.md) for macOS and Solo5 setup, traps and replay.
- [Standalone execution profile](https://github.com/pyrex41/fenrir/blob/master/spec/native/standalone-v1.json) for target limits.
- [Example programs](https://github.com/pyrex41/fenrir/tree/master/examples) for closures, recursion, effects and tasks.

## Build several examples

From a development checkout with the locked Shen/JIT available, choose
a fresh output directory. Each input file needs a distinct base name.

```sh
bin/fenrir build-many --target macos-arm64 -o build/examples examples/*.fen
build/examples/recursive-sum --batch 3 5 10
```

The build shares one frontend process and runtime objects across programs.
The second command runs three inputs and prints 6, 15 and 55 on separate
lines. Batch execution stops on the first invalid input or trap. It works
for non-task, reference-counted Mac executables. Run task schedules and
live-clock cases individually.

## Contributing and research

- [Repository walkthrough](https://github.com/pyrex41/fenrir/blob/master/docs/WALKTHROUGH.md) for a map of the code.
- [Service walkthrough](https://github.com/pyrex41/fenrir/blob/master/docs/PREVIEW.md) for the worker, supervisor and recovery histories.
- [Current goals](https://github.com/pyrex41/fenrir/blob/master/GOAL.md) for research priorities.
- [Proof dashboard](https://github.com/pyrex41/fenrir/blob/master/verification/add-image/GRADUATION.md) for checked results and remaining premises.
