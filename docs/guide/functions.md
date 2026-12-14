# Functions and data

In [the first program](start.md), `sum` counted down to zero. What would
it take to add just the numbers 2, 5 and 9? We need a way to say which
numbers belong in the sum.

## Give the data a shape

```lisp
(datatype IntList
  Nil
  (Cons I64 IntList))
```

An `IntList` is either empty (`Nil`) or one integer followed by another
list (`Cons`). Our three numbers look like this.

```lisp
(Cons 2 (Cons 5 (Cons 9 Nil)))
```

## Handle both cases

```lisp
(define sum {IntList --> I64}
  list -> (match list
            (Nil -> 0)
            ((Cons head tail) -> (+ head (sum tail)))))
```

The type inside braces says the input is a list and the result is an
integer. Each arm of `match` describes one shape of the input. When the
first element is 2, `head` is 2 and `tail` is the list containing 5 and
9. Adding the empty list contributes zero. The whole sum is 16.

## Try the complete example

[Read list-sum.fen](https://github.com/pyrex41/fenrir/blob/master/examples/list-sum.fen).
Its `range` function builds a list from two endpoints. The type
`(Tuple I64 I64)` groups the arguments into a pair.

```sh
./result/bin/fenrir run --target macos-arm64 examples/list-sum.fen 0
```

The result pairs the sum of 1 through 10 with the list 1 through 3.
In a copy, change `(range 1 10)` to `(range 5 4)`. Which arm of `match`
will run first? The range is empty, so the first part of the result is 0.

Next, [let the caller choose a value](effects.md).
