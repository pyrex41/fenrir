"""Replay the development evidence from this checkout under the locked JIT."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import runpy
import subprocess
from tempfile import TemporaryDirectory
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]


def retained(folder=HERE):
    """Detect stale local captures before launching the expensive rebuild."""
    def digest(path):
        return hashlib.sha256(path.read_bytes()).hexdigest()

    def verify(base, manifest):
        for name, expected in manifest.items():
            item = (base/name).resolve()
            if not item.is_relative_to(base) or digest(item) != expected:
                raise ValueError(f"changed input or output in {item}")

    carry = folder/"carry/report.json"
    signed = folder/"checked-add/checked-add.json"
    sides = folder/"preservation/sides.json"
    a, b, c = (json.loads(p.read_bytes()) for p in (carry, signed, sides))
    if b["baseReport"] != digest(carry) or c["base"] != digest(signed):
        raise ValueError("unmatched arithmetic reports")
    for report, path, source in [(a, carry, ROOT), (b, signed, ROOT/"verification/decimal"),
                                 (c, sides, ROOT)]:
        verify(path.parent, report["outputs"])
        verify(source, report["sources"])
    return a["jit"]


def preflight():
    jit = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
    for name, expected in retained().items():
        item = (jit/name).resolve()
        if not item.is_relative_to(jit) or hashlib.sha256(item.read_bytes()).hexdigest() != expected:
            raise ValueError(f"changed JIT input in {item}")


def recovery():
    """Revalidate both retained service histories at their new locations."""
    api = runpy.run_path(str(ROOT/"benchmarks/durable/compare-recovery.py"))
    installed = HERE/"refresh/installed"
    summary = json.loads((installed/"summary.json").read_bytes())
    observed = []
    for target in ("mac", "spt"):
        entry = summary["recovery"][target]
        history = installed/(target+"-history.json")
        timings = installed/(target+"-timings.json")
        for path, key in [(history, "history_sha256"), (timings, "timings_sha256")]:
            if hashlib.sha256(path.read_bytes()).hexdigest() != entry[key]:
                raise ValueError(f"changed service evidence in {path}")
        sample = json.loads(timings.read_bytes())
        if sample != entry["timings"]:
            raise ValueError("inconsistent timing report")
        api["check_recovery_timings"](sample, json.loads(history.read_bytes()))
        case = api["history_summary"](history)
        if case["worker_implementation"] != "fenrir-native-"+target:
            raise ValueError("unexpected worker implementation")
        with TemporaryDirectory() as work:
            subprocess.run(["sh", "harness/run-service-history.sh", history, work],
                           check=True, timeout=120, cwd=ROOT, stdout=subprocess.DEVNULL)
            verdict = json.loads((Path(work)/"verdicts.jsonl").read_bytes())
            api["require_accepted_history"](verdict, history, case)
            if verdict != dict(entry["verdict"], history=str(history)):
                raise ValueError("changed recovery verdict")
        observed.append(case["events_sha256"])
    if observed[0] != observed[1]:
        raise ValueError("service event streams differ")


def main():
    p = argparse.ArgumentParser(description=__doc__)
    mode = p.add_mutually_exclusive_group(required=True)
    mode.add_argument("--checks-only", action="store_true", help="omit the Rocq rebuild")
    mode.add_argument("--proofs", type=Path, help="also rebuild in this new directory")
    p.add_argument("--kernel", type=Path)
    p.add_argument("--buri", type=Path, default=ROOT.parent/"buri")
    p.add_argument("--debs", type=Path, help="cache of pinned Rocq packages")
    p.add_argument("--fetch", action="store_true")
    p.add_argument("--fenrir", type=Path, default=ROOT/"bin/fenrir")
    args = p.parse_args()
    if args.proofs and (not args.kernel or not (args.debs or args.fetch)):
        p.error("--proofs needs --kernel and either --debs or --fetch")
    if not Path(os.environ.get("FENRIR_SHEN_JIT", "")).is_absolute():
        p.error("provide the absolute FENRIR_SHEN_JIT path")
    cli = args.fenrir.resolve()

    def run(*command, timeout=600, expected=None):
        print("Running", *command, flush=True)
        result = subprocess.run(command, cwd=ROOT, timeout=timeout, check=True,
                                stdout=subprocess.PIPE if expected else None)
        if expected and result.stdout != expected.read_bytes():
            raise ValueError(f"evidence changed in {expected}")

    run(cli, "explain", "--replay", "verification/shen-roadmap/cancellation.json")
    for query in ("breakfast", "cancel", "temperature"):
        run(cli, "synthesize", f"examples/synthesis/{query}.json",
            "--replay", HERE/"synthesis"/query)
    for policy, receipt in (("fill", "bakery"), ("slack", "slack")):
        run(cli, "protocol", f"examples/protocols/{policy}.json", "examples/protocols/bakery.fen",
            "--replay", HERE/"protocol"/(receipt+".json"))
    for impl in ("list", "banked"):
        for client in ("laws", "dispatcher", "prover"):
            run(cli, "elaborate", "examples/modules/queue.fni", f"examples/modules/{impl}.fnm",
                f"examples/modules/{client}.fen", "--replay", HERE/"modules"/f"{impl}-{client}")
    run(sys.executable, "tests/optimization/replay-scans.py", timeout=1800)
    for target in ("macos-arm64", "solo5-arm64-spt"):
        for case in ("updated", "bump"):
            run(cli, "verify-reuse", HERE/"reuse"/target/case)
    run(sys.executable, "verification/maude/check-wait.py", expected=HERE/"refresh/wait.json")
    recovery()
    print("PASS development checks including recovery histories and bounded retry graphs. No native images executed.")
    if not args.proofs:
        print("Rocq rebuild omitted by --checks-only")
        return

    preflight()
    out = args.proofs.resolve()
    cache = ["--debs", args.debs.resolve()] if args.debs else []
    if args.fetch:
        cache.append("--fetch")
    run(cli, "prove-add", "--buri", args.buri.resolve(), "--kernel", args.kernel.resolve(),
        *cache, "-o", out, "--replay", HERE/"checked-add", timeout=10800)
    run(cli, "prove-sides", "--from", out, "-o", out/"paths",
        "--replay", HERE/"preservation", timeout=1500)
    preflight()
    print("PASS captured checked addition, carry lowering and local preservation results")


if __name__ == "__main__":
    try:
        main()
    except subprocess.TimeoutExpired as e:
        print(f"UNKNOWN after timeout in {e.cmd}", file=sys.stderr)
        sys.exit(4)
    except subprocess.CalledProcessError as e:
        sys.exit(e.returncode)
