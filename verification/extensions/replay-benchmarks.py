"""Replay recorded scorecards. No native execution or new timing samples."""
import argparse
import gzip
import io
import json
import os
from pathlib import Path
import random
import runpy
import shutil
import statistics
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
    # Use the source schema that produced the archived reports. The
    # scorecard implementation and all its acceptance criteria are current.
    scorer = work / "scorer/kernel-scorecard.py"
    scorer.parent.mkdir()
    for name in ("prover", "http", "framed-log"):
        (scorer.parent / name).symlink_to(ROOT / "benchmarks" / name)
    shutil.copyfile(ROOT / "benchmarks/kernel-scorecard.py", scorer)
    shutil.copyfile(HERE / "legacy/benchmarks/solo5-build-inputs.py", scorer.parent / "solo5-build-inputs.py")
    result = subprocess.check_output(
        [sys.executable, scorer, *names], cwd=work, timeout=120)
    got = json.loads(result)
    if got["target"] != target or got != json.loads((src / "score.json").read_bytes()):
        raise ValueError(f"scorecard mismatch on {target}")
    print(target, got["kernel_verdict"], got["elapsed_ratio_geomean"], flush=True)


def ratios(row):
    pairs = [row["warmup"], *row["samples"]]
    if len(pairs) != 25:
        raise ValueError("expected warmup and 24 samples")
    results = []
    for i, pair in enumerate(pairs):
        names = ["ordinary", "selected"]
        if i % 2:
            names.reverse()
        times = pair["ns"]
        if (pair["order"] != names or set(times) != set(names)
                or not all(type(t) is int and t > 0 for t in times.values())):
            raise ValueError("bad order or sample")
        if i:
            results.append(times["selected"] / times["ordinary"])
    rng = random.Random(1147)
    draws = sorted(statistics.median(rng.choices(results, k=24)) for _ in range(10000))
    if row["median"] != statistics.median(results) or row["bootstrap95"] != [draws[249], draws[9749]]:
        raise ValueError("wrong interval or median")


def sums(work):
    src = HERE / "sum"
    bench = ROOT / "benchmarks/optimization/sum"
    # Reconstruct the exact input set for this historical measurement.
    # Verify the archived registry, dispatchers and emitter inputs along
    # with the remaining live files against the original stamp.
    snapshot = work.parent / "sum-source"
    shutil.copytree(HERE / "legacy", snapshot)
    registry = runpy.run_path(str(snapshot / "benchmarks/solo5-build-inputs.py"))
    for name in [*registry["SHEN_PATHS"], "benchmarks/application-memory.sh"]:
        dest = snapshot / name
        if not dest.exists():
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.symlink_to(ROOT / name)
    (snapshot / "benchmarks/framed-log").symlink_to(ROOT / "benchmarks/framed-log")
    archived = snapshot / "benchmarks/optimization/sum"
    shutil.copytree(bench, archived)
    api = runpy.run_path(str(archived / "run.py"))
    sha = api["sha"]
    checks = json.loads((src / "checks.json").read_bytes())
    stamp = checks["stamp"]
    times = json.loads((src / "times.json").read_bytes())
    if (times["sha256"] != sha(src / "checks.json") or stamp["sources"] != api["inputs"]()
            or stamp["jit"] != sha(api["JIT"] / "bin/shen-jit")):
        raise ValueError("changed benchmark inputs")
    files = ("artifact.json", "proposal.json", "ordinary.s", "selected.s", "decision.json")
    keys = {f"{t}/{m}" for t in TARGETS for m in ("rc", "gc")}
    if keys != set(checks["checks"]) or keys != set(times["samples"]):
        raise ValueError("configuration mismatch")
    unpack(src / "bundles.tar.gz", work, [f"{k}/{n}" for k in keys for n in files])
    for key in sorted(keys):
        d = work / key
        target, memory = key.split("/")
        sample = times["samples"][key]
        hashes = checks["checks"][key]["files"]
        if set(sample) != {"mixed", "wide"}:
            raise ValueError("missing workload")
        for profile, row in sample.items():
            ratios(row)
            api["workload"](d, profile)
        for path in d.iterdir():
            if sha(path) != hashes[path.name]:
                raise ValueError(f"content mismatch for {path}")
        decision = json.loads((d / "decision.json").read_bytes())
        if [decision[k] for k in ("target", "memory", "mode", "verdict")] != [
                target, memory, "required", "checked"]:
            raise ValueError("unexpected decision")
        env = dict(os.environ, FENRIR_MEMORY=memory, FENRIR_SCAN="ordinary", FENRIR_REUSE="legacy",
                   FENRIR_NATIVE_BUILD="1", FENRIR_NATIVE_BACKEND="shen", FENRIR_REQUIRE_SHEN_TYPING="1",
                   FENRIR_RC_CHECK="0")
        run = api["command"]
        run("sh", ROOT / "frontend/fenrir.sh", "emit", "stream.fen", d / "fresh.json",
            cwd=api["STREAM"], env=env)
        # The archived runner defaults to the snapshot directory. Exercise
        # the current compiler and compare its output with the original bytes.
        run("sh", "harness/emit-arm64.sh", target, d / "fresh.json", d / "fresh.s",
            "--application", json.dumps(api["EXPORTS"]), cwd=ROOT, env=env)
        if sha(d / "fresh.json") != hashes["artifact.json"] or sha(d / "fresh.s") != hashes["ordinary.s"]:
            raise ValueError(f"ordinary lowering changed on {key}")
        run("node", bench / "check.mjs", "replay", d)
        print(key, "checked byte sum and both paired intervals", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sums", action="store_true", help="also regenerate ordinary ARM64 with locked Shen")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        for target in TARGETS:
            score(target, Path(temp) / target)
        if args.sums:
            sums(Path(temp) / "sum")
