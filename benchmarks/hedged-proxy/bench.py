#!/usr/bin/env python3
"""App 4: hedged-request proxy. Parity + zero-leak audit + paired benchmark.

Each request fans out to 3 replicas + 1 timeout watchdog, takes the first valid
reply, and cancels/joins all losers. All three implementations use virtual time
(Fenrir virtual clock, Tokio paused clock, C event-ordered timers), so the result
tuple (ok, timeouts, errors, sum_latency_us, hash) must match exactly.
"""
import os
import re
import statistics
import subprocess
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
HERE = os.path.join(ROOT, "benchmarks/hedged-proxy")
N = 100000
TRIALS = 7


def run(binary, n):
    p = subprocess.run(["/usr/bin/time", "-l", binary, str(n)], capture_output=True, text=True, check=True)
    tup = re.search(r"\(tuple[^)]*\)", p.stdout).group(0)
    m = re.search(r"ms=([\d.]+)", p.stderr)
    rss = int(re.search(r"(\d+)\s+maximum resident set size", p.stderr).group(1))
    # Fenrir's binary has no ms= line; fall back to wall time from /usr/bin/time
    wall = float(re.search(r"([\d.]+)\s+real", p.stderr).group(1)) * 1000.0
    return tup, (float(m.group(1)) if m else wall), rss / 1048576.0


def main():
    env = os.environ.copy()
    env.setdefault("FENRIR_SHEN_JIT", "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16")
    with tempfile.TemporaryDirectory() as tmp:
        fen = os.path.join(tmp, "proxy-rc")
        cbin = os.path.join(tmp, "proxy-c")
        rust = os.path.join(HERE, "rust-proxy/target/release/rust-proxy")
        subprocess.run([os.path.join(ROOT, "bin/fenrir"), "build", "--target", "macos-arm64",
                        os.path.join(HERE, "proxy.fen"), "-o", fen], env=env, check=True, capture_output=True)
        subprocess.run(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                        os.path.join(HERE, "c-proxy/proxy.c"), "-o", cbin], check=True)
        if not os.path.exists(rust):
            subprocess.run(["cargo", "build", "--release", "--manifest-path",
                            os.path.join(HERE, "rust-proxy/Cargo.toml")], check=True)

        targets = [("Fenrir-RC", fen), ("Rust Tokio", rust), ("C event-loop", cbin)]

        # 1. Parity across several request counts
        checks = 0
        for n in (1, 7, 100, 500, 2500, N):
            ref = None
            for name, b in targets:
                tup, _, _ = run(b, n)
                ref = ref or tup
                assert tup == ref, f"n={n} {name}: {tup} != {ref}"
                checks += 1
        print(f"parity: {checks} checks identical across {len(targets)} targets")

        # 2. Zero-leak audit: every request cancels >=2 losing tasks (>=20k cancellations)
        for n in (500, 5000):
            out = subprocess.check_output(
                [os.path.join(ROOT, "bin/fenrir"), "run", "--target", "macos-arm64",
                 os.path.join(HERE, "proxy.fen"), str(n)],
                env={**env, "FENRIR_RC_CHECK": "1"}, text=True, stderr=subprocess.STDOUT)
            assert "leak" not in out.lower() and "(tuple" in out, out
            print(f"leak audit n={n}: clean (FENRIR_RC_CHECK=1)")

        # 3. Paired benchmark
        res = {name: [] for name, _ in targets}
        for t in range(TRIALS):
            order = targets if t % 2 == 0 else targets[::-1]
            for name, b in order:
                res[name].append(run(b, N)[1:])
        print(f"\n=== App 4: hedged proxy, {N} requests ({N*4} spawned tasks, {N*3}+ cancellations), {TRIALS} paired trials ===")
        print(f"{'Target':<14}{'Med ms':>9}{'us/req':>9}{'Req/s':>12}{'RSS MB':>9}{'Bin KB':>8}")
        for name, b in targets:
            ms = statistics.median(r[0] for r in res[name])
            rss = statistics.median(r[1] for r in res[name])
            print(f"{name:<14}{ms:>9.2f}{ms*1000/N:>9.2f}{N/(ms/1000):>12,.0f}{rss:>9.2f}{os.path.getsize(b)/1024:>8.0f}")


if __name__ == "__main__":
    main()
