"""Lossless, little endian serialization for Rocq. No ELF interpretation here."""
import re
import struct


def blocks(seq, n):
    for i in range(0, len(seq), n):
        yield seq[i:i+n]


def pack(raw):
    if not raw or len(raw) % 8 or len(raw) > 256*1024:
        raise ValueError("expected a small image of whole doublewords")
    def literal(xs):
        return "["+";".join(xs)+"]"
    def line(bs):
        return literal(hex(v) for v, in struct.iter_unpack("<Q", bs))
    pages = literal(literal(line(chunk) for chunk in blocks(page, 128))
                    for page in blocks(raw, 4096))
    if b"".join(struct.pack("<Q",int(x,16)) for x in re.findall("0x[0-9a-f]+", pages)) != raw:
        raise ValueError("packing error")
    return ("From Coq Require Import ZArith List.\nImport ListNotations.\nOpen Scope Z_scope.\n"
            f"Definition image_length := {len(raw)}.\n"
            f"Definition pages : list (list (list Z)) := {pages}.\n")
