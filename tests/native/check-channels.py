"""Run the P0 channel matrix from the repository root and write one JSON report."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import tempfile

CASES = {
    "channel-isolation": "22",
    "channel-reuse": "#x6b65657021",
    "channel-waiter-isolation": "73",
    "clock-close-full": "7",
    "channel-capacity": "64",
}
TARGETS = ("macos-arm64", "solo5-arm64-spt")


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def command(args, timeout=60, **env):
    return subprocess.run(args, env={**os.environ, **env}, timeout=timeout,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)


def confirm(result):
    if result.returncode:
        raise ValueError(result.stdout[-500:])
    return result.stdout


def check(source, expected, target, memory):
    with tempfile.TemporaryDirectory() as work:
        image = Path(work) / "image"
        build = command(["bin/fenrir", "build", "--target", target, source, "-o", image],
                        240, FENRIR_MEMORY=memory, FENRIR_RC_CHECK="1", FENRIR_NATIVE_BACKEND="shen")
        artifact = re.search(r"artifact sha256 ([a-f0-9]{64})", confirm(build))
        if not artifact:
            raise ValueError("missing artifact hash")
        rows = []
        for value in (["0", "1"] if source.stem == "channel-capacity" else ["0"]):
            proc = command(["sh", "tools/aarch64/run-image.sh", target, work, value])
            if value == "0":
                want = expected
                ok = proc.returncode == 0 and proc.stdout == want + "\n"
            else:
                want = "HeapExhausted at the channel allocation"
                ok = proc.returncode == 1 and proc.stdout == f"trap: HeapExhausted\ntrap at: {source}:5:17\n"
            rows.append(dict(input=value, expected=want, exit=proc.returncode,
                             output=proc.stdout[:500], verdict="PASS" if ok else "FAIL"))
        return dict(artifact=artifact.group(1), image=digest(image), runs=rows,
                    verdict="PASS" if all(r["verdict"] == "PASS" for r in rows) else "FAIL")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--target", choices=TARGETS)
    args = parser.parse_args()
    profile = Path("spec/native/standalone-v1.json")
    jit = Path(os.environ["FENRIR_SHEN_JIT"])
    report = dict(revision=confirm(command(["git", "rev-parse", "HEAD"])).strip(),
                  dirty=bool(confirm(command(["git", "status", "--porcelain", "--untracked-files=no"]))),
                  profile=digest(profile), jit=digest(jit / "bin/shen-jit"),
                  adapter=digest(jit / "lib/shen-process.so"), lock=digest("flake.lock"),
                  node=confirm(command(["node", "-v"])).strip(), cases=[])
    if args.target != "solo5-arm64-spt":
        report["clang"] = confirm(command(["clang", "--version"])).splitlines()[0]
    if args.target != "macos-arm64" and os.uname().sysname == "Darwin":
        tag = os.environ.get("FENRIR_SOLO5_IMAGE", "fenrir-track1-solo5:38e0c348be23-arm64")
        report["solo5"] = confirm(command(["docker", "image", "inspect", "--format", "{{.Id}}", tag])).strip()
    for name, expected in CASES.items():
        source = Path("tests/native") / (name + ".fen")
        hashes = set()
        for target in ([args.target] if args.target else TARGETS):
            for memory in ["rc", "gc"]:
                row = dict(source=str(source), sha256=digest(source), target=target, memory=memory)
                try:
                    row.update(check(source, expected, target, memory))
                    hashes.add(row["artifact"])
                except (ValueError, subprocess.SubprocessError, OSError) as error:
                    row.update(verdict="UNKNOWN", error=str(error)[:500])
                report["cases"].append(row)
                print(name, target, memory, row["verdict"], flush=True)
                args.report.write_text(json.dumps(report, indent=2) + "\n")
        if len(hashes) > 1:
            raise ValueError(f"artifact identity differed across builds for {source}")
    failed = any(c["verdict"] != "PASS" for c in report["cases"])
    report["verdict"] = "INCOMPLETE" if failed else "PASS"
    args.report.write_text(json.dumps(report, indent=2) + "\n")
    return int(failed)


if __name__ == "__main__":
    raise SystemExit(main())
