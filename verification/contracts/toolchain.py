"""Prepare a fresh Búri contract audit without altering a Búri checkout."""
import hashlib
import io
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

BURI = "47491e21b0747f6d62623aa9fc445c229838aa8c"
IMAGE = "ubuntu@sha256:78d4744ead1f5b19b04d0df558ab182a5300903900755e515b2ca4d10eb2044d"
KERNEL = "55911dd95b719aa0eaeff8fbd926fcbbb9cfafab04dc01f6e283750b9461e487"
SNAPSHOT = "https://snapshot.ubuntu.com/ubuntu/20260828T000000Z/"
ARCHIVE = """rocq shen/contract-cert.shen shen/base.shen tests/contracts.shen
tests/support.shen scripts/rocq ports/e2e07-klambda.bits rocq-packages.lock docs/CONTRACT-LOGIC.md"""


def require(test, reason):
    if not test:
        raise ValueError(reason)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def sha(path):
    return digest(path.read_bytes())


def container(out, script, log, timeout=1800):
    import os
    args = ["docker", "run", "--rm", "--network", "none", "--platform", "linux/amd64",
            "--cpus=2", "--memory=10g", "--user", f"{os.getuid()}:{os.getgid()}",
            "-v", f"{out}:/proof", "-w", "/proof/buri", "--entrypoint", "sh", IMAGE,
            "-ec", script]
    with (out/log).open("w") as f:
        subprocess.run(args, check=True, timeout=timeout, stdout=f, stderr=subprocess.STDOUT)
    return (out/log).read_text()


def prepare(out, repo, cache, fetch):
    buri = out/"buri"
    buri.mkdir()
    archive = subprocess.check_output(["git", "-C", repo, "archive", BURI, *ARCHIVE.split()],
                                      timeout=90)
    with tarfile.open(fileobj=io.BytesIO(archive)) as tar:
        tar.extractall(buri, filter="data")
    (out/"debs").mkdir()
    for line in (buri/"rocq-packages.lock").read_text().splitlines():
        expected, url = line.split()
        name = Path(url).name
        dest = out/"debs"/name
        if (cache/name).is_file():
            shutil.copyfile(cache/name, dest)
        else:
            require(fetch, f"missing {cache/name}, use --fetch for locked packages")
            subprocess.run(["curl", "--fail", "--silent", "--show-error", "--location",
                            "--retry", "1", "--connect-timeout", "10", "--max-time", "150",
                            "-o", dest, SNAPSHOT + url], check=True, timeout=330)
        require(sha(dest) == expected, f"wrong digest for {name}")
    deps = []

    def visit(mod):
        if mod in deps:
            return
        src = (buri/"rocq"/(mod+".v")).read_text()
        for group in re.findall(r"From Buri Require (?:Import |Export )?([\w\s]+)\.", src):
            for child in group.split():
                visit(child)
        deps.append(mod)

    visit("Audit_Contracts")
    (buri/"files").write_text(" ".join(deps))
    return {str(p.relative_to(buri)): sha(p) for p in sorted(buri.rglob("*")) if p.is_file()}


def audit(out):
    result = container(out, """
mkdir -p .tools/rocq
for f in /proof/debs/*.deb; do dpkg-deb -x "$f" .tools/rocq; done
scripts/rocq coqc --version
for f in $(cat files); do
  echo "$f"
  scripts/rocq coqc -q -Q rocq Buri "rocq/$f.v"
done
""", "compile.log")
    count = (out/"buri/rocq/Audit_Contracts.v").read_text().count("Print Assumptions")
    closed = result.split("\nAudit_Contracts\n")[-1].splitlines()
    require(count == 59 and closed == ["Closed under the global context"] * count,
            "Búri assumption audit failed")
    return count
