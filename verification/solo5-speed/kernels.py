"""Preserve installed kernel reports and replay every campaign with the live scorecard."""
import argparse
import hashlib
import io
import json
from pathlib import Path
import runpy
import shutil
import subprocess
import sys
import tarfile
import tempfile

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
BENCH=ROOT/"benchmarks"
API=runpy.run_path(str(HERE.parent/"extensions/replay-benchmarks.py"))
NAMES=["prover/report.json","router/report.json","stream/report.json"]


def archive(source,rev,run):
    package=(source/"package").read_text().strip()
    if not package.startswith("/nix/store/") or not Path(package).is_dir():
        raise ValueError("expected an installed package")
    revision=subprocess.check_output(["git","rev-parse","--verify","--end-of-options",rev+"^{commit}"],cwd=ROOT,text=True).strip()
    registry="solo5-build-inputs.py"
    installed=Path(package)/"libexec/fenrir"
    paths=runpy.run_path(str(installed/"benchmarks"/registry))["SHEN_PATHS"]
    hashes={}
    for path in paths+["benchmarks/"+name for name in (registry,"kernel-scorecard.py","run-kernels.py")]:
        expected=subprocess.check_output(["git","show",revision+":"+path],cwd=ROOT)
        if path in paths:
            hashes[path]=hashlib.sha256(expected).hexdigest()
        if (installed/path).read_bytes()!=expected or (source/"src"/path).read_bytes()!=expected:
            raise ValueError("installed driver mismatch "+path)
    for target in API["TARGETS"]:
        for name in NAMES:
            if json.loads((source/target/name).read_bytes())["shared_build_inputs"]!=hashes:
                raise ValueError("unmatched compiler sources "+target+"/"+name)
    if run < 1:
        raise ValueError("expected a positive run number")
    dest=HERE/"kernels"/(revision[:7]+(f"-{run}" if run>1 else ""))
    if run>1:
        previous=dest.parent/(revision[:7]+(f"-{run-1}" if run>2 else ""))
        if json.loads((previous/"build.json").read_bytes())!=dict(revision=revision,package=package):
            raise ValueError("a repeat requires the same package")
    dest.mkdir(parents=True)
    (dest/"build.json").write_text(json.dumps(dict(revision=revision,package=package),indent=2)+"\n")
    shutil.copyfile(installed/"benchmarks"/registry,dest/registry)
    for target in API["TARGETS"]:
        d=dest/target
        d.mkdir()
        with tarfile.open(d/"reports.tar.gz","x:gz") as tar:
            for name in NAMES:
                buf=(source/target/name).read_bytes()
                info=tarfile.TarInfo(name)
                info.size=len(buf)
                tar.addfile(info,io.BytesIO(buf))
        shutil.copyfile(source/target/"score.json",d/"score.json")


def replay(d,target,work):
    API["unpack"](d/target/"reports.tar.gz",work,NAMES)
    scorer=work/"scorer/kernel-scorecard.py"
    scorer.parent.mkdir()
    for name in ("prover","http","framed-log"):
        (scorer.parent/name).symlink_to(BENCH/name)
    shutil.copyfile(BENCH/scorer.name,scorer)
    shutil.copyfile(d/"solo5-build-inputs.py",scorer.parent/"solo5-build-inputs.py")
    score=json.loads(subprocess.check_output([sys.executable,scorer,*NAMES],cwd=work,timeout=120))
    if score["target"]!=target or score!=json.loads((d/target/"score.json").read_bytes()):
        raise ValueError("different score for "+str(d/target))
    print(d.name,target,score["kernel_verdict"],score["elapsed_ratio_geomean"],score["bootstrap95"],flush=True)


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--archive",type=Path,help="newly measured installation at the given revision")
    parser.add_argument("--revision",default="HEAD")
    parser.add_argument("--run",type=int,default=1,help="sequential repeat of the same package")
    args=parser.parse_args()
    if args.archive:
        archive(args.archive.resolve(),args.revision,args.run)
    campaigns=sorted(d for d in (HERE/"kernels").iterdir() if d.is_dir())
    if not campaigns:
        raise ValueError("no retained campaigns")
    for campaign in campaigns:
        for target in API["TARGETS"]:
            with tempfile.TemporaryDirectory() as tmp:
                replay(campaign,target,Path(tmp))
