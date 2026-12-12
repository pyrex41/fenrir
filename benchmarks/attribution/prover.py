"""Diagnostic paired entry timing, separate from the installed scorecard."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import random
import runpy
import shutil
import statistics
import subprocess
import sys
import time

sys.dont_write_bytecode = True
from blocks import instrument, summarize

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PROVER = ROOT / "benchmarks/prover"
sys.path.insert(0, str(PROVER))
from fenrir_driver import workload
from verify import check

SPT = runpy.run_path(str(PROVER/"measure-spt.py"))
SHARED = runpy.run_path(str(ROOT/"benchmarks/solo5-build-inputs.py"))
MODES = ("rc", "gc", "c")
ROUNDS = 5000


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def command(*args, cwd=ROOT, env=None):
    proc = subprocess.run(args, cwd=cwd, env=env, text=True, capture_output=True, timeout=240)
    if proc.returncode:
        raise ValueError(f"{args[0]} failed in {cwd}: {proc.stderr[-1500:]}")
    return proc.stdout


def docker(d, image, *args):
    return command("docker", "run", "--rm", "--network", "none", "--platform", "linux/arm64",
                   "--cpuset-cpus", SHARED["benchmark_cpu"](), "--user", f"{os.getuid()}:{os.getgid()}",
                   "-v", f"{ROOT}:/src:ro", "-v", f"{d}:/work", "-w", "/work",
                   "--entrypoint", "sh", image, "/src/benchmarks/attribution/linux.sh", *args)


def build(d, image, lane, rows):
    d.mkdir()
    corpus = PROVER/"corpus-v1.txt"
    proofs = dict(line.split() for line in (PROVER/"certificates-v1.txt").read_text().splitlines())
    source, cases, units = workload(PROVER, corpus, proofs, rows, lane, mutation_preflight=True)
    (d/"benchmark.fen").write_text(source)
    (d/"corpus.h").write_text(SPT["c_table"](corpus, rows, lane))
    shutil.copyfile(PROVER/"reference.c", d/"reference.c")
    env = dict(os.environ, FENRIR_NATIVE_BUILD="1", FENRIR_NATIVE_BACKEND="shen", FENRIR_REGION="ordinary")
    command("sh", ROOT/"frontend/fenrir.sh", "emit", "benchmark.fen", "artifact", cwd=d, env=env)
    artifact = json.loads((d/"artifact").read_bytes())
    names = {f["id"]: f["name"] for f in artifact["functions"]}
    emission = {}
    objdump = command("xcrun", "--find", "llvm-objdump").strip()
    runtime = ROOT/"runtime/native"
    for mode in MODES:
        if mode != "c":
            for target, name in [("macos-arm64", mode+".darwin.s"), ("solo5-arm64-spt", mode+".s")]:
                start = time.monotonic_ns()
                command("sh", ROOT/"tools/aarch64/native-image.sh", target, "artifact", name, cwd=d,
                        env=dict(env, FENRIR_MEMORY=mode))
                emission[name] = time.monotonic_ns() - start
        src = "reference.c" if mode == "c" else mode+".darwin.s"
        flags = ["-DFEN_MEM_RC"] if mode == "rc" else []
        command("clang", "-arch", "arm64", "-O2", *flags, HERE/"timed.c", src,
                runtime/"heap.c", runtime/"managed.c", "-o", mode+".mac", cwd=d)
        (d/(mode+".mac.dis")).write_text(command(objdump, "-d", mode+".mac", cwd=d))
    size = docker(d, image, "build")
    tables = {}
    for mode in MODES:
        asm, tables[mode] = instrument((d/(mode+".s")).read_text(), names)
        (d/(mode+".count.s")).write_text(asm)
    docker(d, image, "count", *(str(len(tables[m])) for m in MODES))
    counts = {}
    for mode, table in tables.items():
        result, *hits = (d/(mode+".hits")).read_text().splitlines()
        if int(result.split()[0]) != cases:
            raise ValueError("wrong counted output")
        counts[mode] = summarize(table, list(map(int, hits)))
    return dict(cases=cases, units=units, size=size, emission_ns=emission, counts=counts,
                files={p.name: [sha(p), p.stat().st_size] for p in sorted(d.iterdir()) if p.is_file()})


def interval(values):
    rng = random.Random(1147)
    boot = sorted(statistics.median(rng.choices(values, k=len(values))) for _ in range(10000))
    return [statistics.median(values), boot[249], boot[9749]]


def measure(d, image, lane, cases, env):
    # Each ordering occurs twice after warmup. Test all mutated certificates first.
    from itertools import permutations
    orders = [MODES, *list(permutations(MODES))*2]
    commands = [(m, 0 if lane == "check" else 1) for m in MODES] + [(m, ROUNDS) for order in orders for m in order]
    wall_ns = []
    if env == "mac":
        lines = []
        for name, n in commands:
            start = time.monotonic_ns()
            lines.append(command(d/(name+".mac"), str(n)))
            wall_ns.append(time.monotonic_ns()-start)
    else:
        lines = docker(d, image, "run", env, *(str(arg) for cmd in commands for arg in cmd)).splitlines()
    data = []
    for (name, n), line in zip(commands, lines, strict=True):
        count, elapsed = map(int, line.split())
        expected = cases*3 if lane == "check" and n == 0 else cases*n
        if count != expected or elapsed <= 0:
            raise ValueError((lane, env, name, n, line))
        data.append(dict(name=name, rounds=n, result=count, ns=elapsed))
    pairs = [{r["name"]:r["ns"] for r in data[i:i+3]} for i in range(6, len(data), 3)]
    return dict(observations=data, wall_ns=wall_ns,
                median_ns={m:statistics.median(p[m] for p in pairs) for m in MODES},
                ratios={m:interval([p[m]/p["c"] for p in pairs]) for m in MODES[:2]})


def sources():
    paths = [*HERE.glob("*.py"), HERE/"linux.sh", HERE/"timed.c",
             ROOT/"tools/aarch64/link-spt.sh", ROOT/"benchmarks/solo5-build-inputs.py",
             *(PROVER/p for p in ("reference.c","reference.rs","verify.py","fenrir_driver.py",
                                   "formula.fen","search.fen","certificate.fen","measure-spt.py",
                                   "timed-spt.c","corpus-v1.txt","certificates-v1.txt"))]
    return {**SHARED["shared_inputs"](), **{str(p.relative_to(ROOT)):sha(p) for p in paths}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(parents=True)
    tag = os.environ.get("FENRIR_SOLO5_IMAGE","fenrir-track1-solo5:38e0c348be23-arm64")
    image = command("docker","image","inspect","--format","{{.Id}}",tag).strip()
    report = dict(image=image, cpu=SHARED["benchmark_cpu"](), sources=sources(),
                  host=platform.platform(), clang=command("clang","--version").splitlines()[0],
                  jit=sha(Path(os.environ["FENRIR_SHEN_JIT"])/"bin/shen-jit"), builds={}, measurements={})
    command("rustc","-O","-C","overflow-checks=yes",PROVER/"reference.rs","-o",out/"oracle")
    corpus = PROVER/"corpus-v1.txt"
    rows = command(out/"oracle",corpus)
    check(corpus.read_text().splitlines(),rows.splitlines())
    (out/"expected.rows").write_text(rows)
    report["rows"] = sha(out/"expected.rows")
    for lane in ("search","check"):
        build_info = build(out/lane, image, lane, rows)
        report["builds"][lane] = build_info
        print(lane, {m:c["instructions"] for m,c in build_info["counts"].items()}, flush=True)
    for lane, info in report["builds"].items():
        for env in ("mac","linux","spt"):
            result = measure(out/lane, image, lane, info["cases"], env)
            report["measurements"][lane+"/"+env] = result
            print(lane, env, result["median_ns"], result["ratios"], flush=True)
        for name, (digest, size) in info["files"].items():
            if sha(out/lane/name) != digest:
                raise ValueError(f"{name} changed")
    if sources() != report["sources"]:
        raise ValueError("sources changed")
    (out/"report.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")


if __name__ == "__main__":
    main()
