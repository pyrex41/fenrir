#!/usr/bin/env python3
"""Paired single-core benchmark: Fenrir-RC vs Fenrir-GC vs Rust Axum vs C kqueue."""
import json
import os
import re
import resource
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]
here = Path(__file__).resolve().parent


def start_server(cmd):
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    line = proc.stderr.readline()
    m = re.search(r"listening 127\.0\.0\.1:(\d+)", line)
    if not m:
        proc.kill()
        raise RuntimeError(f"failed to start {cmd}: {line!r} / {proc.stderr.read()!r}")
    return proc, int(m.group(1))


def get_rss_kb(pid):
    try:
        out = subprocess.check_output(["ps", "-o", "rss=", "-p", str(pid)], text=True).strip()
        return int(out)
    except Exception:
        return 0


def main():
    conns = int(sys.argv[1]) if len(sys.argv) > 1 else 16
    reqs_per_conn = int(sys.argv[2]) if len(sys.argv) > 2 else 10000
    trials = int(sys.argv[3]) if len(sys.argv) > 3 else 5

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        fen_rc = tmp / "fenrir-rc"
        fen_gc = tmp / "fenrir-gc"
        c_bin = tmp / "c-kqueue"
        load_bin = tmp / "load"
        rust_bin = here / "rust-axum/target/release/fenrir-api-axum-ref"

        subprocess.check_call(["sh", str(here / "build-mac.sh"), str(fen_rc)],
                              env={**os.environ, "FENRIR_MEMORY": "rc"}, stdout=subprocess.DEVNULL)
        subprocess.check_call(["sh", str(here / "build-mac.sh"), str(fen_gc)],
                              env={**os.environ, "FENRIR_MEMORY": "gc"}, stdout=subprocess.DEVNULL)
        subprocess.check_call(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                               str(here / "c-server/server.c"), "-o", str(c_bin)])
        subprocess.check_call(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread", "-arch", "arm64",
                               str(here / "load.c"), "-o", str(load_bin)])
        if not rust_bin.exists():
            subprocess.check_call(["cargo", "build", "--release", "--manifest-path",
                                   str(here / "rust-axum/Cargo.toml")])

        targets = [
            ("fenrir-rc", [str(fen_rc), "0"], fen_rc.stat().st_size),
            ("fenrir-gc", [str(fen_gc), "0"], fen_gc.stat().st_size),
            ("rust-axum-1t", [str(rust_bin), "0", "1"], rust_bin.stat().st_size),
            ("c-kqueue", [str(c_bin), "0"], c_bin.stat().st_size),
        ]

        # Run wire conformance check on all 4 first
        subprocess.check_call([
            "python3", str(here / "check.py"),
            *[f"{name}={' '.join(cmd)}" for name, cmd, _ in targets]
        ])

        samples = {name: [] for name, _, _ in targets}
        rss_samples = {name: [] for name, _, _ in targets}
        sizes = {name: sz for name, _, sz in targets}

        for t in range(trials):
            rotated = targets[t % len(targets):] + targets[:t % len(targets)]
            for name, cmd, _ in rotated:
                proc, port = start_server(cmd)
                try:
                    # Warmup
                    subprocess.check_call([str(load_bin), str(port), "4", "1000"], stdout=subprocess.DEVNULL)
                    out = subprocess.check_output([str(load_bin), str(port), str(conns), str(reqs_per_conn)], text=True)
                    rss_kb = get_rss_kb(proc.pid)
                    data = json.loads(out)
                    assert data["errors"] == 0, f"{name} had errors: {data}"
                    samples[name].append(data)
                    rss_samples[name].append(rss_kb)
                finally:
                    proc.terminate()
                    try:
                        proc.wait(timeout=3)
                    except subprocess.TimeoutExpired:
                        proc.kill()

        print(f"\n=== APP 1: API SERVER BENCHMARK ({conns} conns x {reqs_per_conn} mixed POST/GET = {conns*reqs_per_conn:,} reqs/trial, {trials} paired trials, 1 core) ===")
        print(f"{'Server':<14} {'Req/s':>10} {'p50 (us)':>10} {'p99 (us)':>10} {'p999 (us)':>10} {'RSS (KB)':>10} {'Binary':>10}")
        meds = {}
        for name, _, _ in targets:
            rps = statistics.median(s["rps"] for s in samples[name])
            p50 = statistics.median(s["p50_us"] for s in samples[name])
            p99 = statistics.median(s["p99_us"] for s in samples[name])
            p999 = statistics.median(s["p999_us"] for s in samples[name])
            rss = statistics.median(rss_samples[name])
            meds[name] = (rps, p50, p99, p999, rss)
            sz_kb = sizes[name] / 1024.0
            print(f"{name:<14} {rps:10.0f} {p50:10.1f} {p99:10.1f} {p999:10.1f} {rss:10.0f} {sz_kb:8.0f} KB")

        rc_rps = meds["fenrir-rc"][0]
        print(f"\nFenrir-RC vs Rust Axum (1t): {rc_rps / meds['rust-axum-1t'][0]:.2f}x throughput | p99 ratio: {meds['fenrir-rc'][2] / meds['rust-axum-1t'][2]:.2f}x")
        print(f"Fenrir-RC vs C kqueue:       {rc_rps / meds['c-kqueue'][0]:.2f}x throughput | p99 ratio: {meds['fenrir-rc'][2] / meds['c-kqueue'][2]:.2f}x")
        print(f"Fenrir-RC vs Fenrir-GC:      {rc_rps / meds['fenrir-gc'][0]:.2f}x throughput | p99 ratio: {meds['fenrir-rc'][2] / meds['fenrir-gc'][2]:.2f}x")


if __name__ == "__main__":
    main()
