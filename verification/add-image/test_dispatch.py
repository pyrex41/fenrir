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


def check_call(image):
    from return_instance import call_instance, instantiate
    args = (0x101e94, 0x101970, "space")
    for render_site, name in [(call_instance, "SpaceCall"), (instantiate, "SpaceReturn")]:
        expected = (HERE/(name+".v")).read_text()
        if render_site(image, *args) != expected:
            raise ValueError(name+" generation drift")
        for address, mask in [(args[0], 1), (args[0]+3, 128), (args[1], 1)]:
            altered = bytearray(image)
            altered[window_offset(image)+address-ENTRY] ^= mask
            try:
                result = render_site(altered, *args)
            except ValueError as exc:
                if address == args[0] or str(exc) != "expected linked BL and RET":
                    raise
            else:
                if address != args[0] or result == expected:
                    raise ValueError(name+" mutation indistinguishable")
    print("call and return reproduced, target and opcode mutations distinguished")


def check_load(jit, image):
    from separator import generate
    from tempfile import TemporaryDirectory
    with TemporaryDirectory() as tmp:
        generate(jit, image, Path(tmp))
        for name in ("SeparatorWord.v", "SeparatorStage.v", "SeparatorRun.v"):
            if (Path(tmp)/name).read_bytes() != (HERE/name).read_bytes():
                raise ValueError(name+" generation drift")
    # Change the destination, base, offset, access size and the following call.
    start = window_offset(image) + 0x101e90 - ENTRY
    for bit in (0, 5, 10, 30, 63):
        altered = bytearray(image)
        altered[start+bit//8] ^= 1 << (bit % 8)
        if discover(jit, altered, loads=True):
            raise ValueError(f"load mutation accepted at bit {bit}")
    print("three load modules reproduced, five path mutations rejected")


if __name__ == "__main__":
    image = Path(sys.argv[2]).read_bytes()
    check_dispatch(Path(sys.argv[1]).resolve(), image)
    check_call(image)
    check_load(Path(sys.argv[1]).resolve(), image)
