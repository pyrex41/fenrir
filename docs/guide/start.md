# Run your first program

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

## Follow the calls

Open [recursive-sum.fen](https://github.com/pyrex41/fenrir/blob/master/examples/recursive-sum.fen).

```lisp
(define sum {I64 --> I64}
  n -> (if (<= n 0) 0 (+ (sum (- n 1)) n)))

(define main {I64 --> I64}
  input -> (if (> input 500) (+ input 1) (sum input)))
```

Read `(sum 3)` as “call sum with 3”. Operators come first too.
The call expands to `(+ (sum 2) 3)`. Each smaller call adds its own number
until `(sum 0)` returns zero. Working back out gives 1, then 3, then 6.

## Predict the last line

```sh
./sum --batch 3 5 10 501
```

The four lines are `6`, `15`, `55` and `502`. The entry function
`main` takes a shortcut above 500 and adds one to the input. That guard
belongs to this example. Try 500 and 501 side by side to see the boundary.

Next, [use the same recursion pattern on a list](functions.md).
