# Effects and handlers

Imagine a countdown that prints each step. In a test you might want to
silence it. In a service you might want to record each number. An *effect*
lets the countdown ask for something while a *handler* decides what happens.

## Declare the requests

```lisp
(effect Log
  (log I64 --> Unit))

(effect Config
  (limit Unit --> I64))
```

`log` takes a number and returns `unit`, a value with no extra information.
`limit` goes the other way. It needs no information and answers with a number.

## Count down

```lisp
(define countdown {I64 --> I64}
  n -> (if (<= n 0)
           (* 10 (perform Config limit unit))
           (do (perform Log log n)
               (countdown (- n 1)))))
```

`do` runs the requests in order. At zero the function asks for the limit
again and multiplies it by ten. Fenrir infers that this function uses
both `Log` and `Config`.

## Answer the requests

```lisp
(define main {I64 --> I64}
  input -> (handle Config
             ((limit u) -> 3)
             (handle Log
               ((log x) -> (emit "log" x))
               (countdown (perform Config limit unit)))))
```

The outer handler answers every limit request with 3. The inner one turns
each log request into an observable event. Run
[logging-handler.fen](https://github.com/pyrex41/fenrir/blob/master/examples/logging-handler.fen).

```sh
./result/bin/fenrir run --target macos-arm64 examples/logging-handler.fen 0
```

Expect three log events in order (3, 2, 1) and a result of 30. The command
line input is ignored here. Change the handler's 3 to 2 in a copy and
you'll get two events and 20. To silence the log instead, replace
`(emit "log" x)` with `unit`. The result stays the same.

Next, [see what happens when two tasks want the same value](tasks.md).
