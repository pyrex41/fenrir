"""Dynamic assembly block counts for straight-line AArch64 ELF text."""
from collections import Counter, defaultdict
import re


def instrument(source, names):
    # x16/x17 are call temporaries. Neither may be live across a probe.
    # The probe uses no stack and preserves arithmetic flags.
    if re.search(r"\b[wx]1[67]\b", source):
        raise ValueError("cannot reserve x16 and x17")
    output, blocks = [], []
    label = "entry"
    first = True
    for line in source.splitlines():
        token = line.split("//")[0].strip()
        if token.endswith(":"):
            first = True
            match = re.fullmatch(r"Lfn(\d+):", token)
            if match:
                label = names[match[1]]
            elif re.fullmatch(r"[a-zA-Z_]\w*:", token) and not token.startswith("L"):
                label = token[:-1]
        elif token and not token.startswith("."):
            if first:
                offset = 8*len(blocks)
                if offset >= 32768:
                    raise ValueError("too many blocks")
                output.extend(["adrp x16, hits", "add x16, x16, :lo12:hits",
                               f"ldr x17, [x16, #{offset}]", "add x17, x17, #1",
                               f"str x17, [x16, #{offset}]"])
                blocks.append((label, []))
                first = False
            for insn in token.split(";"):
                if first:
                    raise ValueError("compound branch")
                op = insn.split()[0]
                first = bool(re.fullmatch(r"b\.?(eq|ne|cs|hs|cc|lo|mi|pl|vs|vc|hi|ls|ge|lt|gt|le|al|nv)", op)) or op in (
                    "b", "cbz", "cbnz", "tbz", "tbnz", "br", "blr", "bl", "ret", "brk")
                blocks[-1][1].append(insn.strip())
        output.append(line)
    return "\n".join(output)+"\n", blocks


def summarize(blocks, hits):
    groups, calls, ops = defaultdict(Counter), Counter(), Counter()
    for (fn, lines), count in zip(blocks, hits, strict=True):
        if not count:
            continue
        for line in lines:
            op = line.split()[0]
            ops[op] += count
            stats = groups[fn]
            stats["instructions"] += count
            if op.startswith(("ld","st")):
                stats["memory"] += count
                if re.search(r"\[sp\b", line):
                    stats["sp"] += count
            if op in ("bl", "blr"):
                stats["calls"] += count
                target = line.split()[1]
                calls[target] += count
    return dict(functions=groups, calls=calls, opcodes=ops, instructions=sum(ops.values()),
                blocks=len(blocks), executed=sum(hits))
