"""Independent mutation checks on the retained linked parser."""
from pathlib import Path
import sys
from dispatch import ENTRY, window_offset, HERE, discover, render


def check_dispatch(jit, image):
    candidates = discover(jit, image)
    if len(candidates) != 1:
        raise ValueError("UNKNOWN parser path")
    candidate = candidates[0]
    if render(candidate) != (HERE/"DispatchWords.v").read_text():
        raise ValueError("dispatch proof drift")
    for edge, mask in zip(candidate, (32, 1), strict=True):
        offset = window_offset(image) + edge[0] - ENTRY
        word = edge[-1]
        if image[offset:offset+4] != word.to_bytes(4, "little"):
            raise ValueError("mutation site")
        altered = bytearray(image)
        altered[offset] ^= mask
        if discover(jit, altered):
            raise ValueError("mutated path accepted")
    print("linked path reproduced, changed target and destination rejected")


if __name__ == "__main__":
    check_dispatch(Path(sys.argv[1]).resolve(), Path(sys.argv[2]).read_bytes())
