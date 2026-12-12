# One interface, two queues

Run these commands at the repository root with the locked Shen/JIT. Change only the implementation argument to switch the representation.

```sh
mkdir -p build
for impl in list banked; do
  bin/fenrir elaborate examples/modules/queue.fni examples/modules/$impl.fnm examples/modules/dispatcher.fen -o build/jobs-$impl || exit
  bin/fenrir model --profile fenrir-native-standalone/1 build/jobs-$impl/solution.fen || exit
done
```

Both dispatchers audit jobs 41, 43 and 44 in that order, dispatch them for tenants 0, 1 and 0, and return 3. Job 42 is already complete. Passing the largest signed I64 as the completed count triggers Overflow after the first dispatch. This client operates on pending work supplied in memory. The durable acceptance store remains separate.

The [prover](prover.fen) ports the existing tableau search and proof checker once to the public operations. Inputs 0 through 9 select the [original corpus](../../benchmarks/prover/corpus-v1.txt) in order. The same immutable initial obligation queue can seed search and then check the result. Each proof case also tries a tape with an extra step. The [native runner](../../tests/modules/native.py) independently checks tapes, countermodels, fuel and exhaustion with the existing Python oracle.

## Writing a module

[Queue](queue.fni) exports an opaque type `Self.T`, the visible `Self.View` with its two constructors, and four operations. The client chooses a nominal instance with `(use Ready Queue Job)` and uses qualified names such as `Ready.push`. Only the implementation sees the private constructors. Distinct aliases introduce distinct types even when their arguments and layouts are identical.

In a definition or exported signature `$A` denotes the one explicit closed type argument. In a traversal, `($A --> Unit ! $e)` takes the exact effects of a callback supplied as an inline lambda. The [law client](laws.fen) specializes the same method twice for a pure callback and one emitting events. The dispatcher callback calls a helper that performs Audit. The enclosing handler discharges Audit. Its logging clause contributes Emit, while a silent clause leaves no effects.

The [driver](../../frontend/modules.mjs) uses Shen's positioned reader, [substitution and inference](../../frontend/modules.shen) and existing effect fixed point. It checks the implementation before reading the client, with an abstract element containing a function and traversal probes for pure and emitting callbacks. These probes are a check on a restricted template. Each concrete instance must still typecheck. The client is elaborated against a sealed interface first. Its opaque fields prohibit structural equality, serialization and escaping through the entry result. Temporary recursive stubs supply type signatures during this pass and never enter the generated program.

The driver instantiates used module aliases and demanded traversal variants, then checks the monomorphic source with both validators and replays its derivation. Each instantiation includes the interface, implementation, alias, argument and any effect substitution in its identity. The output consists of `solution.fen` and `module.json`. The latter records declaration positions, original use sites, inferred substitutions, generated names, core rule counts and source and checker identities. Generated lines correspond to the ordered `origins` array. To regenerate and check against a saved result, replace `-o DIR` with `--replay DIR`.

The current command accepts one generic interface and implementation per invocation, at most eight used aliases and sixteen traversal sites. The native profile limits core nodes to 2,000. Budget exhaustion is UNKNOWN. Growing instantiations, arbitrary expansion code, open effect rows and imports of private constructors are unsupported. A checked signature does not establish FIFO behavior. The tests also run a signature-compatible stack and expose the wrong order.

See the [evidence and reproduction commands](../../verification/extensions/README.md#module-campaign).
