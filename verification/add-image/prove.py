"""Reconstruct THORN paths on the exact linked code against the locked arithmetic proof."""
import argparse
from copy import deepcopy
from pathlib import Path
import shutil
import subprocess
import tarfile

from native import HERE, JIT, build, read, require, sha, write
from toolchain import KERNEL, container


def search(out, kernel, image):
    require(sha(kernel) == KERNEL, "wrong kernel")
    with tarfile.open(kernel) as archive:
        archive.extractall(out, filter="data")
    s = image["symbols"]
    write(out/"words.json", [s["fenrir_entry"], image["body"],
                             s["fen_set_location"], image["setter"]])
    with (out/"thorn.log").open("wb") as log:
        subprocess.run([JIT/"bin/shen-jit", "script", HERE/"search.shen", JIT/"lib",
                        out/"ShenOSKernel-43.7/lib"], cwd=out, stdin=subprocess.DEVNULL,
                       stdout=log, stderr=subprocess.STDOUT, check=True, timeout=40)
    paths = read(out/"paths.json")
    require(len(paths) == 2 and all(0 < len(p) <= 32 for p in paths), "missing path")
    return paths


def render(image, paths):
    s = image["symbols"]
    # The BL at index 19 determines the saved caller PC.
    pc = s["solo5_app_main"]+4*19
    bl = image["app"][19]
    require(bl >> 26 == 37 and pc + (bl % 2**26)*4 == s["fenrir_entry"], "bad request call")
    fields = dict(entry=s["fenrir_entry"], caller=pc+4, setter=s["fen_set_location"],
                  message=s["Lposition10"], slot=s["fen_trap_location"], body=image["body"],
                  helper=image["setter"], ok_path=paths[0], trap_path=paths[1],
                  site_bytes=list(image["location"].encode()+b"\0"))
    def literal(v):
        if isinstance(v, (list, tuple)):
            return "["+";".join(map(literal, v))+"]"
        require(type(v) is int and 0 <= v < 2**32, "invalid word")
        return hex(v)
    return ("From Coq Require Import ZArith List.\nImport ListNotations.\nOpen Scope Z_scope.\n"
            + "".join(f"Definition {name} := {literal(value)}.\n" for name,value in fields.items()))


def prove(base, name, kernel, replay):
    require(name.isascii() and name.isidentifier(), "use a fresh simple proof directory name")
    out = base/name
    require(sha(base/"checked-add.json") == sha(HERE.parent/"extensions/checked-add/checked-add.json"),
            "expected exact checked-add replay")
    for receipt in ["report.json", "checked-add.json"]:
        record = read(base/receipt)
        for f, digest in record["outputs"].items():
            require(sha(base/f) == digest, "changed arithmetic input "+f)
    require(sha(base/"report.json") == read(base/"checked-add.json")["baseReport"], "changed base")
    build(out)
    require(read(out/"native.json") == read(HERE/"native.json"), "changed guest")
    image = read(out/"native.json")["decoded"]
    paths = search(out, kernel, image)
    shutil.copyfile(HERE/"Call.v", out/"Call.v")
    shutil.copyfile(HERE.parent/"preservation/AddFlag.v", out/"AddFlag.v")
    (out/"Image.v").write_text(render(image, paths))
    for control in ["opcode", "branch", "location", "path"]:
        (out/control).mkdir()
        bad = deepcopy(image)
        route = deepcopy(paths)
        if control == "opcode":
            bad["body"][1] ^= 1 << 30  # SUBS instead of ADDS
        elif control == "branch":
            bad["body"][2] ^= 1  # VS instead of VC
        elif control == "location":
            bad["location"] = image["location"].replace(":3:10", ":3:11")
        else:
            route[1].remove(image["symbols"]["fen_set_location"])
        (out/control/"Image.v").write_text(render(bad, route))
    result = container(base, """
cd /proof/"""+name+"""
cp ../*.vo .
compile() { /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }
compile AddFlag
compile Image
compile Call
for c in opcode branch location path; do
  cp *.vo Call.v "$c/"
  (cd "$c" && compile Image &&
    if compile Call > failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Call
""", name+"/proof.log", timeout=1500)
    require(result.splitlines() == ["Closed under the global context"]*5, "assumption audit")
    failures = {}
    for control in ["opcode", "branch", "location", "path"]:
        failure = (out/control/"failure.log").read_text()
        require(("Not convertible" in failure or "Unable to unify" in failure)
                and 'File "./Call.v"' in failure, "unrelated failure in "+control)
        failures[control] = next(s for s in failure.splitlines() if s.startswith('File "./Call.v"'))
    receipt = dict(format="fenrir-pair-call/1", base=sha(base/"checked-add.json"), kernel=KERNEL,
                   closed=5, coqchk="Call", controls=failures, paths=paths,
                   inputs={f:sha(out/f) for f in ["AddFlag.v","Image.v","Call.v","native.json"]},
                   tools={f:sha(HERE/f) for f in ["native.py","prove.py","search.shen"]},
                   scope="local instruction model from fenrir_entry to return")
    if replay:
        require(receipt == read(HERE/"call.json") and sha(out/"Image.v") == sha(HERE/"Image.v"),
                "changed proof receipt")
    write(out/"call.json", receipt)
    print("Call checked through both exits, including reporter, under the local model")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--kernel", type=Path, required=True)
    p.add_argument("--name", default="pair")
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    prove(args.base.resolve(), args.name, args.kernel, args.replay)
