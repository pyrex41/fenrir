# Private channel builders

[The bakery](bakery.fen) uses ordinary Fenrir functions. [The library](fill.json) adds a protocol over a private, bounded buffer. It requires each successful send to advance occupancy and publication to occur at two items. Each wrapper consumes the current binding. An empty channel has a fresh identity even when its capacity matches another channel.

```sh
mkdir -p build
bin/fenrir protocol examples/protocols/fill.json examples/protocols/bakery.fen -o build/bakery.json
bin/fenrir protocol examples/protocols/fill.json examples/protocols/bakery.fen --replay build/bakery.json
bin/fenrir explore examples/protocols/bakery.fen
```

Change the capacity to 1. Ordinary channel typing permits a potentially blocking send. The extra check points to the second put and the line that filled the channel. The free-slot premise belongs to the primitive. Even replacing the library's put rule with a tautology cannot remove it. Starting a consumer early, as in [the synthesized one-slot program](../synthesis/README.md), is outside this private protocol.

## Writing a rule

A `fenrir-protocol/1` library names three wrappers in order of fresh allocation, one send, and close. The [fixed checker](../../typing/protocol.mjs) inspects their resolved core bodies including the bound variables and return values. Each step is a tuple of wrapper name, source state, destination state and guard. Only creation leaves Fresh. Only close enters Shared. States between those endpoints are library-defined. Add separate states after the first and second sends to require an exact sequence. Omit a transition to forbid it.

A rule names a reusable guard. Earlier definitions are available via `["use", name]`. Combine guards with binary `and`. The natural indices `capacity`, `used` and `next` denote initial capacity, occupancy before and occupancy after this operation. Use decimal constants 0 through 99, `lt`, `eq` and `succ`. The latter checks that the second operand is one greater. `member` and `subset` refer to literal finite effect sets or the wrapper's checked `effects`. The declaration language admits no executable Shen or new axioms. [Sequent search](../../typing/protocol-search.shen) produces an explicit derivation for each instantiated rule. The fixed checker reconstructs the steps from the dual-validated artifact and checks each proof against the original library. Replay skips library search. The ordinary core typing pipeline runs on both commands.

This check is opt-in. A successful ordinary build carries no private occupancy claim. Version 1 supports exactly the three wrappers and main, a straight-line prefix, closed literal payloads, multiple live builders and only receive access to published handles. Unsupported forms fail. This proves no general liveness property and makes no assertion that allocations or task creation cannot trap. The command returns 4 on inference exhaustion and writes no certificate. Exercise it with `--inferences 1`.
