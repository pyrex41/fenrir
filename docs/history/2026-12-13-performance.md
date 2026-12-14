# Fenrir development measurements, 13 December 2026

Branch `perf/relay-journal` through `5efa405`. These are local Apple Silicon
development runs, with ARM64 Linux Docker for Solo5. Host load and storage
latency varied. The figures describe these runs, not release thresholds.

## HTTP: one listener, multiple Solo5 guests

Each 30-second run used 32 persistent connections. All 900,000 scheduled
requests returned valid responses. Backlog counts requests still outstanding
at the end of the offered load, before draining.

| Guests | Offered requests/s | p99 | Backlog |
|---:|---:|---:|---:|
| 4 | 8,000 | 118.3 ms | 1 |
| 8 | 10,000 | 15.4 ms | 3 |
| 8 | 12,000 | 118.9 ms | 2 |

In a separate five-second run, eight guests had 22,262 requests outstanding
at 16,000/s. The 12,000/s result is not a guaranteed capacity ceiling.

From the repository root, start the [server](../../benchmarks/http/README.md):

```sh
mkdir -p build
sh benchmarks/http/build-spt.sh build/http
python3 benchmarks/http/run-spt.py build/http 8080 --guests 8
```

In another terminal, run the Go driver. Change the rate and restart the
server with the corresponding guest count for each row.

```sh
go build -o build/http-load benchmarks/http/load.go
build/http-load -addr 127.0.0.1:8080 -rate 12000 -seconds 30 -connections 32
```

## Framed-log aggregation

`d53ae8a` allocates a group's eight pair slots on first use. This lets the
checked loop handle a repeated key without waiting for a second pair.
With 32 MiB of short records, median single-key time fell from 93.0 to
19.0 ms over 12 samples per binary. Mixed-key time rose from 17.6 to
19.1 ms in that run; a 64 MiB repeat at the same 8 KiB chunk size went
from 30.7 to 28.4 ms. There was no consistent mixed-key win.

For the 32 MiB input, repeat the standard `single-key` or `mixed` block
count from [measure.py](../../benchmarks/framed-log/measure.py) 32 times,
scaling each expected count, byte total and sum by 32. Check the optimized
build and boundary cases with:

```sh
FENRIR_SPAN_LOOP=required sh benchmarks/framed-log/build-mac.sh build/log-mac
python3 benchmarks/framed-log/check.py build/log-mac
FENRIR_SPAN_LOOP=required sh benchmarks/framed-log/build-spt.sh build/log.spt
python3 benchmarks/framed-log/check-spt.py build/log.spt
```

## Durable jobs

`5efa405` skips the coordinator when only one worker can submit. Over six
runs per configuration, median time for 128 sequential submissions went
from 348 to 326 ms. Time excluding measured VFS writes and syncs did not
improve, so the timing difference cannot be attributed to the bypass.

In a separate [ten-worker test](../../host/service/README.md#optional-fast-paths),
500 fresh submissions took 961 ms with batching disabled and 233 ms with
batching enabled. SQLite syncs fell from 512 to 100. This comparison measures
group commits, not the single-worker change.

## Compiler and executable startup

`04a8cd7` reused the frontend within [build-many](../NATIVE_GUIDE.md#build-several-programs-and-run-several-inputs).
Two alternating runs per version averaged 28.9 s before and 23.7 s after
for `examples/*.fen` (17 programs). All artifact hashes matched. Use a
fresh output directory for every run and compare against `8659eaa`.
Executable `--batch` separately amortizes process launch across inputs;
it does not reduce the startup cost of a single invocation.
