# From a function to a service

A client submits a job. The service commits it. The worker dies before the acknowledgement reaches the client. What should happen when the client retries?

Here is the transaction in the Fenrir worker:

```text
(define submit {(Tuple Cap I64 I64 Bytes) --> Response}
  cap key digest payload ->
    (decide cap key digest
      (atomic cap (once key)
        (lambda (u : Unit)
          (jobs-stage (Then (PutReport digest payload) (Then (RecordKey key digest) Done)))))))
```

The lambda describes the writes as data. It stores the report, records the request key and digest, and stages the job. The host checks the tenant’s key and applies the writes in one SQLite transaction. On a retry with the same digest, `decide` returns the original receipt and the database still contains one job. Reusing the key with a different digest produces a conflict.

An Erlang/OTP supervisor restarts the worker. In the recovery exercise, the Mac worker and the Solo5 guest produced the same 18 ordered events, and the Shen service model accepted both histories. [Worker source](https://github.com/pyrex41/fenrir/blob/master/examples/service/accepted-job.fen) · [Walkthrough and recorded histories](https://github.com/pyrex41/fenrir/blob/master/docs/PREVIEW.md)

## What runs today

The developer preview has immutable algebraic data types, exhaustive pattern matching, closures, checked integer arithmetic, and inferred effect sets. An effect handler can resume a suspended computation once or discard it. Tasks have scopes, and channels have bounded capacity. [Language reference](https://github.com/pyrex41/fenrir/blob/master/spec/tc1/SURFACE.md) · [Example programs](https://github.com/pyrex41/fenrir/tree/master/examples) · [Two raccoons race for the last doughnut](https://github.com/pyrex41/fenrir/tree/master/examples/raccoons)

| Application | What it exercises |
|---|---|
| [Prover and certificate checker](https://github.com/pyrex41/fenrir/blob/master/benchmarks/prover/README.md) | Recursive proof search with distinct outcomes for a proof, a countermodel, and an exhausted budget. |
| [HTTP service](https://github.com/pyrex41/fenrir/blob/master/benchmarks/http/README.md) | Parsing request bytes and routing requests behind a host transport. |
| [Framed-log processor](https://github.com/pyrex41/fenrir/blob/master/benchmarks/framed-log/README.md) | Decoding and aggregating records that cross input-chunk boundaries. |
| [Durable jobs](https://github.com/pyrex41/fenrir/blob/master/benchmarks/durable/README.md) | Transactional writes, retries, worker restart, and recovery. |

[December 2026 development measurements](https://github.com/pyrex41/fenrir/blob/master/docs/history/2026-12-13-performance.md)
cover HTTP saturation, framed-log aggregation, durable commits and compiler startup.

The core is monomorphic and shares declarations through textual includes. The standalone runtime supports 16 live child tasks. `fenrir profile` prints its limits, and `fenrir check --target TARGET SOURCE` checks whether a program can compile for that target. Durable services and remote peers use their own host runners.
