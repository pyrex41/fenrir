"""Rebuild the complete image input for Rocq and check the application summaries."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from pack import pack
from toolchain import container

PROOFS = ("Request.v", "Loaded.v", "Application.v")


def check(base, pair, name, replay):
    require(all(s.isascii() and s.isidentifier() for s in (name, pair)), "bad directory name")
    src = base/pair
    require(read(src/"call.json") == read(HERE/"call.json"), "wrong call")
    for n, h in read(src/"call.json")["inputs"].items():
        require(sha(src/n) == h, "changed call input "+n)
    require(sha(src/"image") == read(HERE/"native.json")["files"]["image"], "wrong executable")
    out = base/name
    out.mkdir()
    raw = (src/"image").read_bytes()
    (out/"Packed.v").write_text(pack(raw))
    for file in PROOFS:
        shutil.copyfile(HERE/file, out/file)
    # Offsets in this exact executable, independent of its runtime symbol table.
    controls = {
        "permissions": (64+56+4, 1, "Loaded"),  # remove PF_X
        "message": (4096+0x2abc, 1, "Loaded"),
        "syscall": (4096+0x298c, 32, "Loaded"),
        "placement": (4096+0x2a08, 1, "Application"),  # MOV x0,x0
    }
    for n, (offset, mask, _) in controls.items():
        (out/n).mkdir()
        altered = bytearray(raw)
        altered[offset] ^= mask
        (out/n/"Packed.v").write_text(pack(altered))
    result = container(base, f"""
cd /proof/{name}
cp ../{pair}/*.vo .
compile() {{ /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }}
compile Packed
compile Request
compile Loaded
compile Application
for c in permissions message syscall placement; do
  cp *.vo Loaded.v Application.v "$c/"
  (cd "$c"
   compile Packed
   if test "$c" = placement; then
     compile Loaded > headers.log
     check=Application
   else
     check=Loaded
   fi
   if compile "$check" > failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Application
""", name+"/proof.log", timeout=1500)
    require(result.splitlines() == ["Closed under the global context"]*10, "assumption audit")
    failures = {}
    for n, (_, _, module) in controls.items():
        log = (out/n/"failure.log").read_text()
        require(f'File "./{module}.v"' in log and
                ("Unable to unify" in log or "incomplete proof" in log or "Not convertible" in log),
                "unexpected failure "+n)
        failures[n] = next(s for s in log.splitlines() if s.startswith('File "./'))
    receipt = dict(format="fenrir-pair-application/1", call=sha(src/"call.json"),
                   closed=10, coqchk="Application", controls=failures,
                   image=sha(src/"image"), packed=sha(out/"Packed.v"),
                   sources={f:sha(out/f) for f in PROOFS},
                   tools={f:sha(HERE/f) for f in ("pack.py","application.py")},
                   scope="ELF PT_LOAD model and application summaries through return to solo5_exit")
    if replay:
        require(receipt == read(HERE/"application.json"), "different application evidence")
    write(out/"application.json",receipt)
    print("ELF and local application theorem checked, four ELF mutants rejected")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--pair", default="pair")
    p.add_argument("--name", default="app")
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    check(args.base.resolve(),args.pair,args.name,args.replay)
