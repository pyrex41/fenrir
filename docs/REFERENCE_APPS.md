# Fenrir Reference Applications: Rust & C Comparison Roadmap

A structured plan for four end-to-end reference applications comparing **Fenrir (Perceus RC + generic hot-path ARM64)** against idiomatic **Rust** and **C** on macOS ARM64 (and Solo5 ARM64 SPT where applicable).

Each application tests a distinct strength of Fenrir’s architecture—zero-GC deterministic memory, in-place Perceus reuse, one-shot algebraic effects, and structured concurrency—under identical wire contracts, output verification, and paired measurement rules.

---

## HTTP Server vs. API Framework (Where Woo & Axum Fit)

Before App #1, it helps to separate the two layers cleanly:

| Layer | Examples | Owns |
| --- | --- | --- |
| **HTTP Server** | **Woo** (CL + `libev`), **Hyper** (Rust), **h2o** (C) | Non-blocking event loop (`kqueue`/`epoll`), TCP accept, keep-alive, pipelining, HTTP/1.1 framing, read/write timeouts, backpressure, graceful shutdown. |
| **API Framework** | **Axum** (Rust, on Hyper + Tower), **Plug** (Elixir, on Bandit) | Routing & path/query extraction, composable middleware (auth, rate-limiting, logging, timeouts), request/response body decoding, shared state, structured error & cancellation handling. |

For Fenrir, the cleanest architecture mirrors **Woo + Axum**:
- **Transport / Event Loop (thin C host adapter, `kqueue` on macOS / Solo5 net on SPT):** handles non-blocking sockets, HTTP/1.1 framing and `413` size limits, chunked reads/writes, and multi-core `SO_REUSEPORT` worker processes (one single-threaded Fenrir image per core, zero locks).
- **HTTP Parser + API Framework (compiled Fenrir, Perceus RC):** parses HTTP/1.1 request lines, headers & bodies, dispatches routes, composes middleware via **one-shot algebraic effects** (`Auth`, `RateLimit`), and mutates in-memory state in place when unique (`rc == 1`).

---

## Shared Measurement & Fairness Rules

Every reference application must satisfy:
1. **Identical externally visible contract:** One shared test harness verifies byte-exact (or canonical) responses, error codes, edge cases, and failure/cancellation behavior across Fenrir, Rust, and C.
2. **Matched compiler flags:**
   - **Fenrir:** default Perceus RC (`FENRIR_MEMORY=rc`), checked `I64` arithmetic, verified with `FENRIR_RC_CHECK=1` (0 leaks on the benchmark workloads).
   - **Rust:** `rustc --edition=2021 -O -C overflow-checks=yes` (or `cargo build --release` with `overflow-checks = true` so arithmetic safety matches Fenrir).
   - **C:** `clang -O2 -arch arm64` with explicit bounds/overflow checks at wire boundaries.
3. **Core parity:** Report **single-core matched** results first (1 Fenrir worker vs. 1-thread Tokio/Axum vs. 1-thread C `kqueue`), then **N-core scaling** (`N` Fenrir `SO_REUSEPORT` workers vs. multi-threaded Tokio vs. `N`-process/thread C).
4. **Published metrics:** Throughput (req/s or ops/s), latency (p50 / p99 / p999), peak RSS, heap allocations & GC pauses (`0` for Fenrir RC), binary size, and lines of code (LOC).

---

## App 1: Woo-Style HTTP Server + Axum-Comparable API Service

**Status:** **Done** ([benchmarks/api/](../benchmarks/api/))

### Recorded macOS ARM64 Results (1 core, 16 keep-alive conns × 10k mixed POST/GET = 160k reqs/trial, 5 paired trials)

| Server | Req/s | p50 (µs) | p99 (µs) | p999 (µs) | RSS | Binary |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Fenrir-RC** (`kqueue` + Effects + Perceus store) | **104,558** | **141.2** | 301.8 | 345.6 | **1,904 KB** | **102 KB** |
| **Fenrir-GC** (`kqueue` + Effects + Tracing GC) | 96,415 | 150.7 | 324.6 | 363.2 | 1,968 KB | 101 KB |
| **Rust Axum 0.8 + Tokio** (`current_thread`, `overflow-checks=true`) | 99,163 | 160.8 | 244.3 | 285.0 | 3,680 KB | 1,771 KB |
| **C (`kqueue`)** (hand-written zero-alloc) | 133,820 | 114.9 | 242.8 | 287.9 | 1,824 KB | 50 KB |

