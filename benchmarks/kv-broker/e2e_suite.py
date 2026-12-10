#!/usr/bin/env python3
"""Shared E2E conformance suite for App 2 (KV & Pub-Sub Broker).
Runs identical protocol, O(1) snapshot isolation, Pub-Sub, and transport tests
against Fenrir-RC, Fenrir-GC, C manual-RC CoW, and Rust tokio+im-rc."""

import concurrent.futures
import os
import re
import socket
import subprocess
import sys
import tempfile
import time

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))


class LineClient:
    def __init__(self, port, timeout=5.0):
        self.sock = socket.create_connection(("127.0.0.1", port), timeout=timeout)
        self.sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self.sock.settimeout(timeout)
        self.buf = b""

    def send_raw(self, data: bytes):
        self.sock.sendall(data)

    def cmd(self, line: str) -> str:
        self.sock.sendall((line + "\r\n").encode())
        return self.recv_line()

    def recv_line(self) -> str:
        while b"\n" not in self.buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                raise EOFError("connection closed")
            self.buf += chunk
        idx = self.buf.index(b"\n")
        raw = self.buf[:idx]
        self.buf = self.buf[idx + 1:]
        if raw.endswith(b"\r"):
            raw = raw[:-1]
        return raw.decode()

    def close(self):
        try:
            self.sock.close()
        except OSError:
            pass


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
        raise RuntimeError("timed out waiting for listening port")
    return proc, port


