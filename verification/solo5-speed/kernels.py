"""Preserve installed kernel reports and replay every campaign with the live scorecard."""
import argparse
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


def archive(source,rev):
    package=(source/"package").read_text().strip()
    if not package.startswith("/nix/store/") or not Path(package).is_dir():
        raise ValueError("expected an installed package")
    revision=subprocess.check_output(["git","rev-parse","--verify","--end-of-options",rev+"^{commit}"],cwd=ROOT,text=True).strip()
    registry="solo5-build-inputs.py"
    installed=Path(package)/"libexec/fenrir"
    paths=runpy.run_path(str(BENCH/registry))["SHEN_PATHS"]
    for path in paths+["benchmarks/"+name for name in (registry,"kernel-scorecard.py","run-kernels.py")]:
        expected=subprocess.check_output(["git","show",revision+":"+path],cwd=ROOT)
        if (installed/path).read_bytes()!=expected or (source/"src"/path).read_bytes()!=expected:
            raise ValueError("installed driver mismatch "+path)
    dest=HERE/"kernels"/revision[:7]
    dest.mkdir(parents=True)
    (dest/"build.json").write_text(json.dumps(dict(revision=revision,package=package),indent=2)+"\n")
    shutil.copyfile(BENCH/registry,dest/registry)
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
    parser.add_argument("--archive",type=Path,help="newly measured installation at current HEAD")
    parser.add_argument("--revision",default="HEAD")
    args=parser.parse_args()
    if args.archive:
        archive(args.archive.resolve(),args.revision)
    for campaign in sorted((HERE/"kernels").iterdir()):
        if campaign.is_dir():
            for target in API["TARGETS"]:
                with tempfile.TemporaryDirectory() as tmp:
                    replay(campaign,target,Path(tmp))
