"""Build the pair request with the locked frontend, run Shen and cold-boot Solo5."""
import argparse
import json
import os
from pathlib import Path
import struct
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE.parent/"contracts"))
from toolchain import require, sha

IMAGE = "sha256:2973c75c0af0a7a3d9d960cd66031bbb994089a46b3741b9ce6ca08427902409"
JIT = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
SOURCE = "verification/add-image/pair.fen"
CASES = [(0, 0), (3, 5), (-5, 4), (2**63-1, 0), (-2**63, 0),
         (2**63-1, 1), (-2**63, -1), (-2**63, 2**63-1),
         (-2**63, -2**63), (2**63-1, 2**63-1)]


def run(*args, **kwargs):
    return subprocess.run(args, cwd=ROOT, stdin=subprocess.DEVNULL, timeout=90, **kwargs)


def read(path):
    return json.loads(path.read_bytes())


def write(path, value):
    path.write_text(json.dumps(value, sort_keys=True, indent=2)+"\n")


def bits(n):
    return format(n % 2**64, "064b")


def extract(out, decimal=False):
    """Use file-backed executable PT_LOAD bytes, not disassembly text."""
    data = (out/"image").read_bytes()
    require(data[:7] == b"\x7fELF\x02\x01\x01" and
            struct.unpack_from("<HHI", data, 16) == (2, 183, 1), "expected AArch64 ELF64")
    entry, offset = struct.unpack_from("<QQ", data, 24)
    stride, count = struct.unpack_from("<HH", data, 54)
    require(stride == 56 and 0 < count <= 32, "unexpected program header layout")
    loads = []
    for i in range(count):
        kind, flags, off, addr, _, size, mem, align = struct.unpack_from(
            "<IIQQQQQQ", data, offset + stride*i)
        if kind != 1 or mem == 0:
            continue
        require(size <= mem and off+size <= len(data) and flags in (4, 5, 6)
                and addr+mem <= 2**64 and align == 4096 and addr%align == off%align,
                "invalid load")
        require(all(addr+mem <= p or p+n <= addr for p, n, *_ in loads), "overlap")
        loads.append((addr, mem, off, size, flags))
    symbols = {}
    for line in (out/"symbols").read_text().splitlines():
        row = line.split()
        if len(row) == 3 and row[2] in ("fenrir_entry", "fen_set_location", "fen_trap_location",
                                         "solo5_app_main", "Lposition10", "solo5_console_write",
                                         "sys_write", "_start"):
            require(row[2] not in symbols, "duplicate symbol")
            symbols[row[2]] = int(row[0], 16)
    require(symbols["_start"] == entry and len(symbols) == 8, "wrong symbols")
    def code(pc, length):
        [off] = [off+pc-p for p, _, off, size, flags in loads
                 if flags == 5 and p <= pc and pc+length <= p+size]
        return data[off:off+length]
    def words(name, n):
        return struct.unpack("<"+"I"*n, code(symbols[name], 4*n))
    slot = symbols["fen_trap_location"]
    require(any(f == 6 and p+s <= slot and slot+8 <= p+n for p,n,_,s,f in loads), "trap slot")
    loc = code(symbols["Lposition10"], 128).split(b"\0", 1)[0]
    require(loc == b"trap at: verification/add-image/pair.fen:3:10\n"
            and code(symbols["Lposition10"]+len(loc), 1) == b"\0", "wrong source location")
    return dict(symbols=symbols, loads=loads, location=loc.decode(),
                body=words("fenrir_entry", 14), setter=words("fen_set_location", 3),
                app=words("solo5_app_main", 57 if decimal else 49), console=words("solo5_console_write", 4),
                syscall=words("sys_write", 3))


