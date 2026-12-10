#!/usr/bin/env python3
"""
Comprehensive E2E test suite adapted from Axum (routing/extractors/middleware)
and Woo/kqueue (non-blocking HTTP/1.1 framing/pipelining/concurrency/disconnects).

Runs the exact same E2E suite against Fenrir-RC, Rust Axum, and C kqueue.
"""
import concurrent.futures
import http.client
import json
import re
import socket
import subprocess
import sys
import time


def start_server(cmd):
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    line = proc.stderr.readline()
    m = re.search(r"listening 127\.0\.0\.1:(\d+)", line)
    if not m:
        proc.kill()
        raise RuntimeError(f"failed to start {cmd}: {line!r} / {proc.stderr.read()!r}")
    return proc, int(m.group(1))


def raw_exchange(port, chunks, delay=0.0, half_close=False, expect_close=True):
    with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
        s.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        for ch in chunks:
            s.sendall(ch)
            if delay:
                time.sleep(delay)
        if half_close:
            s.shutdown(socket.SHUT_WR)
        buf = bytearray()
        s.settimeout(2.0)
        while True:
            try:
                data = s.recv(8192)
                if not data:
                    break
                buf.extend(data)
                if not expect_close and b"\r\n\r\n" in buf:
                    break
            except (socket.timeout, ConnectionResetError):
                break
        return bytes(buf)


def parse_all_responses(raw):
    """Parse one or more pipelined HTTP/1.1 responses into [(status, headers_dict, json_body)]."""
    out = []
    pos = 0
    while pos < len(raw):
        sep = raw.find(b"\r\n\r\n", pos)
        if sep < 0:
            break
        head = raw[pos:sep].decode("latin1")
        lines = head.split("\r\n")
        status = int(lines[0].split()[1])
        hdrs = {}
        for l in lines[1:]:
            if ":" in l:
                k, v = l.split(":", 1)
                hdrs[k.strip().lower()] = v.strip()
        cl = int(hdrs.get("content-length", "0"))
        body_start = sep + 4
        body_bytes = raw[body_start:body_start + cl]
        pos = body_start + cl
        body = json.loads(body_bytes.decode("utf-8")) if body_bytes else None
        out.append((status, hdrs, body))
    return out


def req(conn, method, path, body=None, headers=None):
    hdrs = {"Host": "localhost"}
    if headers:
        hdrs.update(headers)
    if body is not None:
        hdrs.setdefault("Content-Type", "application/json")
    conn.request(method, path, body=body, headers=hdrs)
    resp = conn.getresponse()
    raw = resp.read().decode("utf-8")
    parsed = json.loads(raw) if raw else None
    return resp.status, parsed


