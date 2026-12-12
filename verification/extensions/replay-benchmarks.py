"""Replay recorded scorecards. No native execution or new timing samples."""
import gzip
import io
import json
from pathlib import Path
import subprocess
import sys
import tarfile
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
TARGETS = ("macos-arm64", "solo5-arm64-spt")


def unpack(src, dest, names):
    remaining = set(names)
    limit = 16 << 20
    with gzip.open(src, "rb") as f:
        data = f.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"oversized evidence {src}")
    with tarfile.open(fileobj=io.BytesIO(data), mode="r:") as tar:
        for item in tar:
            if item.name not in remaining or not item.isfile() or not 0 < item.size <= limit:
                raise ValueError(f"unexpected member {item.name}")
            remaining.remove(item.name)
            path = dest / item.name
            path.parent.mkdir(parents=True, exist_ok=True)
            with path.open("xb") as f:
                f.write(tar.extractfile(item).read())
    if remaining:
        raise ValueError(f"missing files {remaining}")


def score(target, work):
    src = HERE / "kernels" / target
    names = ["prover/report.json", "router/report.json", "stream/report.json"]
    unpack(src / "reports.tar.gz", work, names)
    result = subprocess.check_output(
        [sys.executable, ROOT / "benchmarks/kernel-scorecard.py", *names], cwd=work, timeout=120)
    got = json.loads(result)
    if got["target"] != target or got != json.loads((src / "score.json").read_bytes()):
        raise ValueError(f"scorecard mismatch on {target}")
    print(target, got["kernel_verdict"], got["elapsed_ratio_geomean"], flush=True)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as temp:
        for target in TARGETS:
            score(target, Path(temp) / target)