def build(out, decimal=False):
    wrapper = "verification/add-image/" + ("decimal.S" if decimal else "request.S")
    out.mkdir(parents=True)
    jit = JIT/"bin/shen-jit"
    require(sha(jit) == read(HERE.parent/"theorems/proof.json")["jit"], "different JIT")
    artifact = out/"artifact"
    run("sh", "frontend/fenrir.sh", "emit-proof", SOURCE, artifact, out/"typing.json", check=True)
    def emit(src, name):
        with (out/(name+".log")).open("wb") as log:
            return run(jit, "script", HERE/"emit.shen", JIT/"lib", src, out/(name+".s"),
                       out/(name+".json"), stdout=log, stderr=subprocess.STDOUT).returncode
    require(emit(artifact, "program") == 0, "emission failed")
    require(read(out/"program.json") == ["10", "x1", "x0"], "operand binding")
    altered = read(artifact)
    altered["functions"][0]["body"][4][3][3] = "0"
    write(out/"wrong-projection", altered)
    require(emit(out/"wrong-projection", "bad") == 1 and
            "wrong operand layout" in (out/"bad.log").read_text(), "wrong projection accepted")
    write(out/"cases.json", [[str(x), str(y)] for x,y in CASES])
    with (out/"model.log").open("wb") as log:
        run(jit, "script", HERE/"model.shen", JIT/"lib", artifact,
            out/"cases.json", out/"runs.json", stdout=log, stderr=subprocess.STDOUT, check=True)
    docker = ["docker", "run", "--rm", "--network", "none", "--platform", "linux/arm64",
              "--cpus=1", "--memory=1g", "--user", f"{os.getuid()}:{os.getgid()}",
              "--entrypoint", "sh"]
    run(*docker, "-v", f"{ROOT}:/src:ro", "-v", f"{out}:/work", "-w", "/work", IMAGE, "-ec", f"""
export PATH=/opt/solo5-install/bin:$PATH FENRIR_MEMORY=rc
export FENRIR_SOLO5_MAIN=/src/{wrapper}
sh /src/tools/aarch64/link-spt.sh program.s image
nm -n image >symbols
objdump -d image >disassembly
""", check=True)
    image = extract(out, decimal)
    results = []
    for (x,y), steps in zip(CASES, read(out/"runs.json"), strict=True):
        total = x+y
        trap = not -2**63 <= total < 2**63
        expect = ["Trap","Overflow"] if trap else ["Ok",["int",str(total)]]
        events = [e for step in steps for e in step["events"]]
        require([e["kind"] for e in events] == ["ScopeExit","TaskTermination"] and
                all(e["outcome"] == expect for e in events) and
                steps[17]["site"] == {"node":"10","rule":"Ready"} and
                steps[17]["after"] == ("Unwind" if trap else "Value"), "different model trace")
        result = run(*docker, "-v", f"{out}:/work:ro", IMAGE, "-ec",
                     'exec /opt/solo5-install/bin/solo5-spt /work/image --solo5:quiet "$1"',
                     "sh", bits(x)+bits(y), stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        wanted = "trap: Overflow\n"+image["location"] if trap else (str(total) if decimal else bits(total))
        require(result.returncode == int(trap) and result.stdout == wanted.encode()
                and not result.stderr, f"guest disagreement on {x}, {y}")
        results.append([str(x),str(y),result.returncode,wanted])
    write(out/"native.json", dict(profile="fenrir-pair-decimal/1" if decimal else "fenrir-pair-spt/1", jit=sha(jit), image=IMAGE,
          sources={n:sha(ROOT/n) for n in [SOURCE,"backends/arm64/scalar.shen",
          "verification/add-image/emit.shen","verification/add-image/model.shen",
          wrapper,"runtime/native/managed.c","runtime/native/heap.c",
          "tools/aarch64/link-spt.sh"]}, decoded=image, runs=results,
          files={n:sha(out/n) for n in ["artifact","typing.json","program.s","program.json",
                                         "image","runs.json"]}))
    print("Matched Shen and stock SPT on", len(results), "cases,", sha(out/"image"), flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--replay", action="store_true")
    parser.add_argument("--decimal", action="store_true", help="signed decimal stdout, no newline")
    args = parser.parse_args()
    build(args.out.resolve(), args.decimal)
    if args.replay:
        require(read(args.out/"native.json") == read(HERE/("decimal.json" if args.decimal else "native.json")), "different native evidence")
