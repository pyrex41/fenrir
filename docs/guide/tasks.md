# Tasks and channels

## Can both raccoons get breakfast?

[Bandit and Waffles](https://github.com/pyrex41/fenrir/tree/master/examples/raccoons) race for the last doughnut. The bakery closes the bag before they arrive. Closing a channel leaves its queued item available. Which raccoon gets it depends on the schedule.

A channel is a queue shared by tasks. Each raccoon runs this function.

```lisp
(define grab {(Channel Breakfast) --> Breakfast}
  bag -> (match (receive bag)
           ((Item snack) -> snack)
           (End -> Crumbs)))
```

The first receive takes the doughnut. Once the closed bag is empty, the
second receive returns `End`. The program starts Bandit with `spawn`,
runs Waffles in the parent task and waits for Bandit with `await`.
Starting Bandit first does not guarantee that he eats first.

From a checkout with the [locked Shen/JIT](https://github.com/pyrex41/fenrir/blob/master/harness/jit.sh) available, try the three questions below. The native comparison requires an Apple Silicon Mac and the Apple Command Line Tools.

```sh
src=examples/raccoons/last-doughnut.fen
bin/fenrir explain "$src"
bin/fenrir explore "$src"
bin/fenrir compare --target macos-arm64 "$src" --schedule examples/raccoons/bandit.json
```

- **Why is this legal?** `explain` shows the checked rules at each source location and a separate FIFO trace for task programs.
- **What can happen?** `explore` found 15 production schedules and two endings. Each gives exactly one raccoon the doughnut.
- **Did this executable follow the rules?** `compare` checks the observed events and result against permitted histories. A missed match with unfinished exploration stays UNKNOWN.

What would Shen have to change to **feed both raccoons under every schedule**? Adding a second send can deadlock. [Starting Bandit earlier](https://github.com/pyrex41/fenrir/blob/master/examples/raccoons/seconds.fen) feeds both in all 110 explored schedules with the same one-slot bag. [Run the four-case experiment and see the proposed language design](https://github.com/pyrex41/fenrir/blob/master/docs/design/SHEN_EXTENSIONS.md). It connects library-defined constraints, program synthesis, opaque modules, checked optimizations and proofs about the executable rules.

[Ask Shen to find the program](https://github.com/pyrex41/fenrir/blob/master/examples/synthesis/README.md) by choosing the capacity, send count and spawn order. The result includes a reason for every rejected cheaper choice.

```sh
mkdir -p build
bin/fenrir synthesize examples/synthesis/breakfast.json -o build/breakfast
cat build/breakfast/solution.fen
bin/fenrir synthesize examples/synthesis/breakfast.json --replay build/breakfast
```

## Can a cancelled child still produce an event?

A Fenrir task can start a child inside a scope. The scope owns the child. If the program abandons that scope, it must cancel the child and wait for it to finish before continuing.

A short test makes the order visible. The child waits on an empty channel and will emit `child` if it gets past the wait. The parent performs an effect called `Stop`. Its handler discards the suspended computation containing the child’s scope, closes the channel, lets another task run, then emits `after` and returns `42`. By the time the channel closes, the child should already be gone.

| Execution | Events in order | Return value |
|---|---|---|
| Shen model | `after` | `42` |
| Native runtime before the fix | `child`, `after` | `42` |

Both runs returned the expected answer. The extra event exposed the bug. The regression now checks the event sequence and the result on both native targets. [Read the program](https://github.com/pyrex41/fenrir/blob/master/tests/native/discontinue-joins-child.fen)

To reproduce the cancellation check above, run the same file through the model and the Mac runtime. Both emit only `after` and finish with `42`.

```sh
./result/bin/fenrir model --profile fenrir-native-standalone/1 tests/native/discontinue-joins-child.fen
./result/bin/fenrir run --target macos-arm64 tests/native/discontinue-joins-child.fen 0
```
