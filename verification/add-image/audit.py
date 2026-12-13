"""Detect stale evidence locally. Only replay.sh rebuilds and invokes the kernel."""
import argparse
from pathlib import Path

from architecture import audit_ordered
from native import HERE, ROOT, SOURCE, read, require, sha

STAGES = {
    "pair": ("native", "call"),
    "app": ("application",),
    "driver_check": ("driver",),
    "program": ("program",),
    "process": ("process",),
    "frame": ("frame",),
    "sail": ("sail", "branch", "architecture", "cycle", "normal"),
    "joined": ("joined",),
    "paths": ("paths",),
    "transfer": ("transfer",),
    "reporter": ("reporter",),
    "negative": ("negative",),
    "access": ("access",),
    "transfer_requests": ("transfer_requests",),
    "request_controls": ("request_controls",),
    "word_memory": ("word_memory",),
    "translation_setup": ("translation_setup",),
    "first_save": ("first_save",),
    "save_parameters": ("save_parameters",),
    "word_controls": ("word_controls",),
}


# These receipts name Rocq modules. Only the listed generated modules
# legitimately lack a matching source in the checkout.
MODULE_STAGES = {
    "joined", "branch", "architecture", "cycle", "normal", "paths", "transfer",
    "reporter", "access", "transfer_requests", "word_memory", "translation_setup", "first_save", "save_parameters",
}
GENERATED = {("cycle", "Packed"), ("cycle", "StepSource"), ("paths", "StepSource")}


# Early receipts use a field per prerequisite. Newer ones have a prior map.
LINKS = {
    "application": ("call",), "driver": ("application",), "program": ("driver",),
    "process": ("program",), "frame": ("process",), "sail": ("call",),
    "branch": ("add",), "architecture": ("branch",), "cycle": ("app", "architecture"),
    "normal": ("cycle",), "joined": ("branch", "process"),
}


def check(path, digest):
    require(sha(path) == digest, "changed input "+str(path))


def stage(d, name):
    receipt = name+".json"
    check(d/receipt, sha(HERE/receipt))
    data = read(HERE/receipt)
    for key, digest in data.get("prior", {}).items():
        check(HERE/(key+".json"), digest)
    for key in LINKS.get(name, ()):
        link = {"add": "sail", "app": "application"}.get(key, key)
        check(HERE/(link+".json"), data[key])
    if name == "call":
        check(d.parent/"checked-add.json", data["base"])
        check(HERE/"native.json", data["inputs"]["native.json"])
    if name == "program":
        check(ROOT/SOURCE, data["source"])
        check(d.parent/"pair/artifact", data["artifact"])
    if name == "application":
        check(d/"Packed.v", data["packed"])
        check(d.parent/"pair/image", data["image"])
    if name == "cycle":
        check(d/"elfmain.sail", data["wrapper"])
    for module, digest in data.get("upstream", {}).items():
        check(d/"arm"/(module+".v"), digest)
    if "tool" in data:
        check(HERE/(name+".py"), data["tool"])
    for path, digest in data.get("tools", {}).items():
        check(HERE/path, digest)
    for key in ("sources", "files", "inputs", "inputFiles", "source"):
        files = data.get(key)
        if not isinstance(files, dict):
            continue
        for path, digest in files.items():
            if key == "source" or (key == "sources" and name == "native"):
                check(ROOT/path, digest)
            elif key == "sources" and name == "sail":
                check((d/"model" if path.endswith(".v") else d)/path, digest)
            elif key == "sources":
                check(HERE/path, digest)
            else:
                if name in MODULE_STAGES:
                    if (name, path) not in GENERATED:
                        require((HERE/(path+".v")).is_file(), "missing proof source "+path)
                    path += ".v"
                check(d/path, digest)
                # Some files (e.g. the packed executable) are generated.
                if (HERE/path).is_file() and not path.endswith(".json"):
                    check(HERE/path, digest)
                if name == "sail" and path.endswith(".sh"):
                    check(HERE/"sail"/path, digest)
    if name in ("negative", "request_controls", "word_controls"):
        if name == "negative":
            from negative import check_failure
        else:
            if name == "request_controls":
                from request_controls import CASES, check_failure
            else:
                from word_controls import CASES, check_failure
            require(data["controls"].keys() == CASES.keys(), "incomplete "+name)
        for tag, record in data["controls"].items():
            require(check_failure(d, tag) == record, "changed negative control "+tag)
    for module, expected in data.get("assumptions", {}).items():
        audit_ordered(d/(module+".audit"), expected)


def run(base):
    for directory, names in STAGES.items():
        for name in names:
            stage(base/directory, name)
    print("Receipts, listed inputs and ordered assumption logs agree. No kernel replay performed.")


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from", dest="base", type=Path, required=True)
    run(p.parse_args().base.resolve())
