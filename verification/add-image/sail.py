"""Build Búri's Armv9.4 Coq model and independently check Fenrir's exact ADDS."""
import argparse
from pathlib import Path
import re
import shutil
import subprocess
import tarfile

from native import HERE, read, require, sha, write
from toolchain import BURI, IMAGE, container

ARM = "7d0581642d0e3aaca367bbc5650aca7c53057543"
SAIL = "6918e8f3d63494d9a0c3b7e8d57fa689527cdfc7"
SNAPSHOT = f"https://raw.githubusercontent.com/rems-project/sail-arm/{ARM}/arm-v9.4-a/snapshots/coq"
HASHES = {
    "armv9_types.v": "3586eb0f632fb642a39bbe5a526b2ffb34267725440fc9e9981e61a6de31a998",
    "arm_extras.v": "a82f366aadebfd12aaef4f7e6cdb5088c40b7a90ad4781e03b7baff9991b278c",
    "armv9.v": "5169ce7f4d10ab1a37bb77dd6a41114838c65fc0ceea4e9ef9cd1e73d8d1e68a",
    "coq-sail.tgz": "2fa884530c9a1deb054afce85e8851a57d4bf77d3e135b19288272b11407ebf2",
    "stdpp.tgz": "c53b8cd58f778d610a010520929ebf61942cce950391ebca67fdcb3abebd5ee7",
}
BURI_FILES = {
    "BuriArmSeq": "0ff174a8e84014902e37aac16f6f248f82d21a24f3f156246cf60db801a25411",
    "BuriArmAdds": "19511e1acbf34b7986c21bae1ca6e230bac6b70c83ad31ce08c5aa562c5c78e0",
}
AXIOMS = sorted(["ClassicalDedekindReals.sig_not_dec", "ClassicalDedekindReals.sig_forall_dec",
                 "FunctionalExtensionality.functional_extensionality_dep"])


def prepare(d, repo, cache):
    d.mkdir()
    (d/"model").mkdir()
    (d/"arm").mkdir()
    archives = {
        "coq-sail.tgz": "https://codeload.github.com/rems-project/coq-sail/tar.gz/"+SAIL,
        "stdpp.tgz": "https://codeload.github.com/rocq-iris/stdpp/tar.gz/refs/tags/coq-stdpp-1.10.0",
    }
    for name, expected in HASHES.items():
        dest = d/name if name in archives else d/"model"/name
        if cache:
            shutil.copyfile(cache/name, dest)
        else:
            subprocess.run(["curl", "-fsSL", "--retry", "1", "--connect-timeout", "15",
                            "--max-time", "120", "--max-filesize", "50000000", "-o", dest,
                            archives.get(name, SNAPSHOT+"/"+name)], timeout=260, check=True)
        require(sha(dest) == expected, "changed Sail input "+name)
        if name in archives:
            with tarfile.open(dest) as archive:
                archive.extractall(d, filter="data")
    subprocess.run(["sh", "prepare-stdpp-src.sh"], cwd=d/("coq-sail-"+SAIL), timeout=60, check=True)
    for name, expected in BURI_FILES.items():
        dest = d/"arm"/(name+".v")
        dest.write_bytes(subprocess.check_output(
            ["git", "-C", repo, "show", f"{BURI}:ports/arm/coq/{name}.v"], timeout=60))
        require(sha(dest) == expected, "different Búri ARM proof")
    for f in ("compile.sh","check.sh"):
        shutil.copyfile(HERE/"sail"/f, d/f)


def audit(path, decoder, closed):
    log = path.read_text()
    names = sorted(re.findall(r"^([\w.]+)(?=\s*:)", log, re.M))
    names = [n for n in names if n != "Axioms"]
    require(log.splitlines().count("Closed under the global context") == closed and
            log.count("Axioms:") == decoder and names == sorted(AXIOMS*decoder),
            "unexpected Sail assumptions in "+str(path))


def run(base, repo, cache, replay):
    pair = base/"pair"
    require(read(pair/"call.json") == read(HERE/"call.json"), "rebuild the linked proof first")
    d = base/"sail"
    prepare(d, repo, cache)
    for f in pair.glob("*.vo"):
        shutil.copyfile(f, d/f.name)
    for f in ["SailStep.v","SailCompose.v","SailDecode.v","SailArithmetic.v"]:
        shutil.copyfile(HERE/f, d/f)
    env = """
export PATH=/proof/buri/.tools/rocq/usr/bin:$PATH
export OCAMLFIND_CONF=/proof/buri/.tools/rocq/etc/ocamlfind.conf
export OCAMLPATH=/proof/buri/.tools/rocq/usr/lib/ocaml
export COQLIB=/proof/buri/.tools/rocq/usr/lib/ocaml/coq
cd /proof/sail
"""
    container(base, env+"sh compile.sh", "sail/compile.log", timeout=3600)
    container(base, env+"sh check.sh", "sail/check.log", timeout=5400)
    audit(d/"SailDecode.audit", 1, 1)
    audit(d/"SailArithmetic.audit", 0, 2)
    audit(d/"SailStep.audit", 2, 0)
    audit(d/"SailCompose.audit", 1, 0)
    result = dict(image=IMAGE, arm=ARM, sail=SAIL, sources=HASHES, buri=BURI,
                  upstream=BURI_FILES, decoderAssumptions=AXIOMS, closed=3,
                  call=sha(pair/"call.json"), coqchk=["SailCompose"],
                  files={n:sha(d/n) for n in ["SailStep.v","SailCompose.v","SailDecode.v","SailArithmetic.v","compile.sh","check.sh"]})
    if replay:
        require(result == read(HERE/"sail.json"), "different Sail result")
    write(d/"sail.json",result)
    print("Arm model ADDS decoding, execution, signed result and overflow checked")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    p.add_argument("--buri", type=Path, required=True)
    p.add_argument("--cache", type=Path)
    p.add_argument("--replay", action="store_true")
    args = p.parse_args()
    run(args.base.resolve(), args.buri, args.cache, args.replay)
