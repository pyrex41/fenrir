"""Recover the sites from the measured ELF images, before and after compaction."""
import json
import os
from pathlib import Path
import re
import runpy
import subprocess

from toolchain import require, sha

ROOT = Path(__file__).resolve().parents[2]
SPEED = ROOT / "verification/solo5-speed"
TARGET = "solo5-arm64-spt"
TIMES = "0c5668b5786286c336c1786cb36d80063d0f90527e7422fad678323afb55c81d"
unpack = runpy.run_path(str(ROOT/"verification/extensions/replay-benchmarks.py"))["unpack"]


def inputs(out, name):
    src = SPEED/name
    files = json.loads((src/"report.json").read_bytes())["kernels"]
    names = {key+"/"+f: h for key, row in files.items() for f, h in row["files"].items()}
    require(all(".." not in Path(n).parts and not Path(n).is_absolute() for n in names), "bad path")
    unpack(src/"code.tar.gz", out, names)
    require(all(sha(out/n) == h for n, h in names.items()), "bundle mismatch")
    return out/TARGET


def link(d, image, expected):
    subprocess.run([
        "docker", "run", "--rm", "--network", "none", "--platform", "linux/arm64",
        "--cpus=1", "--memory=1g", "--user", f"{os.getuid()}:{os.getgid()}",
        "-v", f"{ROOT}:/src:ro", "-v", f"{d}:/work", "-w", "/work", "--entrypoint",
        "sh", image, "-ec", """
export PATH=/opt/solo5-install/bin:$PATH FENRIR_MEMORY=rc
export FENRIR_SOLO5_MAIN=/src/benchmarks/prover/timed-spt.c
sh /src/tools/aarch64/link-spt.sh selected.s program.spt
nm -n program.spt > symbols
objdump -d program.spt > disassembly
"""], check=True, timeout=120)
    require(sha(d/"program.spt") == expected, "different linked image")
    symbols = {name: int(addr, 16) for addr, name in re.findall(
        r"^([0-9a-f]+) [tT] (\S+)$", (d/"symbols").read_text(), re.M)}
    words = {int(pc, 16): int(word, 16) for pc, word in re.findall(
        r"^\s*([0-9a-f]+):\s+([0-9a-f]{8})\s", (d/"disassembly").read_text(), re.M)}

    # Code before the literal pool contains only labels and single instructions.
    # Check every named label against the ELF symbol table, including adjacent labels.
    pc = symbols["fenrir_entry"]
    code = []
    for line in (d/"selected.s").read_text().split("\nfenrir_entry:\n")[1].splitlines():
        if line.startswith("."):
            break
        if line.endswith(":"):
            if not line[:-1].isdigit():
                require(symbols[line[:-1]] == pc, "region PC mismatch")
        else:
            require(line and pc in words, "missing instruction")
            code.append((line, pc, words[pc]))
            pc += 4
    return code


def recover(out, jit):
    src = SPEED/"compact/times.json"
    require(sha(src) == TIMES, "changed measurement reference")
    ref = json.loads(src.read_bytes())
    require(sha(jit) == ref["jit"], "different Shen/JIT from measured package")
    old = inputs(out/"before", "installed")
    new = inputs(out/"after", "installed-compact")
    sites = []
    for lane in ("search", "check"):
        expected = ref["rows"][TARGET+"/"+lane]["files"]
        for d, variant in [(old/lane, "selected"), (new/lane, "compact")]:
            require(sha(d/"selected.s") == expected[variant+".s"], "different assembly")
            subprocess.run([ROOT/"bin/fenrir", "verify-region", d], check=True, timeout=90)
        part = (old/lane/"part.s").read_bytes()
        require(part == (new/lane/"part.s").read_bytes(), "different region")
        plan = new/lane/"compact.json"
        require(sha(plan) == expected["compact.json"], "different compaction plan")
        before = link(old/lane, ref["image"], expected["selected.spt"])
        after = link(new/lane, ref["image"], expected["compact.spt"])
        lines = part.decode().splitlines()
        delta = 0
        for i, op, *replacement in json.loads(plan.read_bytes()):
            if op == "pair":
                j = sum(not line.endswith(":") for line in lines[:i])
                first, second = before[j:j+2]
                pair = after[j-delta]
                require([first[0], second[0]] == lines[i:i+2] and [pair[0]] == replacement,
                        "site drift")
                sites.append(dict(lane=lane, line=i, before=first[1], after=pair[1],
                                  words=[first[2], second[2], pair[2]]))
            delta += {"select": 3, "address": 1, "fall": 1, "pair": 1}[op]
        require(len(before)-delta == len(after), "incomplete plans")
    require(len(sites) == 10, "expected all ten measured pair rewrites")
    return sites
