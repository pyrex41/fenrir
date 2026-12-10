#!/usr/bin/env python3
"""Differential conformance suite for App 3 (AST Optimizer & Bytecode Compiler).
Verifies byte-exact parity (orig_nodes, opt_nodes, bc_len, bc_hash, eval_orig == eval_opt)
across Fenrir-RC, Fenrir-GC, Rust Box<Expr>, Rust bumpalo, C malloc/free, and C bump-arena,
plus FENRIR_RC_CHECK=1 zero-leak verification."""

import os
import subprocess
import tempfile

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


def run_cmd(cmd, env=None):
    return subprocess.check_output(cmd, text=True, env=env).strip()


def main():
    env = os.environ.copy()
    env["FENRIR_SHEN_JIT"] = env.get(
        "FENRIR_SHEN_JIT",
        "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16",
    )
    with tempfile.TemporaryDirectory() as tmp:
        fenrir_rc = os.path.join(tmp, "comp-rc")
        fenrir_gc = os.path.join(tmp, "comp-gc")
        c_malloc = os.path.join(tmp, "comp-c-malloc")
        c_arena = os.path.join(tmp, "comp-c-arena")
        rust_box = os.path.join(ROOT, "benchmarks/compiler-bench/rust-compiler/target/release/rust_box")
        rust_arena = os.path.join(ROOT, "benchmarks/compiler-bench/rust-compiler/target/release/rust_arena")

        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_rc],
            env={**env, "FENRIR_MEMORY": "rc"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/compiler-bench/build-mac.sh"), fenrir_gc],
            env={**env, "FENRIR_MEMORY": "gc"},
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
        if not os.path.exists(rust_box) or not os.path.exists(rust_arena):
            subprocess.run(
                ["cargo", "build", "--release", "--manifest-path",
                 os.path.join(ROOT, "benchmarks/compiler-bench/rust-compiler/Cargo.toml")],
                check=True,
            )

        targets = [
            ("Fenrir-RC", fenrir_rc),
            ("Fenrir-GC", fenrir_gc),
            ("Rust-Box", rust_box),
            ("Rust-Arena", rust_arena),
            ("C-malloc", c_malloc),
            ("C-arena", c_arena),
        ]

        checks = 0
        # 1. Per-tree differential fuzzing across depths 0..10 (66 trees x 6 targets = 396 checks)
        for depth in range(11):
            for s_idx in range(6):
                seed = 42 + depth * 1009 + s_idx * 7919
                ref = None
                for name, binary in targets:
                    out = run_cmd([binary, "one", str(depth), str(seed)])
                    assert "ok=1" in out, f"[{name}] semantic preservation failed: {out}"
                    if ref is None:
                        ref = out
                    else:
                        assert out == ref, f"mismatch on depth={depth} seed={seed}: {name} got {out!r}, expected {ref!r}"
                    checks += 1

        # 2. Full batch parity across (200, 8) and (500, 9)
        for iters, depth in [(200, 8), (500, 9)]:
            ref = None
            for name, binary in targets:
                out = run_cmd([binary, str(iters), str(depth)])
                # Strip timing/alloc fields, compare canonical orig/opt/bc/hash/ok
                canonical = " ".join(out.split()[:5])
                assert "ok=1" in canonical, f"[{name}] batch failed: {out}"
                if ref is None:
                    ref = canonical
                else:
                    assert canonical == ref, f"batch ({iters},{depth}) mismatch: {name} got {canonical!r}, expected {ref!r}"
                checks += 1

        # 3. FENRIR_RC_CHECK=1 zero-leak check via bin/fenrir run
        rc_out = run_cmd(
            [os.path.join(ROOT, "bin/fenrir"), "run", "--target", "macos-arm64",
             os.path.join(ROOT, "benchmarks/compiler-bench/compiler.fen"), "10"],
            env={**env, "FENRIR_RC_CHECK": "1"},
        )
        assert rc_out.endswith("1)"), f"FENRIR_RC_CHECK failed: {rc_out}"
        checks += 1

        print(f"PASS App 3 differential suite: {checks} assertions passed across all 6 targets (0 RC leaks)")


if __name__ == "__main__":
    main()