- **Fenrir-RC vs. Rust Axum (1-core):** **1.05× throughput** (beats Axum on req/s and p50, **0.52× RSS**, **17× smaller binary**).
- **Fenrir-RC vs. C `kqueue`:** **0.78× throughput** (1.24× p99), with full algebraic-effect middleware and persistent radix-tree store.
- **Fenrir-RC vs. Fenrir-GC:** **1.08× throughput**, **0.93× p99**, 0 GC collections, 0 leaks (`FENRIR_RC_CHECK=1`).
- **Reproduce:** `python3 benchmarks/api/bench.py 16 10000 5`

### Workload & Wire Contract
A stateful JSON/KV HTTP/1.1 API server supporting persistent keep-alive connections, pipelining, and bounded headers/bodies:
- `POST /orders` — validates bearer token, enforces per-client rate limit, parses payload, inserts/updates order in in-memory store, returns `201 Created`.
- `GET /orders/:id` — path parameter extraction, store lookup, returns `200 OK` or `404 Not Found`.
- `DELETE /orders/:id` — removes order, returns `200 OK` or `404 Not Found`.
- `GET /stats` — returns live counts/aggregates.
- Middleware short-circuiting (`401 Unauthorized`, `429 Too Many Requests` via algebraic effects; `400 Bad Request` in Fenrir; `413 Payload Too Large` and request framing in the C host adapter).

### Implementations to Compare
| Target | Stack | What It Contrasts |
| --- | --- | --- |
| **Fenrir** | Thin `kqueue` C event loop (Woo-style, framing & `413`) + Fenrir HTTP/1.1 parser, router, effect-based middleware (`Auth`, `RateLimit`), Perceus-reused persistent store | Algebraic effect middleware (`discontinue k` short-circuiting) vs. Tower traits; zero-GC tail latency; no `Arc<RwLock>` locking per core. |
| **Rust** | `axum` + `tokio` + `tower` + `serde_json` (`overflow-checks = true`) | Industry-standard async Rust web framework; `Service`/`Layer` composition; `Arc<RwLock<HashMap>>` vs. shard-per-core. |
| **C** | Single-file `kqueue` non-blocking server + zero-alloc HTTP/1.1 parser + open-addressed hash table | Raw systems ceiling for latency, throughput, RSS, and binary size (and manual lifecycle/error-handling complexity). |

---

## App 2: Snapshotable In-Memory KV & Pub-Sub Broker (Redis-Lite)

**Status:** **Done** ([benchmarks/kv-broker/](../benchmarks/kv-broker/))

### Recorded macOS ARM64 Results (1 core, 5 paired trials, 2,672/2,672 shared Redis + `im-rc` E2E assertions passing)

**Regime A — Steady-State 50/50 `SET`/`GET` (0 active snapshots, 16 conns × 10k = 160k ops/trial):**

| Server | Req/s | p50 (µs) | p99 (µs) | p999 (µs) | RSS | Binary |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Fenrir-RC** (`kqueue` + Perceus 4-way radix store) | **118,987** | **126.0** | 265.0 | 487.0 | **1.86 MB** | **86 KB** |
| **Fenrir-GC** (`kqueue` + Tracing GC) | 119,850 | 127.0 | 252.0 | 301.0 | 2.16 MB | 85 KB |
| **Rust `tokio` + `im-rc::OrdMap`** (`current_thread`, `overflow-checks=true`) | 107,522 | 145.0 | 248.0 | 302.0 | 2.16 MB | 829 KB |
| **C (`kqueue` + manual-RC CoW radix tree)** | 122,997 | 123.0 | 245.0 | 293.0 | 1.80 MB | 50 KB |

**Regime B — Concurrent O(1) Snapshots + CoW Writes (`SNAPSHOT` → 5× `SET` → `SNAP_GET` → `SNAP_CLOSE`, 16 conns × 5k = 80k ops/trial):**

| Server | Req/s | p50 (µs) | p99 (µs) | p999 (µs) | RSS | Binary |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| **Fenrir-RC** (`kqueue` + Perceus CoW) | **117,666** | **124.0** | 288.0 | **470.0** | **1.88 MB** | **86 KB** |
| **Fenrir-GC** (`kqueue` + Tracing GC) | 118,365 | 126.0 | 260.0 | 332.0 | 2.16 MB | 85 KB |
| **Rust `tokio` + `im-rc::OrdMap`** (`current_thread`, `overflow-checks=true`) | 114,301 | 137.0 | 258.0 | 438.0 | 2.25 MB | 829 KB |
| **C (`kqueue` + manual-RC CoW radix tree)** | 119,172 | 125.0 | 278.0 | 688.0 | 1.91 MB | 50 KB |

