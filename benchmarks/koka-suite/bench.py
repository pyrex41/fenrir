#!/usr/bin/env python3
"""Perceus-paper benchmark suite (koka-lang/koka test/bench) -- Fenrir ports vs the
upstream C++ reference programs, which we did NOT write (ref/cpp/*.cpp, unmodified).

  rbtree  : upstream = libc++ std::map (a production red-black tree)
  cfold   : upstream = hand-written C++ constant folder (never frees; leaks by design)
  nqueens : upstream = hand-written C++ list-based n-queens

Outputs are compared byte-for-byte against the upstream program's output.
"""
import os
import re
import statistics
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
TRIALS = int(os.environ.get("TRIALS", "5"))

# name: (fenrir arg, upstream argv, fenrir heap slots, extra clang flags)
PROGS = {
    "rbtree":  ("4200000", ["4200000"], 6_000_000, []),
    "cfold":   ("20",      [],          12_000_000, ["-DRESULT_TUPLE2"]),
    "nqueens": ("13",      [],          9_000_000, []),
    "deriv":   ("10",      [],          24_000_000, ["-DRESULT_DERIV"]),
}


def timed(argv):
    """Run argv; return (stdout, wall_ms, peak_rss_mb). Stack raised like Koka's bench scripts."""
    # macOS caps the main-thread stack at 64 MB; raise to the cap like Koka's bench scripts do.
    p = subprocess.run(["sh", "-c", 'ulimit -s 65520; exec /usr/bin/time -l "$@"', "sh"] + argv,
                       capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError(f"{argv} failed rc={p.returncode}: {p.stderr[-300:]}")
    t = re.search(r"([\d.]+)\s+real", p.stderr)
    rss = int(re.search(r"(\d+)\s+maximum resident set size", p.stderr).group(1))
    return p.stdout.strip(), float(t.group(1)) * 1000.0, rss / 1048576.0


def main():
    env = os.environ.copy()
    env.setdefault("FENRIR_SHEN_JIT", "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16")
    koka = subprocess.run(["which", "koka"], capture_output=True, text=True).stdout.strip()
    koka_ver = ""
    if koka:
        koka_ver = subprocess.run([koka, "--version"], capture_output=True, text=True).stdout.splitlines()[0].split()[1].rstrip(",")
    only = sys.argv[1:] or list(PROGS)
    rows = []
    with tempfile.TemporaryDirectory() as tmp:
        for name in only:
            farg, uargv, slots, extra = PROGS[name]
            ref = os.path.join(tmp, f"{name}-cpp")
            fen = os.path.join(tmp, f"{name}-fen")
            subprocess.run(["c++", "-O3", "-std=c++17", os.path.join(HERE, f"ref/cpp/{name}.cpp"),
                            "-o", ref], check=True)
            subprocess.run(["sh", os.path.join(HERE, "build-mac.sh"), os.path.join(HERE, f"{name}.fen"),
                            fen, str(slots)] + extra, env=env, check=True, capture_output=True)
            targets = [("Fenrir-RC", [fen, farg]), ("upstream C++", [ref] + uargv)]
            if koka:
                kk = os.path.join(tmp, f"{name}-kk")
                subprocess.run([koka, "-O2", "-o", kk, os.path.join(HERE, f"ref/koka/{name}.kk")],
                               check=True, capture_output=True)
                os.chmod(kk, 0o755)
                targets.append(("Koka", [kk]))
            outs = {}
            ok_targets = []
            for n, a in targets:
                try:
                    outs[n] = timed(a)[0]
                    ok_targets.append((n, a))
                except RuntimeError as e:
                    if n == "Koka":
                        outs[n] = None
                    else:
                        raise
            non_null = {v for v in outs.values() if v is not None}
            assert len(non_null) == 1, f"{name}: output mismatch {outs}"
            res = {n: [] for n, _ in ok_targets}
            for t in range(TRIALS):
                for n, a in (ok_targets if t % 2 == 0 else ok_targets[::-1]):
                    _, ms, rss = timed(a)
                    res[n].append((ms, rss))
            rows.append((name, outs["Fenrir-RC"], {n: (statistics.median(x[0] for x in v),
                                                    statistics.median(x[1] for x in v)) for n, v in res.items()}))
    if koka:
        print(f"\n=== Perceus-paper suite: Fenrir-RC vs Koka {koka_ver} vs upstream C++ ({TRIALS} paired trials, outputs verified identical) ===")
        print(f"{'bench':<9}{'Fenrir ms':>10}{'Koka ms':>9}{'C++ ms':>9}{'vs Koka':>9}{'vs C++':>8}{'Fen MB':>9}{'Koka MB':>9}{'C++ MB':>9}")
        for name, out, r in rows:
            f, c = r["Fenrir-RC"], r["upstream C++"]
            if "Koka" in r:
                k = r["Koka"]
                print(f"{name:<9}{f[0]:>10.0f}{k[0]:>9.0f}{c[0]:>9.0f}{f[0]/k[0]:>8.2f}x{f[0]/c[0]:>7.2f}x{f[1]:>9.1f}{k[1]:>9.1f}{c[1]:>9.1f}")
            else:
                print(f"{name:<9}{f[0]:>10.0f}{'crash':>9}{c[0]:>9.0f}{'n/a':>9}{f[0]/c[0]:>7.2f}x{f[1]:>9.1f}{'n/a':>9}{c[1]:>9.1f}")
    else:
        print(f"\n=== Perceus-paper suite: Fenrir-RC vs upstream C++ ({TRIALS} paired trials, outputs verified identical) ===")
        print(f"{'bench':<9}{'output':<22}{'Fenrir ms':>10}{'C++ ms':>9}{'ratio':>8}{'Fenrir MB':>11}{'C++ MB':>9}")
        for name, out, r in rows:
            f, c = r["Fenrir-RC"], r["upstream C++"]
            lines = out.splitlines()
            shown = lines[-2] if len(lines) > 1 else out
            print(f"{name:<9}{shown:<22}{f[0]:>10.0f}{c[0]:>9.0f}{f[0]/c[0]:>7.2f}x{f[1]:>11.1f}{c[1]:>9.1f}")


if __name__ == "__main__":
    main()
