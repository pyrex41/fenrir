"""Isolated reduction experiment. Prepare all four configurations before timing."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import random
import runpy
import statistics
import subprocess
import sys
import time

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
STREAM = ROOT/"benchmarks/framed-log"
JIT = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()
MAC, SPT = "macos-arm64", "solo5-arm64-spt"
SHARED = runpy.run_path(str(ROOT/"benchmarks/solo5-build-inputs.py"))
WORK = runpy.run_path(str(STREAM/"measure.py"))
PROFILES = ("mixed", "wide")
MODES = ("ordinary", "selected")
EXPORTS = [[name,"stream_"+name.replace("-","_")] for name in (
    "feed","finish","invalid-offset","final-offset","summary-keys","next-line",
    "line-bytes","remaining-keys","rejection-line")] + [["sum-range","span_under_test"]]


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def inputs():
    names = [*HERE.glob("*.py"), *HERE.glob("*.shen"), *HERE.glob("*.mjs"), HERE/"probe.c",
             HERE/"link.sh", ROOT/"benchmarks/application-memory.sh",
             *(STREAM/n for n in ("processor.fen","stream.fen","stream-main.c","stream-spt.c",
                                  "stream-darwin.c","stream-io.h","check.py","check-spt.py","measure.py"))]
    return {**SHARED["shared_inputs"](),**{str(p.relative_to(ROOT)):sha(p) for p in names}}


def command(*args, cwd=ROOT, env=None, data=b"", expected=0):
    p = subprocess.run(args, cwd=cwd, env=env, input=data, capture_output=True, timeout=240)
    if p.returncode != expected:
        raise ValueError(f"{args[0]} exit {p.returncode} at {cwd}: {p.stderr[-900:]!r}")
    return p.stdout


def workload(d, profile):
    path = d/(profile+".input")
    if profile == "mixed":
        expected = WORK["write_workload"](path, "mixed")
    elif profile == "wide":
        # 256 frames of 4096 bytes, retaining the mixed stream's 64 keys.
        payload = bytes(range(256))*15 + bytes(range(253))
        path.write_bytes(b"".join(b"\x0f\xfe"+bytes([(37*i)%64])+payload for i in range(256)))
        expected = "".join(f"{i} 4 {4*len(payload)} {4*sum(payload)}\n" for i in range(64)).encode()
    else:
        raise ValueError(profile)
    if path.stat().st_size != 1048576:
        raise ValueError("changed workload size")
    (d/(profile+".expected")).write_bytes(expected)


def guest(d, image, names, timed, profile="mixed"):
    mode = "t1048576" if timed else "0"
    return command("docker","run","--rm","--network","none","--platform","linux/arm64",
        "--cpuset-cpus",SHARED["benchmark_cpu"](),"-v",f"{d}:/bench:ro","--entrypoint","sh",image,
        "-ec",'''cp "/bench/$1.input" /tmp/input
shift
mode=$1; shift
for name do
  /opt/solo5-install/bin/solo5-spt --block:input=/tmp/input "/bench/$name" --solo5:quiet "$mode"
done''',"sh",profile,mode,*names)


def prepare(d,target,layout,image):
    d.mkdir(parents=True)
    env = dict(os.environ,FENRIR_MEMORY=layout,FENRIR_NATIVE_BUILD="1",
               FENRIR_NATIVE_BACKEND="shen",FENRIR_REQUIRE_SHEN_TYPING="1",
               FENRIR_SCAN="ordinary",FENRIR_REUSE="legacy",FENRIR_RC_CHECK="0")
    artifact = d/"artifact.json"
    command("sh", ROOT/"frontend/fenrir.sh","emit","stream.fen",artifact,cwd=STREAM,env=env)
    command("sh","harness/emit-arm64.sh",target,artifact,d/"ordinary.s","--application",
            json.dumps(EXPORTS),env=env)
    clock = time.monotonic_ns()
    command(JIT/"bin/shen-jit","script",HERE/"propose.shen",JIT/"lib",artifact,layout,d/"proposal.json")
    proposal_ns = time.monotonic_ns()-clock
    clock = time.monotonic_ns()
    command("node",HERE/"check.mjs","select",d,target,layout,"required")
    selection_ns = time.monotonic_ns()-clock
    command("node",HERE/"check.mjs","replay",d)
    command("sh",HERE/"link.sh",d,target,image,env=env)
    for profile in PROFILES:
        workload(d,profile)
    for name in MODES:
        probe = name+"-probe"
        result = command(d/probe) if target==MAC else guest(d,image,[probe],False)
        if result != b"PASS\n":
            raise ValueError(f"bad boundary probe {result!r}")
        check = "check.py" if target==MAC else "check-spt.py"
        run = command(sys.executable,STREAM/check,d/(name+"-stream-main"),env=env)
        print(target,layout,name,run.decode().strip(),flush=True)
    files = ["artifact.json","ordinary.s","proposal.json","selected.s","decision.json",
             *(n+ext for n in PROFILES for ext in (".input",".expected")),
             *(n+"-"+suffix for n in MODES for suffix in ("probe","stream-main"))]
    return dict(files={n:sha(d/n) for n in files},proposal_ns=proposal_ns,selection_ns=selection_ns)


def measure(d,target,image,expected_hashes,profile):
    def verify():
        if expected_hashes != {name:sha(d/name) for name in expected_hashes}:
            raise ValueError("changed build or workload")
    verify()
    data = (d/(profile+".input")).read_bytes()
    expected = (d/(profile+".expected")).read_bytes()
    orders = [MODES if i%2==0 else MODES[::-1] for i in range(25)]
    rows = []
    if target==SPT:
        names = [name+"-stream-main" for pair in orders for name in pair]
        lines = iter(guest(d,image,names,True,profile).splitlines(keepends=True))
        for pair in orders:
            times = {}
            for name in pair:
                for line in expected.splitlines(keepends=True):
                    if next(lines) != line:
                        raise ValueError("wrong stream output")
                key, value = next(lines).split()
                if key!=b"elapsed_ns" or int(value)<=0:
                    raise ValueError("wrong guest measurement")
                times[name] = int(value)
            rows.append(dict(order=pair,ns=times))
        if next(lines,None) is not None:
            raise ValueError("unexpected measurement output")
    else:
        for pair in orders:
            times = {}
            for name in pair:
                start = time.monotonic_ns()
                actual = command(d/(name+"-stream-main"),data=data)
                times[name] = time.monotonic_ns()-start
                if actual != expected:
                    raise ValueError("wrong stream output")
            rows.append(dict(order=pair,ns=times))
    verify()
    ratios = [r["ns"]["selected"]/r["ns"]["ordinary"] for r in rows[1:]]
    rng = random.Random(1147)
    boot = sorted(statistics.median(rng.choices(ratios,k=24)) for _ in range(10000))
    return dict(warmup=rows[0],samples=rows[1:],median=statistics.median(ratios),
                bootstrap95=[boot[249],boot[9749]])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stage", choices=("prepare","time"))
    parser.add_argument("out",type=Path)
    args = parser.parse_args()
    out = args.out.resolve()
    tag = os.getenv("FENRIR_SOLO5_IMAGE","fenrir-track1-solo5:38e0c348be23-arm64")
    image = command("docker","image","inspect","--format","{{.Id}}",tag).decode().strip()
    stamp = dict(image=image,cpu=SHARED["benchmark_cpu"](),host=platform.platform(),
                 jit=sha(JIT/"bin/shen-jit"),sources=inputs())
    if args.stage=="prepare":
        out.mkdir(parents=True)
        checks = {}
    else:
        report = json.loads((out/"checks.json").read_bytes())
        if report["stamp"]!=stamp:
            raise ValueError("changed environment")
        checks = report["checks"]
        samples = {}
    for target in [MAC,SPT]:
        for layout in ["rc","gc"]:
            key = target+"/"+layout
            if args.stage=="prepare":
                checks[key]=prepare(out/key,target,layout,image)
            else:
                samples[key]={}
                for profile in PROFILES:
                    row=measure(out/key,target,image,checks[key]["files"],profile)
                    samples[key][profile]=row
                    print(key,profile,row["median"],row["bootstrap95"],flush=True)
    if inputs()!=stamp["sources"]:
        raise ValueError("changed sources")
    if args.stage=="prepare":
        name, result = "checks.json", dict(checks=checks,stamp=stamp)
    else:
        name, result = "times.json", dict(sha256=sha(out/"checks.json"),samples=samples)
    with (out/name).open("x") as f:
        json.dump(result,f,indent=2,sort_keys=True)
        f.write("\n")


if __name__=="__main__":
    main()