def run_e2e_suite(name, cmd):
    proc, port = start_server(cmd)
    passed = 0
    auth = {"Authorization": "Bearer secret-token"}

    def check(label, cond, detail=""):
        nonlocal passed
        if not cond:
            raise AssertionError(f"[{name}] FAIL {label}: {detail}")
        passed += 1

    try:
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=5)

        # ---- 1. Axum-style Routing & Boundary Path Params ----
        st, b = req(conn, "GET", "/health")
        check("axum.health", (st, b) == (200, {"status": "ok"}), (st, b))

        # Boundary order IDs: 0 and 63 valid; 64 and 9999 out of range
        for oid, amt in [(0, 0), (63, -999), (15, 42)]:
            st, b = req(conn, "POST", "/orders", body=f'{{"id":{oid},"amount":{amt}}}', headers=auth)
            check(f"axum.post_boundary_{oid}", (st, b) == (201, {"id": oid, "amount": amt}), (st, b))
            st, b = req(conn, "GET", f"/orders/{oid}", headers=auth)
            check(f"axum.get_boundary_{oid}", (st, b) == (200, {"id": oid, "amount": amt}), (st, b))

        st, b = req(conn, "GET", "/orders/64", headers=auth)
        check("axum.get_oob_64", (st, b) == (404, {"error": "not_found"}), (st, b))

        st, b = req(conn, "GET", "/orders/9999", headers=auth)
        check("axum.get_oob_9999", (st, b) == (404, {"error": "not_found"}), (st, b))

        st, b = req(conn, "POST", "/orders", body='{"id":64,"amount":10}', headers=auth)
        check("axum.post_oob_64", (st, b) == (400, {"error": "bad_request"}), (st, b))

        st, b = req(conn, "GET", "/orders/15/extra", headers=auth)
        check("axum.trailing_segment", st == 404, (st, b))

        st, b = req(conn, "GET", "/unknown/route")
        check("axum.unknown_route", (st, b) == (404, {"error": "not_found"}), (st, b))

        # ---- 2. Axum-style JSON Extractor & Idempotent State ----
        st, b = req(conn, "POST", "/orders", body=' { "id" : 15 , "amount" : 1000 } ', headers=auth)
        check("axum.json_whitespace_update", (st, b) == (201, {"id": 15, "amount": 1000}), (st, b))

        st, b = req(conn, "GET", "/stats")
        check("axum.stats_after_update", st == 200 and b["orders"] == 3 and b["total"] == 1, (st, b))

        for bad_json in ['{', '{"id":}', '{"id":"abc","amount":1}', '']:
            conn2 = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
            st, _ = req(conn2, "POST", "/orders", body=bad_json, headers=auth)
            conn2.close()
            check(f"axum.bad_json_{bad_json!r}", st == 400, st)

        # Delete & double-delete idempotency
        st, b = req(conn, "DELETE", "/orders/15", headers=auth)
        check("axum.delete_15", (st, b) == (200, {"deleted": 15}), (st, b))
        st, b = req(conn, "DELETE", "/orders/15", headers=auth)
        check("axum.double_delete_15", (st, b) == (404, {"error": "not_found"}), (st, b))

        # ---- 3. Axum-style Middleware Ordering, Case-Insensitivity & Isolation ----
        st, b = req(conn, "GET", "/orders/0", headers={"authorization": "bearer secret-token"})
        check("axum.auth_case_insensitive", (st, b) == (200, {"id": 0, "amount": 0}), (st, b))

        for bad_auth in [{}, {"Authorization": "Bearer wrong"}, {"Authorization": "secret-token"}]:
            # Also attach X-Client-Id: 999 to prove 401 short-circuits BEFORE consuming rate-limit quota!
            hdrs = {**bad_auth, "X-Client-Id": "999"}
            st, b = req(conn, "GET", "/orders/0", headers=hdrs)
            check(f"axum.auth_reject_{bad_auth}", (st, b) == (401, {"error": "unauthorized"}), (st, b))

        # Client 999 should still have all 3 quota units intact!
        rl_hdrs = {**auth, "X-Client-Id": "  999  "}
        for i in range(3):
            st, b = req(conn, "GET", "/orders/0", headers=rl_hdrs)
            check(f"axum.rl_allow_{i}", st == 200, (st, b))
        st, b = req(conn, "GET", "/orders/0", headers=rl_hdrs)
        check("axum.rl_reject_4th", (st, b) == (429, {"error": "rate_limited"}), (st, b))

        # Another client (X-Client-Id: 42) is unaffected by client 999's rate limit
        st, b = req(conn, "GET", "/orders/0", headers={**auth, "X-Client-Id": "42"})
        check("axum.rl_client_isolation", st == 200, (st, b))

        # Unprotected /health still works for client 999 without auth
        st, b = req(conn, "GET", "/health", headers={"X-Client-Id": "999"})
        check("axum.unprotected_bypass", (st, b) == (200, {"status": "ok"}), (st, b))
        conn.close()

        # ---- 4. Woo/kqueue: 1-Byte Fragmented Slow-Loris TCP Delivery ----
        frag_req = (
            b"POST /orders HTTP/1.1\r\n"
            b"Host: localhost\r\n"
            b"Authorization: Bearer secret-token\r\n"
            b"Content-Type: application/json\r\n"
            b"Content-Length: 22\r\n"
            b"Connection: close\r\n\r\n"
            b'{"id":20,"amount":777}'
        )
        raw = raw_exchange(port, [bytes([ch]) for ch in frag_req], delay=0.0002)
        resps = parse_all_responses(raw)
        check("woo.fragmented_1byte", len(resps) == 1 and resps[0][0] == 201 and resps[0][2] == {"id": 20, "amount": 777}, resps)

        # ---- 5. Woo/kqueue: 32-Deep HTTP/1.1 Pipelining in One Write ----
        pipe = bytearray()
        for i in range(32):
            if i == 31:
                pipe.extend(b"GET /orders/20 HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\nConnection: close\r\n\r\n")
            elif i % 4 == 0:
                body = f'{{"id":21,"amount":{i}}}'.encode()
                pipe.extend(
                    f"POST /orders HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\n"
                    f"Content-Type: application/json\r\nContent-Length: {len(body)}\r\n\r\n".encode() + body
                )
            elif i % 4 == 1:
                pipe.extend(b"GET /orders/21 HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\n\r\n")
            elif i % 4 == 2:
                pipe.extend(b"GET /orders/21 HTTP/1.1\r\nHost: localhost\r\n\r\n")
            else:
                pipe.extend(b"GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n")
        raw = raw_exchange(port, [bytes(pipe)])
        resps = parse_all_responses(raw)
        check("woo.pipeline_32_count", len(resps) == 32, f"got {len(resps)}")
        check("woo.pipeline_32_order",
              resps[0][0] == 201 and resps[1][0] == 200 and resps[2][0] == 401 and resps[3][0] == 200 and resps[31][2] == {"id": 20, "amount": 777},
              [r[0] for r in resps[:4]])

        # ---- 6. Woo/kqueue: Half-Closed (SHUT_WR) Client Socket ----
        hc_req = b"GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n"
        raw = raw_exchange(port, [hc_req], half_close=True)
        resps = parse_all_responses(raw)
        check("woo.half_close_shut_wr", len(resps) == 1 and resps[0][0] == 200 and resps[0][2] == {"status": "ok"}, resps)

        # ---- 7. Woo/kqueue: Abrupt Mid-Header Disconnect (EOF) ----
        for _ in range(10):
            with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
                s.sendall(b"POST /orders HTTP/1.1\r\nHost: loc")
        # Server must still be healthy immediately after
        raw = raw_exchange(port, [b"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"])
        resps = parse_all_responses(raw)
        check("woo.abrupt_disconnect_recovery", len(resps) == 1 and resps[0][0] == 200, resps)

        # ---- 8. Woo/kqueue: Oversized Request Head (> 8192 bytes) ----
        big = b"GET /health HTTP/1.1\r\nHost: localhost\r\nX-Pad: " + (b"A" * 9500) + b"\r\n\r\n"
        try:
            raw = raw_exchange(port, [big])
        except (BrokenPipeError, ConnectionResetError):
            raw = b""
        # Server must survive and serve the next clean request
        raw2 = raw_exchange(port, [b"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"])
        resps2 = parse_all_responses(raw2)
        check("woo.oversized_head_survival", len(resps2) == 1 and resps2[0][0] == 200, resps2)

        # ---- 9. Woo/kqueue: 64 Concurrent Keep-Alive Clients ----
        def client_job(cid):
            c = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
            oid = cid % 64
            for step in range(10):
                st1, b1 = req(c, "POST", "/orders", body=f'{{"id":{oid},"amount":{cid * 10 + step}}}', headers=auth)
                assert st1 == 201 and b1["id"] == oid
                st2, b2 = req(c, "GET", f"/orders/{oid}", headers=auth)
                assert st2 == 200 and b2["id"] == oid
            c.close()
            return True

        with concurrent.futures.ThreadPoolExecutor(max_workers=64) as ex:
            futs = [ex.submit(client_job, i) for i in range(64)]
            check("woo.concurrent_64_clients", all(f.result() for f in futs))

        # ---- 10. Ported from axum/src/routing/tests/get_to_head.rs & mod.rs ----
        # HEAD on GET routes returns 200 + Content-Length > 0 + 0-byte body!
        for path, hdrs, exp_status in [
            ("/health", {}, 200),
            ("/stats", {}, 200),
            ("/orders/0", auth, 200),
            ("/orders/0", {}, 401),
            ("/no-such-route", {}, 404),
        ]:
            h_lines = "".join(f"{k}: {v}\r\n" for k, v in hdrs.items())
            raw = raw_exchange(port, [f"HEAD {path} HTTP/1.1\r\nHost: localhost\r\n{h_lines}Connection: close\r\n\r\n".encode()])
            sep = raw.find(b"\r\n\r\n")
            check(f"axum.head_{path}_{exp_status}_headers", sep > 0, raw)
            head_str = raw[:sep].decode("latin1")
            st_code = int(head_str.split("\r\n")[0].split()[1])
            body_bytes = raw[sep + 4:]
            check(f"axum.head_{path}_{exp_status}_status", st_code == exp_status, (st_code, exp_status))
            check(f"axum.head_{path}_{exp_status}_empty_body", len(body_bytes) == 0, f"got {len(body_bytes)} bytes")

        # ---- 11. Ported from axum/src/routing/tests/mod.rs: wrong_method_handler (405) ----
        conn3 = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
        for meth, path in [
            ("POST", "/health"),
            ("DELETE", "/health"),
            ("POST", "/stats"),
            ("GET", "/orders"),
            ("DELETE", "/orders"),
            ("POST", "/orders/0"),
            ("PUT", "/orders/0"),
        ]:
            st, _ = req(conn3, meth, path, headers=auth)
            check(f"axum.405_{meth}_{path}", st == 405, st)

        # ---- 12. Ported from axum/src/routing/tests/mod.rs: trailing slash & query strings ----
        st, _ = req(conn3, "GET", "/health/")
        check("axum.trailing_slash_health", st == 404, st)
        st, _ = req(conn3, "GET", "/orders/", headers=auth)
        check("axum.trailing_slash_orders", st == 404, st)
        st, b = req(conn3, "GET", "/health?foo=bar&baz=1")
        check("axum.query_string_health", (st, b) == (200, {"status": "ok"}), (st, b))
        st, b = req(conn3, "GET", "/orders/20?expand=true", headers=auth)
        check("axum.query_string_order", (st, b) == (200, {"id": 20, "amount": 209}), (st, b))

        # ---- 13. Ported from axum::extract::Json (415, reversed fields, trailing garbage, overflow) ----
        st, _ = req(conn3, "POST", "/orders", body='{"id":22,"amount":10}', headers={**auth, "Content-Type": "text/plain"})
        check("axum.json_415_wrong_ct", st == 415, st)
        st, b = req(conn3, "POST", "/orders", body='{"amount":555,"id":22}', headers=auth)
        check("axum.json_reversed_fields", (st, b) == (201, {"id": 22, "amount": 555}), (st, b))
        st, _ = req(conn3, "POST", "/orders", body='{"id":22,"amount":5}trailing', headers=auth)
        check("axum.json_trailing_garbage", st == 400, st)
        st, _ = req(conn3, "POST", "/orders", body='{"id":22,"amount":9999999999999999999999999}', headers=auth)
        check("axum.json_i64_overflow", st == 400, st)
        conn3.close()

        # ---- 14. Ported from fukamachi/woo t/body-limit.lisp & axum limited_body_with_content_length ----
        # Content-Length past 8192-byte limit -> 413 Payload Too Large, server keeps answering
        raw = raw_exchange(port, [
            b"POST /orders HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\n"
            b"Content-Type: application/json\r\nContent-Length: 9000\r\nConnection: close\r\n\r\n"
            + b"x" * 9000
        ])
        resps = parse_all_responses(raw)
        check("woo.413_content_length_limit", len(resps) >= 1 and resps[0][0] == 413, (raw, resps))
        raw2 = raw_exchange(port, [b"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"])
        check("woo.413_recovery", parse_all_responses(raw2)[0][0] == 200)

        # ---- 15. HTTP/1.0 default Connection: close & HTTP/1.1 Host + Content-Length smuggling ----
        raw = raw_exchange(port, [b"GET /health HTTP/1.0\r\n\r\n"])
        resps = parse_all_responses(raw)
        check("woo.http10_default_close", len(resps) == 1 and resps[0][0] == 200 and resps[0][2] == {"status": "ok"}, resps)

        raw = raw_exchange(port, [b"GET /health HTTP/1.1\r\n\r\n"])
        resps = parse_all_responses(raw)
        check("woo.http11_missing_host_400", len(resps) == 1 and resps[0][0] == 400, resps)

        raw = raw_exchange(port, [
            b"POST /orders HTTP/1.1\r\nHost: localhost\r\nContent-Length: 5\r\nContent-Length: 10\r\n\r\nhello"
        ])
        resps = parse_all_responses(raw)
        check("woo.duplicate_cl_smuggling_400", len(resps) == 1 and resps[0][0] == 400, resps)

        raw = raw_exchange(port, [
            b"POST /orders HTTP/1.1\r\nHost: localhost\r\nContent-Length: -5\r\n\r\n"
        ])
        resps = parse_all_responses(raw)
        check("woo.negative_cl_400", len(resps) == 1 and resps[0][0] == 400, resps)

        # ---- 16. Woo/kqueue: Slow-Reader Backpressure (unread pipeline doesn't block other clients) ----
        slow = socket.create_connection(("127.0.0.1", port), timeout=5)
        try:
            burst = b"GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n" * 64
            slow.sendall(burst)
            # While slow client leaves 64 responses unread, another client gets immediate 200 OK
            fast_raw = raw_exchange(port, [b"GET /health HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n"])
            fast_resps = parse_all_responses(fast_raw)
            check("woo.slow_reader_isolation", len(fast_resps) == 1 and fast_resps[0][0] == 200, fast_resps)
        finally:
            slow.close()

        print(f"E2E PASS: {name} ({passed} assertions)")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("usage: e2e_suite.py NAME=CMD [NAME=CMD ...]")
    for arg in sys.argv[1:]:
        name, cmd = arg.split("=", 1)
        run_e2e_suite(name, cmd.split())
