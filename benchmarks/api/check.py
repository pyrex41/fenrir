#!/usr/bin/env python3
"""Shared HTTP/1.1 wire conformance test suite for Fenrir, Rust Axum, and C API servers."""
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
        raise RuntimeError(f"failed to start {cmd}: got {line!r} / {proc.stderr.read()!r}")
    return proc, int(m.group(1))


def req(conn, method, path, body=None, headers=None):
    hdrs = {"Host": "localhost"}
    if headers:
        hdrs.update(headers)
    if body is not None:
        hdrs.setdefault("Content-Type", "application/json")
    conn.request(method, path, body=body, headers=hdrs)
    resp = conn.getresponse()
    raw = resp.read().decode("utf-8")
    return resp.status, json.loads(raw)


def verify_server(name, cmd):
    proc, port = start_server(cmd)
    try:
        conn = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
        auth = {"Authorization": "Bearer secret-token"}

        st, body = req(conn, "GET", "/health")
        assert (st, body) == (200, {"status": "ok"}), f"{name} health: {(st, body)}"

        st, body = req(conn, "GET", "/stats")
        assert (st, body) == (200, {"orders": 0, "total": 0, "requests": 2}), f"{name} stats0: {(st, body)}"

        # Auth middleware short-circuit (401)
        st, body = req(conn, "GET", "/orders/7")
        assert (st, body) == (401, {"error": "unauthorized"}), f"{name} unauth get: {(st, body)}"
        st, body = req(conn, "POST", "/orders", body='{"id":7,"amount":420}')
        assert (st, body) == (401, {"error": "unauthorized"}), f"{name} unauth post: {(st, body)}"

        # Create, Read, Update, Stats, Delete
        st, body = req(conn, "POST", "/orders", body='{"id":7,"amount":420}', headers=auth)
        assert (st, body) == (201, {"id": 7, "amount": 420}), f"{name} create: {(st, body)}"

        st, body = req(conn, "GET", "/orders/7", headers=auth)
        assert (st, body) == (200, {"id": 7, "amount": 420}), f"{name} get7: {(st, body)}"

        st, body = req(conn, "POST", "/orders", body='{"id":7,"amount":500}', headers=auth)
        assert (st, body) == (201, {"id": 7, "amount": 500}), f"{name} update7: {(st, body)}"

        st, body = req(conn, "POST", "/orders", body='{"id":12,"amount":150}', headers=auth)
        assert (st, body) == (201, {"id": 12, "amount": 150}), f"{name} create12: {(st, body)}"

        st, body = req(conn, "GET", "/stats")
        assert st == 200 and body["orders"] == 2 and body["total"] == 650, f"{name} stats1: {(st, body)}"

        st, body = req(conn, "DELETE", "/orders/7", headers=auth)
        assert (st, body) == (200, {"deleted": 7}), f"{name} del7: {(st, body)}"

        st, body = req(conn, "GET", "/orders/7", headers=auth)
        assert (st, body) == (404, {"error": "not_found"}), f"{name} get7-deleted: {(st, body)}"

        st, body = req(conn, "GET", "/nope")
        assert (st, body) == (404, {"error": "not_found"}), f"{name} 404: {(st, body)}"

        # Rate-limit middleware (client 999 capped at 3)
        rl_hdrs = {**auth, "X-Client-Id": "999"}
        for i in range(3):
            st, body = req(conn, "GET", "/orders/12", headers=rl_hdrs)
            assert (st, body) == (200, {"id": 12, "amount": 150}), f"{name} rl {i}: {(st, body)}"
        st, body = req(conn, "GET", "/orders/12", headers=rl_hdrs)
        assert (st, body) == (429, {"error": "rate_limited"}), f"{name} rl 4th: {(st, body)}"

        # Keep-alive pipelining on raw socket
        conn.close()
        with socket.create_connection(("127.0.0.1", port), timeout=5) as s:
            wire = (
                b"GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n"
                b"GET /orders/12 HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\nConnection: close\r\n\r\n"
            )
            s.sendall(wire)
            chunks = []
            while True:
                data = s.recv(4096)
                if not data:
                    break
                chunks.append(data)
            resp = b"".join(chunks).decode("utf-8")
            assert '{"status":"ok"}' in resp and '{"id":12,"amount":150}' in resp, f"{name} pipeline: {resp!r}"

        print(f"PASS: {name}")
    finally:
        proc.terminate()
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit("usage: check.py NAME=CMD [NAME=CMD ...]")
    for arg in sys.argv[1:]:
        name, cmd = arg.split("=", 1)
        verify_server(name, cmd.split())
