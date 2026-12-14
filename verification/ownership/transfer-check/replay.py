"""Bind actual checker observations to TransferPath proofs in a fresh directory."""
import itertools
import json
import os
from pathlib import Path
import shutil
import subprocess
from tempfile import TemporaryDirectory


HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
STATES = {"empty": "Empty", "full": "Full", "either": "Either", "untracked": "Untracked"}


def directions(bound):
    return [seq for length in range(bound + 1) for seq in itertools.product((False, True), repeat=length)]


def cases():
    for full in itertools.product((False, True), repeat=2):
        for suffix in directions(3):
            yield full, (), (), suffix
    for first in (False, True):
        full = (first, not first)
        prefixes = [(), (first,), (first, not first)]
        for left, right, suffix in itertools.product(prefixes, prefixes, directions(2)):
            if left or right:
                yield full, left, right, suffix


def transfer(sequence, omit_clear=False):
    lines = []
    for forward in sequence:
        source, destination = (0, 8) if forward else (8, 0)
        lines.append(f"ldr x0, [x19, #{source}]")
        if not omit_clear:
            lines.append(f"str xzr, [x19, #{source}]")
        lines.append(f"str x0, [x19, #{destination}]")
    return lines


def query(index, case, omit_clear=False):
    full, left, right, suffix = case
    if left or right:
        body = ["cbz x1, Lright", *transfer(left), "b Ljoin", "Lright:", *transfer(right)]
    else:
        body = []
    body.append("Ljoin:")
    join = len(body)
    body.extend(transfer(suffix, omit_clear))
    body.append("brk #0")
    slots = " ".join(f'["Tuple" {i}]' for i, occupied in enumerate(full) if occupied)
    instructions = " ".join(json.dumps(line) for line in body)
    return f"(transfer.observe {index} [{instructions}] [{slots}] {join} {len(body)})\n"


def tool_run(command, work):
    return subprocess.run(command, cwd=work, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.STDOUT, timeout=30)


def collect(work, inputs, negative):
    jit = Path(os.environ["SHEN_JIT"]).resolve()
    backend = ROOT / "backends/arm64"
    script = work / "probe.shen"
    setup = f'''(module.set-path [{json.dumps(str(jit.parent.parent / "lib") + "/")}])
(module.use [json])
'''
    setup += "".join(f"(load {json.dumps(str(backend / name))})\n"
                     for name in ("scalar.shen", "managed.shen", "ownership.shen"))
    setup += '''(define transfer.observe
  I Body Full Join End ->
    (let Messages (own.check-body Body Full [] 2 0)
         State (value own.*states*)
         Joined (<-vector State Join)
         Final (<-vector State End)
      (output "ROW ~A ~A ~A ~A ~A ~A ~%" I (length Messages)
        (hd Joined) (hd (tl Joined)) (hd Final) (hd (tl Final)))))
'''
    script.write_text(setup + "".join(query(i, case) for i, case in enumerate(inputs))
                      + query(len(inputs), negative, omit_clear=True), encoding="utf8")
    output = tool_run([jit, "script", script], work)
    rows = [line.split()[1:] for line in output.stdout.splitlines() if line.startswith("ROW ")]
    if output.returncode or len(rows) != len(inputs) + 1:
        raise RuntimeError(f"Shen probe did not report every case\n{output.stdout[-4000:]}")
    for i, row in enumerate(rows):
        if len(row) != 6 or row[0] != str(i) or not row[1].isdigit() or not all(s in STATES for s in row[2:]):
            raise RuntimeError(f"malformed Shen observation {row}")
    return rows[:-1], rows[-1]


def rocq_list(sequence):
    result = "nil"
    for direction in reversed(sequence):
        result = f"(cons {str(direction).lower()} {result})"
    return result


def rocq_pair(states):
    return "(" + ", ".join(STATES[s] for s in states) + ")"


def theorem(name, case, row):
    full, *paths = case
    initial = rocq_pair("full" if occupied else "empty" for occupied in full)
    arguments = " ".join(map(rocq_list, paths))
    final = f"Some {rocq_pair(row[4:6])}" if row[1] == "0" else "None"
    expected = f"Some ({rocq_pair(row[2:4])}, {final})"
    return f"Example {name} : observe {initial} {arguments} = {expected}.\nProof. reflexivity. Qed.\n"


def main():
    inputs = list(cases())
    negative = ((True, False), (), (), (True,))
    rocq = os.environ.get("ROCQ", "rocq")
    with TemporaryDirectory(prefix="fenrir-transfer-") as tmp:
        work = Path(tmp)
        sources = [*(HERE.parent / f"{f}.v" for f in ("JoinBits", "JoinProof")),
                   *(ROOT / "verification/add-image" / f"{f}.v" for f in ("Segment", "SegmentBind")),
                   HERE.parent / "TransferPath.v", HERE / "Model.v"]
        rows, bad = collect(work, inputs, negative)
        if bad[1:] != ["0", "full", "empty", "full", "full"]:
            raise RuntimeError(f"missing-clear control did not exhibit duplication: {bad}")
        for source in sources:
            shutil.copyfile(source, work / source.name)
        header = "Require Import JoinProof Model.\n"
        observations = [theorem(f"row_{i}", case, row) for i, (case, row) in enumerate(zip(inputs, rows))]
        (work / "Observed.v").write_text(header + "".join(observations), encoding="utf8")
        (work / "Negative.v").write_text(header + theorem("missing_clear", negative, bad), encoding="utf8")
        for name in [*(p.name for p in sources), "Observed.v"]:
            result = tool_run([rocq, "compile", "-q", name], work)
            if result.returncode:
                raise RuntimeError(f"Rocq failed for {name}\n{result.stdout}")
            if name == "Model.v" and result.stdout.count("Closed under the global context") != 2:
                raise RuntimeError(f"Rocq model assumption audit failed\n{result.stdout}")
        result = tool_run([rocq, "check", "-silent", "Observed"], work)
        if result.returncode:
            raise RuntimeError(f"Rocq kernel replay failed\n{result.stdout}")
        result = tool_run([rocq, "compile", "-q", "Negative.v"], work)
        if result.returncode == 0 or 'File "./Negative.v", line 3,' not in result.stdout or "Unable to unify" not in result.stdout:
            raise RuntimeError(f"Rocq did not reject the observed duplication\n{result.stdout}")
    admitted = sum(row[1] == "0" for row in rows)
    print(f"Rocq checked {len(rows)} live checker observations ({admitted} accepted, {len(rows) - admitted} rejected)")
    print("Rocq rejected omitted source clear: checker accepted with both slots full")


if __name__ == "__main__":
    main()
