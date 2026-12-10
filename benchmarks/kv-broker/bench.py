#!/usr/bin/env python3
"""Paired benchmark runner for App 2 (KV & Pub-Sub Broker).
Measures Regime A (steady-state 50/50 SET/GET, 0 snapshots) and
Regime B (interleaved SNAPSHOT / 5x SET CoW / SNAP_GET / SNAP_CLOSE)
across Fenrir-RC, Fenrir-GC, C manual-RC CoW, and Rust tokio+im-rc."""

import os
import re
import statistics
import subprocess
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


def start_server(cmd):
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    deadline = time.time() + 10.0
    port = None
    while time.time() < deadline:
        line = proc.stderr.readline().decode(errors="replace")
        if not line:
            if proc.poll() is not None:
                raise RuntimeError(f"server exited early: {proc.returncode}")
            continue
        m = re.search(r"listening 127\.0\.0\.1:(\d+)", line)
        if m:
            port = int(m.group(1))
            break
    if port is None:
        proc.kill()
        raise RuntimeError("timed out waiting for server")
    return proc, port


def get_rss_kb(pid):
    out = subprocess.check_output(["ps", "-o", "rss=", "-p", str(pid)]).decode().strip()
    return int(out) if out else 0


def run_trial(load_bin, binary, regime, threads, ops):
    proc, port = start_server([binary, "0"])
    try:
        out = subprocess.check_output(
            [load_bin, str(port), regime, str(threads), str(ops)],
            text=True,
        ).strip()
        rss_kb = get_rss_kb(proc.pid)
        m = re.search(r"rps=([\d.]+) p50_us=([\d.]+) p99_us=([\d.]+) p999_us=([\d.]+)", out)
        return {
            "rps": float(m.group(1)),
            "p50": float(m.group(2)),
            "p99": float(m.group(3)),
            "p999": float(m.group(4)),
            "rss_mb": rss_kb / 1024.0,
        }
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


def main():
    env = os.environ.copy()
    env["FENRIR_SHEN_JIT"] = env.get(
        "FENRIR_SHEN_JIT",
        "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16",
    )
    trials = 5
    with tempfile.TemporaryDirectory() as tmp:
        fenrir_rc = os.path.join(tmp, "kv-fenrir-rc")
        fenrir_gc = os.path.join(tmp, "kv-fenrir-gc")
        c_bin = os.path.join(tmp, "kv-c")
        load_bin = os.path.join(tmp, "load")
        rust_bin = os.path.join(ROOT, "benchmarks/kv-broker/rust-kv/target/release/rust-kv")

        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/kv-broker/build-mac.sh"), fenrir_rc],
            env={**env, "FENRIR_MEMORY": "rc"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/kv-broker/build-mac.sh"), fenrir_gc],
            env={**env, "FENRIR_MEMORY": "gc"},
            check=True,
        )
        subprocess.run(
            [
                "clang", "-O2", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                os.path.join(ROOT, "benchmarks/kv-broker/c-server/server.c"),
                "-o", c_bin,
            ],
            check=True,
        )
        subprocess.run(
            [
                "clang", "-O2", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                os.path.join(ROOT, "benchmarks/kv-broker/load.c"),
                "-lpthread", "-o", load_bin,
            ],
            check=True,
        )

        targets = [
            ("Fenrir-RC", fenrir_rc),
            ("Fenrir-GC", fenrir_gc),
            ("Rust im-rc (1t)", rust_bin),
            ("C manual-RC CoW", c_bin),
        ]

        for regime, threads, ops, label in [
            ("steady", 16, 10000, "Regime A: Steady-State 50/50 SET/GET (0 snapshots, 16 conns x 10k = 160k ops/trial)"),
            ("snapshots", 16, 5000, "Regime B: Concurrent O(1) Snapshots + CoW Writes (16 conns x 5k = 80k ops/trial)"),
        ]:
            print(f"\n=== {label} ===")
            results = {name: [] for name, _ in targets}
            for t in range(trials):
                order = targets if t % 2 == 0 else list(reversed(targets))
                for name, binary in order:
                    r = run_trial(load_bin, binary, regime, threads, ops)
                    results[name].append(r)

            print(f"{'Target':<18} {'Req/s':>10} {'p50 us':>8} {'p99 us':>8} {'p999 us':>9} {'RSS MB':>8} {'Bin KB':>8}")
            print("-" * 75)
            for name, binary in targets:
                rs = results[name]
                bin_kb = os.path.getsize(binary) / 1024.0
                print(
                    f"{name:<18} "
                    f"{statistics.median(r['rps'] for r in rs):>10,.0f} "
                    f"{statistics.median(r['p50'] for r in rs):>8.1f} "
                    f"{statistics.median(r['p99'] for r in rs):>8.1f} "
                    f"{statistics.median(r['p999'] for r in rs):>9.1f} "
                    f"{statistics.median(r['rss_mb'] for r in rs):>8.2f} "
                    f"{bin_kb:>8.0f}"
                )


if __name__ == "__main__":
    main()
