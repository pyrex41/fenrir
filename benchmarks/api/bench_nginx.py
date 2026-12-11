#!/usr/bin/env python3
"""App 1 vs REAL Nginx (unmodified Homebrew binary, 1 worker, access_log off).

Same HTTP/1.1 keep-alive load generator (load.c) drives Fenrir-RC, Fenrir-GC,
and unmodified nginx. Nginx returns a static 200 JSON body without auth/JSON/state
mutation, making it a pure raw-HTTP/1.1 upper-bound baseline.
"""
import json
import os
import re
import socket
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path

HERE = Path(__file__).resolve().parent


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def wait_port(port):
    for _ in range(100):
        try:
            with socket.create_connection(("127.0.0.1", port), timeout=0.05):
                return
        except OSError:
            time.sleep(0.02)
    raise RuntimeError(f"port {port} never opened")


def rss_mb(pid):
    try:
        # Include worker child for nginx (master + 1 worker)
        out = subprocess.check_output(["ps", "-o", "pid=,ppid=,rss=", "-ax"], text=True)
        total_kb = 0
        for line in out.splitlines():
            parts = line.split()
            if len(parts) == 3 and (int(parts[0]) == pid or int(parts[1]) == pid):
                total_kb += int(parts[2])
        return total_kb / 1024.0
    except Exception:
        return 0.0


def main():
    conns = int(sys.argv[1]) if len(sys.argv) > 1 else 16
    reqs_per_conn = int(sys.argv[2]) if len(sys.argv) > 2 else 10000
    trials = int(sys.argv[3]) if len(sys.argv) > 3 else 5

    env = os.environ.copy()
    env.setdefault("FENRIR_SHEN_JIT", "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16")
    nginx = subprocess.check_output(["which", "nginx"], text=True).strip()
    ng_ver = subprocess.check_output([nginx, "-v"], stderr=subprocess.STDOUT, text=True).strip().split("/")[-1]

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        load = tmp / "load"
        subprocess.check_call(["clang", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread", "-arch", "arm64",
                               str(HERE / "load.c"), "-o", str(load)])
        bins = {}
        for mode in ("rc", "gc"):
            bins[mode] = tmp / f"api-{mode}"
            subprocess.check_call(["sh", str(HERE / "build-mac.sh"), str(bins[mode])],
                                  env={**env, "FENRIR_MEMORY": mode}, stdout=subprocess.DEVNULL)

        def start_fen(b):
            def go():
                p = subprocess.Popen([str(b), "0"], stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
                port = int(re.search(r"listening 127\.0\.0\.1:(\d+)", p.stderr.readline()).group(1))
                return p, port
            return go

        def start_nginx():
            port = free_port()
            conf = tmp / f"nginx-{port}.conf"
            conf.write_text(
                f"worker_processes 1;\n"
                f"pid {tmp}/nginx-{port}.pid;\n"
                f"error_log /dev/null crit;\n"
                f"events {{ worker_connections 1024; }}\n"
                f"http {{\n"
                f"  access_log off;\n"
                f"  tcp_nodelay on;\n"
                f"  keepalive_requests 100000;\n"
                f"  client_body_temp_path {tmp}/body;\n"
                f"  proxy_temp_path {tmp}/proxy;\n"
                f"  fastcgi_temp_path {tmp}/fastcgi;\n"
                f"  uwsgi_temp_path {tmp}/uwsgi;\n"
                f"  scgi_temp_path {tmp}/scgi;\n"
                f"  server {{\n"
                f"    listen 127.0.0.1:{port};\n"
                f"    location / {{\n"
                f"      default_type application/json;\n"
                f"      return 200 '{{\"id\":1,\"amount\":123}}';\n"
                f"    }}\n"
                f"  }}\n"
                f"}}\n"
            )
            p = subprocess.Popen([nginx, "-c", str(conf), "-g", "daemon off;"],
                                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            wait_port(port)
            return p, port

        targets = [
            ("Fenrir-RC", start_fen(bins["rc"]), bins["rc"]),
            ("Fenrir-GC", start_fen(bins["gc"]), bins["gc"]),
            (f"Nginx {ng_ver}", start_nginx, Path(nginx)),
        ]
        res = {t[0]: [] for t in targets}
        for t in range(trials):
            for name, start, _ in (targets if t % 2 == 0 else targets[::-1]):
                proc, port = start()
                try:
                    subprocess.check_call([str(load), str(port), "4", "1000"], stdout=subprocess.DEVNULL)
                    out = subprocess.check_output([str(load), str(port), str(conns), str(reqs_per_conn)], text=True)
                    data = json.loads(out)
                    assert data["errors"] == 0, f"{name} had errors: {data}"
                    res[name].append((data["rps"], data["p50_us"], data["p99_us"], data["p999_us"], rss_mb(proc.pid)))
                finally:
                    proc.terminate()
                    proc.wait(timeout=5)
        sizes = {t[0]: t[2].stat().st_size / 1024 for t in targets}

    print(f"\n=== App 1 vs real Nginx (1-worker, static 200): {conns} conns x {reqs_per_conn}, {trials} paired trials ===")
    print(f"{'Server':<18}{'Req/s':>10}{'p50 us':>9}{'p99 us':>9}{'p999 us':>9}{'RSS MB':>9}{'Binary KB':>11}")
    for name, _, _ in targets:
        r = [statistics.median(x[i] for x in res[name]) for i in range(5)]
        print(f"{name:<18}{r[0]:>10,.0f}{r[1]:>9.1f}{r[2]:>9.1f}{r[3]:>9.1f}{r[4]:>9.1f}{sizes[name]:>11,.0f}")


if __name__ == "__main__":
    main()
