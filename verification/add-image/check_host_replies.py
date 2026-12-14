"""Bounded reply-count exploration. Independent of the mathematical replay."""
import hashlib
import json
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def check(image):
    receipt = json.loads((HERE / "decimal.json").read_text())
    wrapper = (HERE / "decimal.S").read_bytes()
    if hashlib.sha256(wrapper).hexdigest() != receipt["sources"]["verification/add-image/decimal.S"]:
        raise ValueError("wrapper changed")
    if hashlib.sha256(image).hexdigest() != receipt["files"]["image"]:
        raise ValueError("image changed")
    header = b"trap: Overflow\n"
    site = b"trap at: verification/add-image/pair.fen:3:10\n"
    if header not in image or site + b"\0" not in image:
        raise ValueError("diagnostic changed")
    run = subprocess.run(["maude", "-no-banner", "-no-wrap", "host-replies.maude"],
                         cwd=HERE, text=True, capture_output=True, timeout=30, check=True)
    if run.stderr or "No more solutions." not in run.stdout:
        raise RuntimeError(run.stderr or "incomplete search")
    states = [line for line in run.stdout.splitlines() if line.startswith("S:State -->")]
    expected = {(n, a, 0, 0) for n in range(1, 21) for a in range(-1, n + 1)}
    expected.update((0, a, b, 1) for a in range(-1, len(header) + 1)
                    for b in range(-1, len(site) + 1))
    actual = {tuple(map(int, re.findall(r"-?\d+", line))) for line in states}
    if actual != expected or len(states) != len(expected):
        raise ValueError("unexpected terminal states")
    exact = sum((a, b) == ((n, 0) if n else (len(header), len(site)))
                for n, a, b, status in actual)
    print(f"{len(states)} reply cases, {exact} complete, {len(states)-exact} truncated")


if __name__ == "__main__":
    check(Path(sys.argv[1]).read_bytes())