- **Fenrir-RC vs. Rust `im-rc` (1-core):** **1.11× throughput** in Regime A (**1.03×** in Regime B), **0.84×–0.86× RSS**, **9.6× smaller binary**.
- **Fenrir-RC vs. C manual-RC CoW:** **0.97× throughput** in Regime A and **0.99× throughput** in Regime B (with lower RSS `1.88 vs 1.91 MB` and lower p999 `470 vs 688 µs` in Regime B), without writing manual refcount/CoW plumbing.
- **Fenrir-RC vs. Fenrir-GC:** **0.86× RSS** (`1.86 vs 2.16 MB`), 0 GC pauses, 0 leaks (`FENRIR_RC_CHECK=1`).
- **Reproduce:** `python3 benchmarks/kv-broker/e2e_suite.py` and `python3 benchmarks/kv-broker/bench.py`

### Workload & Wire Contract
A framed/RESP-style TCP server supporting:
- `GET <key>`, `SET <key> <val>`, `DEL <key>`
- `SNAPSHOT` / `SNAP_GET <id> <key>` / `SNAP_CLOSE <id>` — O(1) point-in-time consistent read snapshots while writes continue concurrently.
- `SUBSCRIBE <topic>` / `PUBLISH <topic> <msg>` — topic fan-out implemented in the `kqueue` C host adapter.

### Why It Highlights Perceus RC
- **No active snapshot (`rc == 1`):** Perceus mutates the radix/HAMT store **in place** with zero heap allocations.
- **Snapshot active (`rc >= 2`):** Updates automatically copy-on-write **only the modified path**, then drop back to in-place mutation the instant `SNAP_CLOSE` drops the snapshot reference.
- **Rust reference:** `tokio` + `im::OrdMap` (persistent CoW with atomic `Arc`) vs. `RwLock<HashMap>` (blocking writers).
- **C reference:** `kqueue` + hand-written CoW tree with manual refcounting (demonstrates the complexity & bug surface Perceus automates).

---

## App 3: AST Optimizer, Typechecker & Bytecode Compiler (FP² Home Turf)

**Status:** **Done** ([benchmarks/compiler-bench/](../benchmarks/compiler-bench/))

### Recorded macOS ARM64 Results (2,000 depth-9 trees = 670,436 → 165,213 AST nodes, 5 passes, 7 paired trials, 409/409 differential parity assertions passing)

| Target | Med ms | M nodes/s | Allocs/tree | GCs | Peak RSS | Binary | LOC |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| **Fenrir-RC** (Perceus RC + borrow inference + Opts 1–3) | **85.04** | **7.88** | **663.5** | **0** | **1.50 MB** | **101 KB** | **382** |
| **Fenrir-GC** (Tracing GC) | 127.15 | 5.27 | 1,677.7 | 51 | 6.39 MB | 84 KB | 382 |
| **Rust `Box<Expr>`** (`opt-level=3`, `overflow-checks=true`) | 71.29 | 9.40 | 957.5 | 0 | 1.66 MB | 470 KB | 506 |
| **Rust `bumpalo`** (`opt-level=3`, `overflow-checks=true`) | 36.20 | 18.52 | 843.2 | 0 | 1.66 MB | 455 KB | 492 |
| **C `malloc`/`free`** (`clang -O2 -arch arm64`) | 56.42 | 11.88 | 466.7 | 0 | 1.50 MB | 34 KB | 497 |
| **C bump-arena** (`clang -O2 -DUSE_ARENA`) | 34.64 | 19.35 | 466.7 | 0 | 1.42 MB | 34 KB | 497 |

- **Fenrir-RC vs. Fenrir-GC:** **1.50× faster**, **60.5% fewer allocations** (`663.5 vs 1,677.7` allocs/tree), **4.26× lower peak RSS** (`1.50 vs 6.39 MB`), **0 GC pauses** (vs 51), and **0 RC leaks** (`FENRIR_RC_CHECK=1`).
- **Fenrir-RC vs. Rust `Box<Expr>`:** **1.19× time** (`85.04 vs 71.29 ms`), **30.7% fewer allocations/tree**, **0.90× RSS**, **4.7× smaller binary**, **25% fewer LOC** (`382 vs 506`, purely functional with no `Box::new` or lifetime annotations).
- **Fenrir-RC vs. C `malloc`/`free` & Bump Arenas:** **1.51×** of C `malloc`/`free` (matched `1.50 MB` RSS, 23% fewer LOC), **2.35×** of Rust `bumpalo` (**21.3% fewer allocations/tree**), and **2.45×** of C bump-arena.
- **Reproduce:** `python3 benchmarks/compiler-bench/e2e_suite.py` and `python3 benchmarks/compiler-bench/bench.py`

