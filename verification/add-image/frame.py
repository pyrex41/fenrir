"""Replay the byte-level reporter specification and its counterexamples."""
import argparse
from pathlib import Path
import re
import shutil

from native import HERE, read, require, sha, write
from toolchain import container

CHANGES = {
    "adjacent": ("(spill l+8) caller", "(spill l+9) caller"),
    "return": ("(spill l+8) caller", "(spill l+8) (caller+4)"),
    "location": ("slot message.\n\nTheorem report_frame", "slot (message+1).\n\nTheorem report_frame"),
}


def run(base, name, replay):
    require(name.isascii() and name.isidentifier(), "invalid directory")
    require(read(base/"process/process.json") == read(HERE/"process.json"), "wrong process proof")
    d = base/name
    d.mkdir()
    shutil.copyfile(HERE/"FrameBytes.v", d/"FrameBytes.v")
    src = (d/"FrameBytes.v").read_text()
    for tag, (a,b) in CHANGES.items():
        require(src.count(a) == 1, "bad control "+tag)
        (d/tag).mkdir()
        (d/tag/"FrameBytes.v").write_text(src.replace(a,b))
    result = container(base, f"""
cd /proof/{name}
cp ../process/*.vo .
compile() {{ /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri FrameBytes.v; }}
compile
for c in {" ".join(CHANGES)}; do
  cp *.vo "$c/"
  (cd "$c"
   if compile >failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri FrameBytes
""", name+"/proof.log", timeout=1800)
    require(result.splitlines() == ["Closed under the global context"]*2, "unexpected assumptions")
    controls = {}
    start = src[:src.index("Theorem report_frame")].count("\n")+1
    for tag in CHANGES:
        failure = (d/tag/"failure.log").read_text()
        m = re.search(r'File "./FrameBytes\.v", line (\d+),', failure)
        require(m and int(m[1]) >= start and "Error:" in failure and
                ("Unable to unify" in failure or "Found no subterm" in failure),
                "unexpected failure for "+tag)
        controls[tag] = failure.splitlines()[0]
    receipt = dict(format="fenrir-reporter-frame/1", process=sha(base/"process/process.json"),
                   sources={f:sha(HERE/f) for f in ("FrameBytes.v", "frame.py")},
                   controls=controls, closed=2, coqchk="FrameBytes",
                   scope="byte specification only, Sail refinement open")
    if replay:
        require(receipt == read(HERE/"frame.json"), "changed frame proof")
    write(d/"frame.json", receipt)
    print("Checked the byte frame and rejected all three spill and location changes")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--name", default="frame")
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.name, args.replay)
