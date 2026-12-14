"""Untrusted interval proposal for the linked flag calculation."""
import json
from pathlib import Path
import struct
import sys

from dispatch import window_offset, ENTRY
from implicants.intervals import discover


def generate(image, out):
    start = window_offset(image) + 0x101960 - ENTRY
    words = struct.unpack_from("<5I", image, start)
    a, b, c, select, ret = words
    if (a & ~0x3ffc00, b & ~0x3ffc00, c & ~0x1f0000, select, ret) != (
            0x7100001f, 0x51000000, 0x7a401800, 0x1a9f87e0, 0xd65f03c0):
        raise ValueError("UNKNOWN classifier")
    eq, sub, bound = (a >> 10) & 4095, (b >> 10) & 4095, (c >> 16) & 31
    result = discover([x == eq or (x-sub) % 2**32 <= bound for x in range(256)])
    parts = [f"({l} <= x <= {h})" if l != h else f"x = {l}"
             for l, h in result["intervals"]]
    result.update(words=list(words), domain=[0, 255], budget=32)
    (out/"classifier.json").write_text(json.dumps(result, indent=2)+"\n")
    predicate = " \\/ ".join(parts) or "False"
    (out/"SpaceCover.v").write_text(
        "(* Generated candidate only. Checked in SpaceSlice. *)\n"
        "From Coq Require Import ZArith.\nOpen Scope Z_scope.\n"
        f"Definition space_cover (x:Z) : Prop := {predicate}.\n"
        "Print Assumptions space_cover.\n")


if __name__ == "__main__":
    generate(Path(sys.argv[1]).read_bytes(), Path(sys.argv[2]))
