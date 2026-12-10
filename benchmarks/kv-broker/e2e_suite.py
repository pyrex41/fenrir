#!/usr/bin/env python3
"""Shared E2E conformance suite for App 2 (KV & Pub-Sub Broker).
Ports applicable upstream tests from:
  - im-rc (im-rc-15.1.0/src/ord/map.rs): persistent CoW snapshot isolation,
    overwrite/delete/reinsert properties, full-drain, and randomized oracle diff
  - Redis (tests/unit/pubsub.tcl, tests/unit/protocol.tcl, tests/unit/keyspace.tcl):
    Pub-Sub semantics, protocol framing, empty lines, split errors, arg validation,
    int64 bounds, pipelining, and abrupt disconnect cleanup
Runs identically against Fenrir-RC, Fenrir-GC, C manual-RC CoW, and Rust tokio+im-rc."""

import concurrent.futures
import os
import random
import re
import socket
import subprocess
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

        def clear_all(cli):
            for sid in range(4):
                expect(cli.cmd(f"SNAP_CLOSE {sid}"), "+OK", f"clear snap {sid}")
            batch = "".join(f"DEL {k}\r\n" for k in range(256)).encode()
            cli.send_raw(batch)
            for _ in range(256):
                cli.recv_line()
            expect(cli.cmd("STATS").split()[0], "*0", "clear_all key_count == 0")

        # =====================================================================
        # SECTION 1: Redis keyspace.tcl & type/string.tcl
        # =====================================================================
        c = LineClient(port)
        # Redis: SET and GET an item, DEL against a single item, DBSIZE
        expect(c.cmd("PING"), "+PONG", "redis: PING")
        expect(c.cmd("GET 42"), "$-1", "redis: GET miss")
        expect(c.cmd("SET 42 100"), "+OK", "redis: SET 42")
        expect(c.cmd("GET 42"), "$100", "redis: GET 42")
        expect(c.cmd("SET 0 7"), "+OK", "redis: SET boundary 0")
        expect(c.cmd("SET 255 -999999999999"), "+OK", "redis: SET boundary 255 neg")
        expect(c.cmd("GET 0"), "$7", "redis: GET 0")
        expect(c.cmd("GET 255"), "$-999999999999", "redis: GET 255")
        expect(c.cmd("SET 42 200"), "+OK", "redis: SET overwrite")
        expect(c.cmd("GET 42"), "$200", "redis: GET overwrite")
        expect(c.cmd("DEL 99"), ":0", "redis: DEL miss")
        expect(c.cmd("DEL 42"), ":1", "redis: DEL single hit")
        expect(c.cmd("GET 42"), "$-1", "redis: GET after DEL")
        expect(c.cmd("DEL 42"), ":0", "redis: DEL second time")
        expect(c.cmd("STATS").split()[0], "*2", "redis: DBSIZE == 2")

        # =====================================================================
        # SECTION 2: Redis protocol.tcl (empty queries, split errors, args,
        #            int64 bounds, LF-only, extra spaces, oversized line)
        # =====================================================================
        # Redis: "Handle an empty query"
        c.send_raw(b"\r\n\n\r\n")
        expect(c.cmd("PING"), "+PONG", "redis/protocol: empty queries ignored")

        # Redis: "Non existing command" & "Generic wrong number of args"
        for bad in [
            "BOGUS",
            "GET",
            "GET ",
            "GET abc",
            "SET",
            "SET 1",
            "SET 1 abc",
            "SET -1 5",
            "SET 256 5",
            "SNAPSHOT",
            "SNAPSHOT -1",
            "SNAPSHOT 4",
            "SNAP_GET",
            "SNAP_GET 0",
            "SNAP_GET 4 1",
            "SNAP_CLOSE",
            "SNAP_CLOSE -1",
            "SNAP_CLOSE 4",
            "SUBSCRIBE",
            "SUBSCRIBE -1",
            "SUBSCRIBE 16",
            "UNSUBSCRIBE",
            "UNSUBSCRIBE 16",
            "PUBLISH",
            "PUBLISH 1",
            "PUBLISH 16 5",
            "PUBLISH 1 notnum",
        ]:
            expect(c.cmd(bad), "-ERR bad_cmd", f"redis/protocol: bad cmd {bad!r}")
        expect(c.cmd("GET -5"), "$-1", "redis/protocol: GET out-of-range neg")
        expect(c.cmd("GET 256"), "$-1", "redis/protocol: GET out-of-range 256")
        expect(c.cmd("PING"), "+PONG", "redis/protocol: alive after bad cmds")

        # Redis: "Protocol error is reported when the command is split across reads"
        c.send_raw(b"SET 10 ")
        time.sleep(0.005)
        c.send_raw(b"notanumber\r\n")
        expect(c.recv_line(), "-ERR bad_cmd", "redis/protocol: split error")
        expect(c.cmd("PING"), "+PONG", "redis/protocol: alive after split error")

        # Redis: int64 boundary & overflow values
        expect(c.cmd("SET 1 9223372036854775807"), "+OK", "redis/protocol: INT64_MAX")
        expect(c.cmd("GET 1"), "$9223372036854775807", "redis/protocol: GET INT64_MAX")
        expect(c.cmd("SET 2 -9223372036854775808"), "+OK", "redis/protocol: INT64_MIN")
        expect(c.cmd("GET 2"), "$-9223372036854775808", "redis/protocol: GET INT64_MIN")
        expect(c.cmd("SET 3 0"), "+OK", "redis/protocol: zero")
        expect(c.cmd("GET 3"), "$0", "redis/protocol: GET zero")
        expect(c.cmd("SET 4 -0"), "+OK", "redis/protocol: neg zero")
        expect(c.cmd("GET 4"), "$0", "redis/protocol: GET neg zero")
        expect(c.cmd("SET 5 9223372036854775808"), "-ERR bad_cmd", "redis/protocol: INT64_MAX+1 overflow")
        expect(c.cmd("SET 6 -9223372036854775809"), "-ERR bad_cmd", "redis/protocol: INT64_MIN-1 underflow")

        # LF-only line endings & extra spaces between tokens
        c.send_raw(b"PING\nSET   5    777\nGET   5\n")
        expect(c.recv_line(), "+PONG", "redis/protocol: LF-only PING")
        expect(c.recv_line(), "+OK", "redis/protocol: LF-only multi-space SET")
        expect(c.recv_line(), "$777", "redis/protocol: LF-only multi-space GET")

        # Redis: "Too big inline request" (>8192 bytes)
        big = LineClient(port)
        big.send_raw(b"A" * 9000 + b"\r\n")
        resp = big.recv_line()
        expect(resp.startswith("-ERR "), True, f"redis/protocol: oversized line ({resp})")
        big.close()
        expect(c.cmd("PING"), "+PONG", "redis/protocol: healthy after oversized line")

        # =====================================================================
        # SECTION 3: im-rc (src/ord/map.rs) persistent CoW & property tests
        # =====================================================================
        clear_all(c)

        # im-rc: insert_remove_single_mut
        expect(c.cmd("SET 0 0"), "+OK", "im-rc: insert_remove_single SET")
        expect(c.cmd("GET 0"), "$0", "im-rc: insert_remove_single GET")
        expect(c.cmd("STATS").split()[0], "*1", "im-rc: insert_remove_single len==1")
        expect(c.cmd("DEL 0"), ":1", "im-rc: insert_remove_single DEL")
        expect(c.cmd("GET 0"), "$-1", "im-rc: insert_remove_single GET empty")
        expect(c.cmd("STATS").split()[0], "*0", "im-rc: insert_remove_single len==0")

        # im-rc: safe_mutation (populate all 256 keys, clone/snapshot, mutate, verify both)
        batch = "".join(f"SET {i} {i}\r\n" for i in range(256)).encode()
        c.send_raw(batch)
        for i in range(256):
            expect(c.recv_line(), "+OK", f"im-rc safe_mutation SET {i}")
        expect(c.cmd("STATS").split()[0], "*256", "im-rc safe_mutation len==256")
        expect(c.cmd("SNAPSHOT 0"), "+OK", "im-rc safe_mutation SNAPSHOT 0")
        expect(c.cmd("SET 250 23"), "+OK", "im-rc safe_mutation SET 250=23")
        expect(c.cmd("GET 250"), "$23", "im-rc safe_mutation live[250]==23")
        expect(c.cmd("SNAP_GET 0 250"), "$250", "im-rc safe_mutation snap[250]==250")
        # Verify all 256 keys in both live and snapshot
        batch_check = "".join(f"GET {i}\r\nSNAP_GET 0 {i}\r\n" for i in range(256)).encode()
        c.send_raw(batch_check)
        for i in range(256):
            live_v = c.recv_line()
            snap_v = c.recv_line()
            expect(live_v, "$23" if i == 250 else f"${i}", f"im-rc safe_mutation live[{i}]")
            expect(snap_v, f"${i}", f"im-rc safe_mutation snap[{i}]")

        # im-rc: delete_and_reinsert (delete key, verify absent & count-1, reinsert, verify equal to snap)
        expect(c.cmd("SET 250 250"), "+OK", "im-rc delete_and_reinsert restore 250")
        expect(c.cmd("DEL 137"), ":1", "im-rc delete_and_reinsert DEL 137")
        expect(c.cmd("GET 137"), "$-1", "im-rc delete_and_reinsert GET 137 miss")
        expect(c.cmd("SNAP_GET 0 137"), "$137", "im-rc delete_and_reinsert snap 137 intact")
        expect(c.cmd("STATS").split()[0], "*255", "im-rc delete_and_reinsert len==255")
        expect(c.cmd("SET 137 137"), "+OK", "im-rc delete_and_reinsert reinsert 137")
        expect(c.cmd("GET 137"), "$137", "im-rc delete_and_reinsert GET 137 restored")
        expect(c.cmd("STATS").split()[0], "*256", "im-rc delete_and_reinsert len==256")

        # im-rc: remove / remove_mut (drain all 256 keys while SNAPSHOT 0 stays 100% intact)
        for i in range(256):
            expect(c.cmd(f"DEL {i}"), ":1", f"im-rc remove_mut DEL {i}")
            expect(c.cmd(f"GET {i}"), "$-1", f"im-rc remove_mut GET {i} miss")
        expect(c.cmd("STATS").split()[0], "*0", "im-rc remove_mut live len==0")
        batch_snap = "".join(f"SNAP_GET 0 {i}\r\n" for i in range(256)).encode()
        c.send_raw(batch_snap)
        for i in range(256):
            expect(c.recv_line(), f"${i}", f"im-rc remove_mut snap[{i}] still intact")
        expect(c.cmd("SNAP_CLOSE 0"), "+OK", "im-rc remove_mut SNAP_CLOSE 0")
        expect(c.cmd("SNAP_GET 0 0"), "-ERR no_snapshot", "im-rc remove_mut SNAP_GET after close")

        # im-rc: insert_and_delete_values + overwrite_values + delete_values + issue_124
        # Randomized differential oracle test: 500 ops with 4 concurrent snapshot slots
        rng = random.Random(20261210)
        oracle_live = {}
        oracle_snaps = [None, None, None, None]
        for step in range(500):
            op = rng.random()
            if op < 0.45:
                k = rng.randrange(256)
                v = rng.randint(-10**12, 10**12)
                expect(c.cmd(f"SET {k} {v}"), "+OK", f"im-rc oracle[{step}] SET {k}")
                oracle_live[k] = v
            elif op < 0.70:
                k = rng.randrange(256)
                expected_del = ":1" if k in oracle_live else ":0"
                expect(c.cmd(f"DEL {k}"), expected_del, f"im-rc oracle[{step}] DEL {k}")
                oracle_live.pop(k, None)
            elif op < 0.80:
                k = rng.randrange(256)
                expected_get = f"${oracle_live[k]}" if k in oracle_live else "$-1"
                expect(c.cmd(f"GET {k}"), expected_get, f"im-rc oracle[{step}] GET {k}")
            elif op < 0.88:
                sid = rng.randrange(4)
                expect(c.cmd(f"SNAPSHOT {sid}"), "+OK", f"im-rc oracle[{step}] SNAPSHOT {sid}")
                oracle_snaps[sid] = dict(oracle_live)
            elif op < 0.95:
                sid = rng.randrange(4)
                k = rng.randrange(256)
                if oracle_snaps[sid] is None:
                    exp = "-ERR no_snapshot"
                elif k in oracle_snaps[sid]:
                    exp = f"${oracle_snaps[sid][k]}"
                else:
                    exp = "$-1"
                expect(c.cmd(f"SNAP_GET {sid} {k}"), exp, f"im-rc oracle[{step}] SNAP_GET {sid} {k}")
            else:
                sid = rng.randrange(4)
                expect(c.cmd(f"SNAP_CLOSE {sid}"), "+OK", f"im-rc oracle[{step}] SNAP_CLOSE {sid}")
                oracle_snaps[sid] = None

        # Full state verification against oracle across all 256 keys and all 4 snapshots
        st_parts = c.cmd("STATS").split()
        expect(st_parts[0], f"*{len(oracle_live)}", "im-rc oracle final key_count")
        expect(st_parts[2], str(sum(1 for s in oracle_snaps if s is not None)), "im-rc oracle final active_snaps")
        for k in range(256):
            exp = f"${oracle_live[k]}" if k in oracle_live else "$-1"
            expect(c.cmd(f"GET {k}"), exp, f"im-rc oracle final live[{k}]")
        for sid in range(4):
            if oracle_snaps[sid] is not None:
                for k in range(0, 256, 7):
                    exp = f"${oracle_snaps[sid][k]}" if k in oracle_snaps[sid] else "$-1"
                    expect(c.cmd(f"SNAP_GET {sid} {k}"), exp, f"im-rc oracle final snap{sid}[{k}]")
        clear_all(c)
        expect(c.cmd("QUIT"), "+BYE", "redis: QUIT")
        c.close()

        # =====================================================================
        # SECTION 4: Redis pubsub.tcl (basics, 2 clients, duplicate subscribe,
        #            unsubscribe non-subscribed, pubsub PING, self-publish,
        #            abrupt subscriber disconnect cleanup)
        # =====================================================================
        sub1 = LineClient(port)
        sub2 = LineClient(port)
        sub3 = LineClient(port)
        pub = LineClient(port)

        # Redis: "SUBSCRIBE to one channel more than once" -> no duplicate delivery
        expect(sub1.cmd("SUBSCRIBE 3"), "+OK", "redis/pubsub: sub1 SUBSCRIBE 3")
        expect(sub1.cmd("SUBSCRIBE 3"), "+OK", "redis/pubsub: sub1 duplicate SUBSCRIBE 3")
        # Redis: "Pub/Sub PING"
        expect(sub1.cmd("PING"), "+PONG", "redis/pubsub: PING while subscribed")
        # Redis: "PUBLISH/SUBSCRIBE with two clients"
        expect(sub2.cmd("SUBSCRIBE 3"), "+OK", "redis/pubsub: sub2 SUBSCRIBE 3")
        expect(sub3.cmd("SUBSCRIBE 5"), "+OK", "redis/pubsub: sub3 SUBSCRIBE 5")
        expect(pub.cmd("PUBLISH 3 555"), ":2", "redis/pubsub: PUBLISH 3 -> 2 (no dup)")
        expect(sub1.recv_line(), "MSG 3 555", "redis/pubsub: sub1 got MSG 3 555")
        expect(sub2.recv_line(), "MSG 3 555", "redis/pubsub: sub2 got MSG 3 555")

        # Redis: "UNSUBSCRIBE from non-subscribed channels" & "always reply"
        expect(sub1.cmd("UNSUBSCRIBE 12"), "+OK", "redis/pubsub: UNSUBSCRIBE non-sub 12")
        expect(sub1.cmd("UNSUBSCRIBE 3"), "+OK", "redis/pubsub: sub1 UNSUBSCRIBE 3")
        expect(sub1.cmd("UNSUBSCRIBE 3"), "+OK", "redis/pubsub: sub1 repeat UNSUBSCRIBE 3")
        expect(pub.cmd("PUBLISH 3 -77"), ":1", "redis/pubsub: PUBLISH 3 -> 1")
        expect(sub2.recv_line(), "MSG 3 -77", "redis/pubsub: sub2 got MSG 3 -77")
        expect(pub.cmd("PUBLISH 5 888"), ":1", "redis/pubsub: PUBLISH 5 -> 1")
        expect(sub3.recv_line(), "MSG 5 888", "redis/pubsub: sub3 got MSG 5 888")
        expect(pub.cmd("PUBLISH 7 1"), ":0", "redis/pubsub: PUBLISH empty topic -> 0")

        # Self-publish: subscriber publishes to its own topic
        expect(pub.cmd("SUBSCRIBE 6"), "+OK", "redis/pubsub: pub SUBSCRIBE 6")
        pub.send_raw(b"PUBLISH 6 42\r\n")
        l1 = pub.recv_line()
        l2 = pub.recv_line()
        expect({l1, l2}, {"MSG 6 42", ":1"}, "redis/pubsub: self-publish receives MSG and :1")
        expect(pub.cmd("UNSUBSCRIBE 6"), "+OK", "redis/pubsub: pub UNSUBSCRIBE 6")

        # Subscriber disconnect cleanup
        ghost = LineClient(port)
        expect(ghost.cmd("SUBSCRIBE 9"), "+OK", "redis/pubsub: ghost SUBSCRIBE 9")
        ghost.close()
        time.sleep(0.02)
        expect(pub.cmd("PUBLISH 9 123"), ":0", "redis/pubsub: disconnected sub cleaned up")

        for cli in (sub1, sub2, sub3, pub):
            cli.close()

        # =====================================================================
        # SECTION 5: Transport & Concurrency (Woo / kqueue / Redis pipelining)
        # =====================================================================
        # 1-byte fragmented write
        frag = LineClient(port)
        for ch in b"SET 77 12345\r\n":
            frag.send_raw(bytes([ch]))
            time.sleep(0.001)
        expect(frag.recv_line(), "+OK", "transport: 1-byte fragmented SET")
        expect(frag.cmd("GET 77"), "$12345", "transport: GET after fragmented SET")
        frag.close()

        # Redis: "Commands pipelining" (128-deep mixed pipeline)
        pipe = LineClient(port)
        batch = "".join(f"SET {i} {i + 1000}\r\n" for i in range(128)).encode()
        pipe.send_raw(batch)
        for i in range(128):
            expect(pipe.recv_line(), "+OK", f"transport: pipeline SET {i}")
        batch_get = "".join(f"GET {i}\r\n" for i in range(128)).encode()
        pipe.send_raw(batch_get)
        for i in range(128):
            expect(pipe.recv_line(), f"${i + 1000}", f"transport: pipeline GET {i}")
        pipe.close()

        # Half-close SHUT_WR
        hc = LineClient(port)
        hc.send_raw(b"PING\r\n")
        hc.sock.shutdown(socket.SHUT_WR)
        expect(hc.recv_line(), "+PONG", "transport: half-close SHUT_WR PING")
        hc.close()

        # Abrupt disconnect mid-command recovery
        drop = LineClient(port)
        drop.send_raw(b"SET 1 ")
        drop.close()
        ok = LineClient(port)
        expect(ok.cmd("PING"), "+PONG", "transport: post-drop PING")
        ok.close()

        # 32 concurrent clients hammering KV + Snapshots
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
        expect(all(results), True, "concurrency: 32 parallel clients")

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