def run_suite(name, binary):
    proc, port = start_server([binary, "0"])
    checks = 0
    try:
        def expect(actual, expected, label):
            nonlocal checks
            checks += 1
            if actual != expected:
                raise AssertionError(f"[{name}] {label}: expected {expected!r}, got {actual!r}")

        # 1. Core KV CRUD & edge cases
        c = LineClient(port)
        expect(c.cmd("PING"), "+PONG", "PING")
        expect(c.cmd("GET 42"), "$-1", "GET miss")
        expect(c.cmd("SET 42 100"), "+OK", "SET 42")
        expect(c.cmd("GET 42"), "$100", "GET 42")
        expect(c.cmd("SET 0 7"), "+OK", "SET boundary 0")
        expect(c.cmd("SET 255 -999999999999"), "+OK", "SET boundary 255 neg")
        expect(c.cmd("GET 0"), "$7", "GET 0")
        expect(c.cmd("GET 255"), "$-999999999999", "GET 255")
        expect(c.cmd("SET 42 200"), "+OK", "SET overwrite")
        expect(c.cmd("GET 42"), "$200", "GET overwrite")
        expect(c.cmd("SET -1 5"), "-ERR bad_cmd", "SET neg key")
        expect(c.cmd("SET 256 5"), "-ERR bad_cmd", "SET key 256")
        expect(c.cmd("GET 256"), "$-1", "GET key 256")
        expect(c.cmd("GET -5"), "$-1", "GET neg key")
        expect(c.cmd("DEL 99"), ":0", "DEL miss")
        expect(c.cmd("DEL 42"), ":1", "DEL hit")
        expect(c.cmd("GET 42"), "$-1", "GET after DEL")
        expect(c.cmd("DEL 42"), ":0", "DEL second time")
        expect(c.cmd("BOGUS"), "-ERR bad_cmd", "unknown cmd")
        expect(c.cmd("SET 10 notanumber"), "-ERR bad_cmd", "malformed SET")
        stats = c.cmd("STATS")
        parts = stats.split()
        expect(len(parts), 3, "STATS fields")
        expect(parts[0], "*2", "STATS key_count == 2")
        expect(parts[2], "0", "STATS active_snaps == 0")

        # 2. O(1) Snapshot isolation & multi-snapshot CoW
        expect(c.cmd("SET 42 100"), "+OK", "SET 42=100")
        expect(c.cmd("SNAP_GET 0 42"), "-ERR no_snapshot", "SNAP_GET before SNAPSHOT")
        expect(c.cmd("SNAPSHOT 0"), "+OK", "SNAPSHOT 0")
        expect(c.cmd("SET 42 999"), "+OK", "SET 42=999 after snap 0")
        expect(c.cmd("DEL 0"), ":1", "DEL 0 after snap 0")
        expect(c.cmd("SET 128 55"), "+OK", "SET 128=55 after snap 0")
        expect(c.cmd("SNAP_GET 0 42"), "$100", "SNAP 0 sees old 42")
        expect(c.cmd("SNAP_GET 0 0"), "$7", "SNAP 0 sees old 0")
        expect(c.cmd("SNAP_GET 0 255"), "$-999999999999", "SNAP 0 sees old 255")
        expect(c.cmd("SNAP_GET 0 128"), "$-1", "SNAP 0 does not see new 128")
        expect(c.cmd("GET 42"), "$999", "live sees new 42")
        expect(c.cmd("GET 0"), "$-1", "live sees deleted 0")
        expect(c.cmd("GET 128"), "$55", "live sees new 128")

        # Multi-snapshot slots 1, 2, 3
        expect(c.cmd("SNAPSHOT 1"), "+OK", "SNAPSHOT 1")
        expect(c.cmd("SET 42 1111"), "+OK", "SET 42=1111")
        expect(c.cmd("SNAPSHOT 2"), "+OK", "SNAPSHOT 2")
        expect(c.cmd("SET 42 2222"), "+OK", "SET 42=2222")
        expect(c.cmd("SNAPSHOT 3"), "+OK", "SNAPSHOT 3")
        expect(c.cmd("SET 42 3333"), "+OK", "SET 42=3333")
        expect(c.cmd("SNAP_GET 0 42"), "$100", "SNAP 0 still 100")
        expect(c.cmd("SNAP_GET 1 42"), "$999", "SNAP 1 is 999")
        expect(c.cmd("SNAP_GET 2 42"), "$1111", "SNAP 2 is 1111")
        expect(c.cmd("SNAP_GET 3 42"), "$2222", "SNAP 3 is 2222")
        expect(c.cmd("GET 42"), "$3333", "live is 3333")
        expect(c.cmd("STATS").split()[2], "4", "STATS active_snaps == 4")

        # Snapshot overwrite & close
        expect(c.cmd("SNAPSHOT 0"), "+OK", "SNAPSHOT 0 overwrite")
        expect(c.cmd("SNAP_GET 0 42"), "$3333", "SNAP 0 updated to 3333")
        expect(c.cmd("SNAPSHOT 4"), "-ERR bad_cmd", "SNAPSHOT invalid slot 4")
        expect(c.cmd("SNAP_CLOSE -1"), "-ERR bad_cmd", "SNAP_CLOSE invalid slot -1")
        for sid in range(4):
            expect(c.cmd(f"SNAP_CLOSE {sid}"), "+OK", f"SNAP_CLOSE {sid}")
        expect(c.cmd("SNAP_GET 0 42"), "-ERR no_snapshot", "SNAP_GET after close")
        expect(c.cmd("STATS").split()[2], "0", "STATS active_snaps == 0 after close")
        # Return to steady-state writes after all snapshots closed
        for i in range(64):
            expect(c.cmd(f"SET {i} {i * 10}"), "+OK", f"steady SET {i}")
        expect(c.cmd("GET 63"), "$630", "steady GET 63")
        expect(c.cmd("QUIT"), "+BYE", "QUIT")
        c.close()

        # 3. Pub-Sub fan-out, unsubscribe, topic isolation
        sub1 = LineClient(port)
        sub2 = LineClient(port)
        sub3 = LineClient(port)
        pub = LineClient(port)
        expect(sub1.cmd("SUBSCRIBE 3"), "+OK", "sub1 SUBSCRIBE 3")
        expect(sub2.cmd("SUBSCRIBE 3"), "+OK", "sub2 SUBSCRIBE 3")
        expect(sub3.cmd("SUBSCRIBE 5"), "+OK", "sub3 SUBSCRIBE 5")
        expect(sub1.cmd("SUBSCRIBE 16"), "-ERR bad_cmd", "SUBSCRIBE invalid 16")
        expect(pub.cmd("PUBLISH 3 555"), ":2", "PUBLISH 3 -> 2")
        expect(sub1.recv_line(), "MSG 3 555", "sub1 got MSG 3 555")
        expect(sub2.recv_line(), "MSG 3 555", "sub2 got MSG 3 555")
        expect(sub1.cmd("UNSUBSCRIBE 3"), "+OK", "sub1 UNSUBSCRIBE 3")
        expect(pub.cmd("PUBLISH 3 -77"), ":1", "PUBLISH 3 -> 1")
        expect(sub2.recv_line(), "MSG 3 -77", "sub2 got MSG 3 -77")
        expect(pub.cmd("PUBLISH 5 888"), ":1", "PUBLISH 5 -> 1")
        expect(sub3.recv_line(), "MSG 5 888", "sub3 got MSG 5 888")
        expect(pub.cmd("PUBLISH 7 1"), ":0", "PUBLISH empty topic -> 0")
        for cli in (sub1, sub2, sub3, pub):
            cli.close()

        # 4. Transport: 1-byte fragmented write
        frag = LineClient(port)
        for ch in b"SET 77 12345\r\n":
            frag.send_raw(bytes([ch]))
            time.sleep(0.001)
        expect(frag.recv_line(), "+OK", "fragmented SET")
        expect(frag.cmd("GET 77"), "$12345", "GET after fragmented SET")
        frag.close()

        # 5. Transport: 64-deep pipelining
        pipe = LineClient(port)
        batch = "".join(f"SET {i} {i + 1000}\r\n" for i in range(64)).encode()
        pipe.send_raw(batch)
        for i in range(64):
            expect(pipe.recv_line(), "+OK", f"pipeline SET {i}")
        batch_get = "".join(f"GET {i}\r\n" for i in range(64)).encode()
        pipe.send_raw(batch_get)
        for i in range(64):
            expect(pipe.recv_line(), f"${i + 1000}", f"pipeline GET {i}")
        pipe.close()

        # 6. Transport: half-close SHUT_WR
        hc = LineClient(port)
        hc.send_raw(b"PING\r\n")
        hc.sock.shutdown(socket.SHUT_WR)
        expect(hc.recv_line(), "+PONG", "half-close PING")
        hc.close()

        # 7. Transport: abrupt disconnect recovery
        drop = LineClient(port)
        drop.send_raw(b"SET 1 ")
        drop.close()
        ok = LineClient(port)
        expect(ok.cmd("PING"), "+PONG", "post-drop PING")
        ok.close()

        # 8. Concurrency: 32 parallel clients doing KV + Snapshot cycles
        def worker(wid):
            cli = LineClient(port)
            k = wid % 256
            for r in range(25):
                assert cli.cmd(f"SET {k} {wid * 100 + r}") == "+OK"
                assert cli.cmd(f"GET {k}") == f"${wid * 100 + r}"
                if r == 10:
                    assert cli.cmd(f"SNAPSHOT {wid % 4}") == "+OK"
                if r == 20:
                    assert cli.cmd(f"SNAP_CLOSE {wid % 4}") == "+OK"
            cli.close()
            return True

        with concurrent.futures.ThreadPoolExecutor(max_workers=32) as ex:
            results = list(ex.map(worker, range(32)))
        expect(all(results), True, "32 concurrent clients")

        print(f"PASS {name}: {checks} assertions passed")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


