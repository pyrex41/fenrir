#!/usr/bin/env python3
"""Paired benchmark runner for App 3 (AST Optimizer & Bytecode Compiler).
Compares Fenrir-RC, Fenrir-GC, Rust Box<Expr>, Rust bumpalo, C malloc/free, and C bump-arena
on 2,000 depth-9 trees per trial (7 paired trials)."""

import os
import re
import statistics
import subprocess
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


def run_once(binary, iters, depth):
    # Use /usr/bin/time -l on macOS to capture peak RSS
    proc = subprocess.run(
        ["/usr/bin/time", "-l", binary, str(iters), str(depth)],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        check=True,
    )
    out = proc.stdout.strip()
    m = re.search(r"orig=(\d+) opt=(\d+) bc=(\d+) hash=(\d+) ok=(\d+) ms=([\d.]+)", out)
    m_alloc = re.search(r"allocs=(\d+) gcs=(\d+)", out)
    m_rss = re.search(r"(\d+)\s+maximum resident set size", proc.stderr)
    rss_bytes = int(m_rss.group(1)) if m_rss else 0
    return {
        "orig": int(m.group(1)),
        "opt": int(m.group(2)),
        "ms": float(m.group(6)),
        "allocs": int(m_alloc.group(1)) if m_alloc else 0,
        "gcs": int(m_alloc.group(2)) if m_alloc else 0,
        "rss_mb": rss_bytes / (1024.0 * 1024.0),
    }


def main():
    env = os.environ.copy()
    env["FENRIR_SHEN_JIT"] = env.get(
        "FENRIR_SHEN_JIT",
        "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16",
    )
    iters, depth, trials = 2000, 9, 7

    with tempfile.TemporaryDirectory() as tmp:
        fenrir_rc = os.path.join(tmp, "comp-rc")
        fenrir_gc = os.path.join(tmp, "comp-gc")
        fenrir_rc_prof = os.path.join(tmp, "comp-rc-prof")
        fenrir_gc_prof = os.path.join(tmp, "comp-gc-prof")
        c_malloc = os.path.join(tmp, "comp-c-malloc")
        c_arena = os.path.join(tmp, "comp-c-arena")
        rust_box = os.path.join(ROOT, "benchmarks/compiler-bench/rust-compiler/target/release/rust_box")
        rust_arena = os.path.join(ROOT, "benchmarks/compiler-bench/rust-compiler/target/release/rust_arena")

        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_rc],
            env={**env, "FENRIR_MEMORY": "rc", "FENRIR_PROFILE": "0"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_gc],
            env={**env, "FENRIR_MEMORY": "gc", "FENRIR_PROFILE": "0"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_rc_prof],
            env={**env, "FENRIR_MEMORY": "rc", "FENRIR_PROFILE": "1"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_gc_prof],
            env={**env, "FENRIR_MEMORY": "gc", "FENRIR_PROFILE": "1"},
            check=True,
        )
        subprocess.run(
            [
                "clang", "-O2", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                os.path.join(ROOT, "benchmarks/compiler-bench/c-compiler/compiler.c"),
                "-o", c_malloc,
            ],
            check=True,
        )
        subprocess.run(
            [
                "clang", "-O2", "-DUSE_ARENA", "-Wall", "-Wextra", "-Werror", "-arch", "arm64",
                os.path.join(ROOT, "benchmarks/compiler-bench/c-compiler/compiler.c"),
                "-o", c_arena,
            ],
            check=True,
        )

        # Profile allocations/GCs on Fenrir-RC and Fenrir-GC separately (so timing has 0 profiling overhead)
        rc_prof = run_once(fenrir_rc_prof, iters, depth)
        gc_prof = run_once(fenrir_gc_prof, iters, depth)

        targets = [
            ("Fenrir-RC", fenrir_rc, rc_prof["allocs"], rc_prof["gcs"]),
            ("Fenrir-GC", fenrir_gc, gc_prof["allocs"], gc_prof["gcs"]),
            ("Rust Box<Expr>", rust_box, None, 0),
            ("Rust bumpalo", rust_arena, None, 0),
            ("C malloc/free", c_malloc, None, 0),
            ("C bump-arena", c_arena, None, 0),
        ]

        results = {name: [] for name, _, _, _ in targets}
        for t in range(trials):
            order = targets if t % 2 == 0 else list(reversed(targets))
            for name, binary, _, _ in order:
                results[name].append(run_once(binary, iters, depth))

        orig_nodes = results["Fenrir-RC"][0]["orig"]
        opt_nodes = results["Fenrir-RC"][0]["opt"]
        print(f"\n=== App 3: Multi-Pass AST Compiler ({iters} depth-{depth} trees = {orig_nodes:,} -> {opt_nodes:,} nodes, {trials} paired trials) ===")
        print(f"{'Target':<16} {'Med ms':>8} {'M nodes/s':>10} {'Allocs/tree':>12} {'GCs':>5} {'RSS MB':>8} {'Bin KB':>8}")
        print("-" * 74)
        for name, binary, prof_allocs, prof_gcs in targets:
            rs = results[name]
            med_ms = statistics.median(r["ms"] for r in rs)
            m_nodes_s = (orig_nodes / (med_ms / 1000.0)) / 1e6
            allocs = prof_allocs if prof_allocs is not None else rs[0]["allocs"]
            gcs = prof_gcs if prof_allocs is not None else rs[0]["gcs"]
            rss_mb = statistics.median(r["rss_mb"] for r in rs)
            bin_kb = os.path.getsize(binary) / 1024.0
            print(
                f"{name:<16} "
                f"{med_ms:>8.2f} "
                f"{m_nodes_s:>10.2f} "
                f"{allocs / iters:>12.1f} "
                f"{gcs:>5d} "
                f"{rss_mb:>8.2f} "
                f"{bin_kb:>8.0f}"
            )


if __name__ == "__main__":
    main()
