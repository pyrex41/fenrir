# Historical benchmark inputs

These six files come from `7d59cea`. The original scorecards bind the
shared paths listed in the source registry. The byte-sum experiment also
binds the two image dispatchers, the ARM64 launcher and the two emitter
sources here. The frame ownership checker changed those last three files.

[Replay](../replay-benchmarks.py) checks the archived files and remaining
live inputs against the original stamp. For the ordinary assembly comparison
it runs the **current** frontend and emitter in the checkout. Their artifact
and assembly must match the archived bytes on both targets in both memory
modes. Fresh measurements use the current registry, including the ownership
checker.