def main():
    env_rc = os.environ.copy()
    env_rc["FENRIR_SHEN_JIT"] = env_rc.get(
        "FENRIR_SHEN_JIT",
        "/nix/store/aadrw7ifpaqxlqz66ibk3j99nl88p1pj-shen-jit-0.16",
    )
    with tempfile.TemporaryDirectory() as tmp:
        fenrir_rc = os.path.join(tmp, "kv-fenrir-rc")
        fenrir_gc = os.path.join(tmp, "kv-fenrir-gc")
        c_bin = os.path.join(tmp, "kv-c")
        rust_bin = os.path.join(ROOT, "benchmarks/kv-broker/rust-kv/target/release/rust-kv")

        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/kv-broker/build-mac.sh"), fenrir_rc],
            env={**env_rc, "FENRIR_MEMORY": "rc"},
            check=True,
        )
        subprocess.run(
            ["sh", os.path.join(ROOT, "benchmarks/kv-broker/build-mac.sh"), fenrir_gc],
            env={**env_rc, "FENRIR_MEMORY": "gc"},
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
        if not os.path.exists(rust_bin):
            subprocess.run(
                ["cargo", "build", "--release", "--manifest-path",
                 os.path.join(ROOT, "benchmarks/kv-broker/rust-kv/Cargo.toml")],
                check=True,
            )

        for name, binary in [
            ("Fenrir-RC", fenrir_rc),
            ("Fenrir-GC", fenrir_gc),
            ("C-manual-RC", c_bin),
            ("Rust-im-rc", rust_bin),
        ]:
            run_suite(name, binary)


if __name__ == "__main__":
    main()
