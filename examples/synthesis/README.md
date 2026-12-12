# Ask Shen to fill in a program

Run in the checkout with the locked Shen/JIT. Give each search a fresh directory. Read the printed program, then replay against the original sketch.

```sh
mkdir -p build
for q in breakfast cancel temperature; do
  bin/fenrir synthesize examples/synthesis/$q.json -o build/$q || exit
  cat build/$q/solution.fen
  bin/fenrir synthesize examples/synthesis/$q.json --replay build/$q || exit
done
```

[Breakfast](breakfast.json) asks for two successful receives, with Bandit and Waffles each emitting their result. Change the launch domain to just `["closed"]` to require that the child starts after the bag closes. The cheapest successful program now needs two slots. Run with `--mode enumerate` to send every substitution through the model. Use `--mode supply` to keep the item-count constraint while dropping the ordering rule. The one-slot closed bag now reaches a deadlock on its second send. In the full sketch, allowing the child to start earlier frees a slot.

[Cancellation](cancel.json) asks for a witness of a waiter removed before abandonment. It also requires every completed production path to emit only `after` and return 42. The explicit yield is a choice. A schedule may run the receiver even without it. [Temperature](temperature.json) asks for a checked I64 expression matching four Celsius-to-Fahrenheit examples. Values outside those examples are unconstrained. Intermediate multiplication can overflow and division truncates toward zero.

## Sketch format

A `fenrir-sketch/1` JSON object lists `holes` as triples of name, type and finite alternatives. Use `"$name"` in a typed position. Repeated occurrences share the same choice. Literals are strings. The three closed program forms are the following.

| Form | Choices |
|---|---|
| `["share", Type, Item, Empty, LabelA, LabelB, Capacity, Count, Phase]` | Two single-read consumers and one producer. Capacity and Count are 1–8. Phase is `closed` or `open`, placing spawn after close or before the first send. |
| `["scope", Worker, Pause, Finish]` | Worker does `receive` or `yield` before emitting. Pause is `none` or `yield`. Finish is `resume` or `discontinue`. |
| `["return", Expr]` | Expr is an I64 constant or hole, `input`, or a binary tree `[op, left, right]` with +, -, * or /. |

Each entry in `cases` gives an I64 input and the complete ordered lines expected on a successful exit. The optional `require` in the scope sketch adds an existential event predicate. Counts of matching paths come from the explorer before it merges equivalent visible outcomes. `minimize` names the capacity and count holes in priority order. The last cost component is always the validated core expression count. Equal costs retain the first assignment in domain order.

The [Shen relation](../../harness/synthesis.shen) backtracks over the domains, derives necessary conditions from the goal and orders substitutions. The [printer](../../frontend/sketch.shen) uses closed syntax. For expressions a failing input becomes a constraint on remaining substitutions. The [independent checker](../../frontend/sketch.mjs) recomputes each learned rejection with checked BigInt arithmetic. A previous task schedule can reject another program only after a fresh, complete production replay. A different set of runnable tasks invalidates the hint. A surviving candidate needs full exploration.

Replay reconstructs the Cartesian product without loading the synthesis search, reprints sources, reruns frontend validation and fixed proof checking, re-executes model histories and checks costs and output bytes. The grammar, printer, frontend, model, observation projection and fixed checks are assumptions. The program path inside the scratch directory is always `solution.fen` for stable source maps. Use the original input and a matching checker revision.

## Limits and verdicts

The sketch is limited to 16 KiB, 8 holes, 16 values per hole, 64 assignments, 128 terms, expression depth 12 and 16 input cases. Invalid or unsupported sketches are errors. The default model limits per case are 1,000 steps per path, 256 paths and 50,000 transitions. Lower these with `--fuel`, `--paths` or `--budget`. Use `--proposals` to cap candidates sent to validation, up to 64. Each subprocess has a 120-second timeout. The CLI returns 2 on an unavailable check or invalid evidence.

`BOUNDED_MINIMUM` (exit 0) means the best program satisfies every case within complete explorations and every cheaper assignment is accounted for. `UNKNOWN` (exit 4) includes no solution found, interrupted search, or an unresolved cheaper alternative. A working program can still be written when minimality is unknown. Inspect `best` together with the verdict and unresolved rows in `synthesis.json`. A witness of a bad observation can reject a candidate early. A partial good history cannot accept one.

The [development matrix](../../verification/extensions/README.md) separates model results from native receipt checks.

During refinement the producer caches ground I64 subexpressions within one batch of learned examples. Each key includes the checked arithmetic context, the value of the input binder and the ordered term after hole substitution. The cache stores traps as well as integers. Task schedules, channel operations and source judgments never enter it. Replay recomputes refutations with the independent arithmetic checker. The regression compares division by zero, positive and negative bindings and a shared numerator against full enumeration.
