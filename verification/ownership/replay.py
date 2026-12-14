"""Reconstruct the ownership candidate and replay in a fresh kernel directory."""
from generate import HERE, observe
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

sys.path.insert(0, str(HERE.parent / "contracts"))
from toolchain import container, require

root = Path(sys.argv[1]).resolve()
data = observe()
for name, value in data.items():
    require((HERE / name).read_text() == value, "changed " + name)
with TemporaryDirectory(dir=root, prefix="ownership-") as tmp:
    work = Path(tmp)
    for src in ("Segment.v", "SegmentBind.v"):
        (work / src).write_bytes((HERE.parent / "add-image" / src).read_bytes())
    (work / "TransferPath.v").write_bytes((HERE / "TransferPath.v").read_bytes())
    bits = data["JoinBits.v"]
    proof = (HERE / "JoinProof.v").read_text()
    (work / "JoinBits.v").write_text(bits)
    (work / "JoinProof.v").write_text(proof)
    (work / "BadBits.v").write_text(bits.replace("andb x2 true", "andb x2 false", 1))
    (work / "BadJoin.v").write_text(proof.replace("Require Import JoinBits.", "Require Import BadBits."))
    (work / "Duplicate.v").write_text(proof.replace("after = (Empty,Full)", "after = (Full,Full)"))
    (work / "Repeat.v").write_text(proof.replace("after = (Empty,Full)", "after = (Full,Empty)"))
    result = container(root, f"""
export PATH=/proof/buri/.tools/rocq/usr/bin:$PATH
export OCAMLFIND_CONF=/proof/buri/.tools/rocq/etc/ocamlfind.conf
export OCAMLPATH=/proof/buri/.tools/rocq/usr/lib/ocaml
export COQLIB=/proof/buri/.tools/rocq/usr/lib/ocaml/coq
cd /proof/{work.name}
coqc -q JoinBits.v
coqc -q JoinProof.v
coqc -q Segment.v
coqc -q SegmentBind.v
coqc -q TransferPath.v
coqchk -silent JoinProof Segment SegmentBind TransferPath
coqc -q BadBits.v
for name in BadJoin Duplicate Repeat; do
    if coqc -q "$name.v" > "$name.log" 2>&1; then exit 1; fi
    echo "Rejected $name"
done
""", "ownership.log", 180)
    require(result.count("Closed under the global context") == 17, "assumption audit")
    for file, theorem in [("BadJoin", "least_upper_bound"), ("Duplicate", "conservation"), ("Repeat", "no_second_move")]:
        error = (work / (file + ".log")).read_text()
        line = next(i for i, s in enumerate(proof.splitlines(), 1) if s.startswith("Theorem " + theorem))
        end = next(i for i, s in enumerate(proof.splitlines(), 1) if i > line and "Qed." in s)
        require(f'File "./{file}.v", line {end},' in error and "Error:" in error, error)
print("Ownership join and transfer replayed, 17 closed theorems, three rejected controls")