### Workload & Contract
Generate deterministic expression trees, run scope checking and multi-pass AST optimizations (constant folding, dead-code elimination, alpha-renaming, beta-reduction/inlining) over a fixed corpus of large expression trees, emitting canonical bytecode + rolling hash digest.

### Why It Highlights Perceus & FP²
- Purely functional recursive ADT traversals that Perceus compiles down to **in-place tree mutations** without manual lifetime annotations or arena plumbing.
- **Rust reference:** Two idiomatic variants—(a) standard `Box<Expr>` recursive enums, and (b) `bumpalo` arena-allocated ASTs.
- **C reference:** `malloc`/`free` recursive AST vs. bump-arena C AST.
- **Metrics:** Nodes/sec, allocations/tree, peak RSS, and code complexity (LOC).

---

## App 4: Structured-Concurrency Hedged-Request Proxy

**Status:** **Done** ([benchmarks/hedged-proxy/](../benchmarks/hedged-proxy/))

### Scope of this benchmark (read before the numbers)
This is the **scheduler/cancellation core** of a hedged proxy, run in **virtual time** (Fenrir virtual clock, Tokio `time::pause`, C event-ordered timers) with deterministic replica latencies and errors. There are **no sockets**, so it measures task spawn/cancel/join + bounded-channel cost and cancellation correctness, not network throughput. Each request spawns 3 replica tasks + 1 timeout watchdog over a capacity-4 channel inside a structured scope, takes the first valid reply, then cancels and joins every loser before returning.

### Recorded macOS ARM64 Results (100,000 requests = 400,000 spawned tasks, 300,000+ cancellations, 7 paired trials)

| Target | Med ms | µs/req | Req/s | Peak RSS | Binary |
| --- | ---: | ---: | ---: | ---: | ---: |
| **Fenrir-RC** (C1 `scope`/`spawn`/`cancel`, bounded `channel`) | **170.0** | **1.70** | **588k** | **1.52 MB** | **88 KB** |
| **Rust Tokio** (`current_thread`, `JoinSet` abort+join, `overflow-checks=true`) | 298.7 | 2.99 | 335k | 1.91 MB | 700 KB |
| **C event-loop** (hand-rolled min-deadline scan over 4 tasks) | 2.15 | 0.02 | 46.5M | 1.33 MB | 33 KB |

- **Fenrir-RC vs. Tokio:** **1.76× throughput**, **0.80× RSS**, **8× smaller binary**.
- **The C row is a floor, not a competitor:** it is a 4-element array scan with no scheduler, channel, or task objects, so its cost is the hand-written special case, not a general structured-concurrency runtime. It shows what the workload costs when every task is hard-coded; it does not imply C could match Fenrir's semantics at that speed.
- **Memory stability:** Fenrir-RC peak RSS stays at 1.52 MB at 100k requests (and `FENRIR_RC_CHECK=1` reports **0 leaked objects** across 5,000-request runs, i.e. 15,000+ cancelled tasks).
- **Parity:** all three produce the identical `(ok, timeouts, errors, sum_latency_us, hash)` tuple at 6 request counts (18 checks).
- **Caveat:** Tokio's timer wheel has 1 ms resolution, which collapsed sub-millisecond replica ordering and produced different winners. The Rust version therefore scales virtual time 1000× (µs → ms); ordering semantics are identical.
- **Reproduce:** `python3 benchmarks/hedged-proxy/bench.py`

### Workload & Contract
An ingress proxy that fans each incoming request out to `K` upstream backends (with simulated tail latency, stalls, and errors), returns the first valid reply, **cancels and joins all losing upstream tasks** before responding, and enforces strict bounded channel capacity and global timeouts.

### Why It Highlights `C1` Tasks & Zero-Leak RC
- Exercises Fenrir’s `scope`, `spawn`, `cancel`, `await`, `sleep`, and bounded `channel` under `FENRIR_RC_CHECK=1` (proving **zero leaked heap objects** and **zero orphaned child events** across random cancellation schedules).
- **Rust reference:** `tokio` + `hyper` with `tokio::select!` / `JoinSet` cancellation.
- **C reference:** `kqueue` event-driven state machine with manual timer/socket teardown.
- **Metrics:** Tail latency reduction (p99/p999 under injected upstream stalls), memory stability under 100k+ cancelled requests, and cancellation-leak audit.

---

## Execution Order

1. **App 1** — Woo-style `kqueue` HTTP server + Axum-comparable API framework (`benchmarks/api/`).
2. **App 2** — Snapshotable KV & Pub-Sub broker (`benchmarks/kv-broker/`).
3. **App 3** — AST optimizer & bytecode compiler (`benchmarks/compiler-bench/`).
4. **App 4** — Structured-concurrency hedged-request proxy (`benchmarks/hedged-proxy/`).
