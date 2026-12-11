#!/usr/bin/env python3
"""App 2 vs REAL Redis (redis-server, unmodified, as installed by Homebrew).

The same load generator (load.c) drives all servers; for Redis it speaks RESP (`resp` mode),
for Fenrir its line protocol. Workload = Regime A: 16 conns x 10k ops, 50/50 SET/GET on 256 keys,
one round trip per request. Redis has no O(1) in-process snapshots (BGSAVE forks the process),
so the snapshot regime has no Redis equivalent and is not run here.

Redis runs with persistence off (--save "" --appendonly no), default single I/O thread.
"""
import os
import re
import socket
import statistics
import subprocess
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
HERE = os.path.join(ROOT, "benchmarks/kv-broker")
TRIALS = int(os.environ.get("TRIALS", "5"))


def free_port():
    s = socket.socket()
    s.bind(("127.0.0.1", 0))
    p = s.getsockname()[1]
    s.close()
    return p


def wait_port(port, timeout=10):
    end = time.time() + timeout
    while time.time() < end:
        try:
            socket.create_connection(("127.0.0.1", port), timeout=0.2).close()
            return
        except OSError:
            time.sleep(0.05)
    raise RuntimeError("server did not start")


def rss_mb(pid):
    out = subprocess.check_output(["ps", "-o", "rss=", "-p", str(pid)]).decode().strip()
    return int(out) / 1024.0


def trial(name, load, start, proto):
    proc, port = start()
    try:
        out = subprocess.check_output([load, str(port), "steady", "16", "10000"] + ([proto] if proto else []),
                                      text=True).strip()
        m = re.search(r"rps=([\d.]+) p50_us=([\d.]+) p99_us=([\d.]+) p999_us=([\d.]+)", out)
        return [float(x) for x in m.groups()] + [rss_mb(proc.pid)]
    finally:
        proc.terminate()
        proc.wait(timeout=5)


def main():
    env = os.environ.copy()
    env.setdefault("FENRIR_SHEN_JIT", "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16")
    redis = subprocess.check_output(["which", "redis-server"], text=True).strip()
    redis_ver = subprocess.check_output([redis, "--version"], text=True).split()[2]
    memcached = subprocess.check_output(["which", "memcached"], text=True).strip()
    mc_ver = subprocess.check_output([memcached, "-h"], text=True).splitlines()[0].split()[1]
    with tempfile.TemporaryDirectory() as tmp:
        load = os.path.join(tmp, "load")
        subprocess.run(["clang", "-O2", "-arch", "arm64", os.path.join(HERE, "load.c"), "-lpthread", "-o", load], check=True)
        bins = {}
        for mode in ("rc", "gc"):
            bins[mode] = os.path.join(tmp, f"kv-{mode}")
            subprocess.run(["sh", os.path.join(HERE, "build-mac.sh"), bins[mode]],
                           env={**env, "FENRIR_MEMORY": mode}, check=True, capture_output=True)

        def start_fen(b):
            def go():
                p = subprocess.Popen([b, "0"], stderr=subprocess.PIPE, stdout=subprocess.DEVNULL)
                port = int(re.search(r"127\.0\.0\.1:(\d+)", p.stderr.readline().decode()).group(1))
                return p, port
            return go

        def start_redis():
            port = free_port()
            p = subprocess.Popen([redis, "--port", str(port), "--bind", "127.0.0.1", "--save", "",
                                  "--appendonly", "no"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            wait_port(port)
            return p, port

        def start_memcached():
            port = free_port()
            p = subprocess.Popen([memcached, "-t", "1", "-l", "127.0.0.1", "-p", str(port)],
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            wait_port(port)
            return p, port

        targets = [("Fenrir-RC", start_fen(bins["rc"]), None, bins["rc"]),
                   ("Fenrir-GC", start_fen(bins["gc"]), None, bins["gc"]),
                   (f"Redis {redis_ver}", start_redis, "resp", redis),
                   (f"Memcached {mc_ver}", start_memcached, "memcached", memcached)]
        res = {t[0]: [] for t in targets}
        for t in range(TRIALS):
            for name, start, proto, _ in (targets if t % 2 == 0 else targets[::-1]):
                res[name].append(trial(name, load, start, proto))
        sizes = {t[0]: os.path.getsize(t[3]) / 1024 for t in targets}

    print(f"\n=== App 2 vs real Redis & Memcached (1-core): 50/50 SET/GET, 16 conns x 10k, {TRIALS} paired trials ===")
    print(f"{'Server':<18}{'Req/s':>10}{'p50 us':>9}{'p99 us':>9}{'p999 us':>9}{'RSS MB':>9}{'Binary KB':>11}")
    for name, _, _, _ in targets:
        r = [statistics.median(x[i] for x in res[name]) for i in range(5)]
        print(f"{name:<18}{r[0]:>10,.0f}{r[1]:>9.1f}{r[2]:>9.1f}{r[3]:>9.1f}{r[4]:>9.1f}{sizes[name]:>11,.0f}")


if __name__ == "__main__":
    main()
