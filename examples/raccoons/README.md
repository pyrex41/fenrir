# The Last Doughnut

Bandit and Waffles arrive at a closed bakery. The bag holds one doughnut.
The raccoon who gets there second gets the crumbs.

~~~sh
examples/raccoons/breakfast.sh
~~~

Pass `bandit` or `waffles` to rig the race. The script runs the
[Fenrir program](last-doughnut.fen) under a different scheduling policy
and announces the result it actually got.

The bag is a channel. Closing it stops new deliveries and leaves the
doughnut inside. One receive gets the queued item. The other gets End.
The tuple lists Bandit's breakfast first.

~~~sh
bin/fenrir explore examples/raccoons/last-doughnut.fen
~~~

Shen found 15 complete production schedules and two endings. For a native
rematch, choose either raccoon's dispatch file. The native scheduler makes
fewer choices than the model because it can run many steps per dispatch.

~~~sh
bin/fenrir compare --target macos-arm64 examples/raccoons/last-doughnut.fen \
  --schedule examples/raccoons/bandit.json -o breakfast-replay
bin/fenrir compare --replay breakfast-replay --image breakfast-replay/image
~~~

Swap in `waffles.json` for the other ending and pick a fresh output directory.

Want both raccoons to win? [Change the bag size and number of sends](../../docs/design/SHEN_EXTENSIONS.md). One of the four combinations strands the baker before the race starts.

[Seconds](seconds.fen) lets Bandit run before the bakery closes. That small
change lets two doughnuts pass through a one-slot bag. Check every ending.

```sh
bin/fenrir explore examples/raccoons/seconds.fen --paths 256 --budget 50000
```
