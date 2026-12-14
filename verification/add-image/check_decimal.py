"""Specialize the checked loader and call model to the decimal Solo5 ELF."""
import json
import re
from pathlib import Path
import sys
import tempfile

from pack import pack
from source_data import data

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE.parent / "contracts"))
from toolchain import container, require, sha

MODULES = ("DecimalImage", "DecimalPacked", "DecimalLoaded", "DecimalCall",
           "DecimalRequest", "DecimalWrapper", "DecimalDigits", "DecimalApplication",
           "DecimalSourceData", "DecimalSource", "DecimalAgreement", "DecimalProgram",
           "DecimalExit", "DecimalProcess", "DecimalGraduation",
           "DecimalWords", "DecimalDivision", "DecimalUdiv",
           "DecimalTen", "DecimalQuotient", "DecimalRemainder", "DecimalPair",
           "DecimalFetch", "DecimalAscii", "DecimalFrame", "DecimalStore", "DecimalIssue",
           "DecimalByte", "DecimalReply", "DecimalWrite", "DecimalMove", "DecimalInduction",
           "DecimalBranch", "DecimalTurn", "DecimalCommit", "DecimalEmit",
           "DecimalLoop", "DecimalMagnitudeLoop", "DecimalMinus", "DecimalPrefix",
           "DecimalBuffer", "DecimalCursor", "DecimalSaveSign", "DecimalSetup", "DecimalReserve",
           "DecimalCompare", "DecimalNegate", "DecimalSignBit", "DecimalFlags", "DecimalAbsolute",
           "DecimalPrepare", "DecimalEntry", "DecimalSignWord", "DecimalTestFields",
           "DecimalSignBranch", "DecimalSelect", "DecimalFormatted",
           "DecimalLimit", "DecimalPointer", "DecimalLength", "DecimalCount", "DecimalArguments",
           "DecimalConsoleCall", "DecimalPayload", "DecimalConsoleRoute",
           "DecimalWriteRequest", "DecimalHostReply", "DecimalSendPayload", "DecimalSend")


def console_sources():
    """Reuse the console proofs with decimal ELF fetches at every instruction."""
    result = {}
    for name in ("ConsoleRoute", "WriteRequest", "HostReply", "SendPayload"):
        source = (HERE / (name + ".v")).read_text()
        if name == "WriteRequest":
            # The final binary reporter lemma uses a different return address.
            source, marker, _ = source.partition("Lemma prefix_request ")
            require(marker, "missing binary prefix boundary")
        for dependency in result:
            source = re.sub(r"\b" + dependency[7:] + r"\b", dependency, source)
        source = source.replace("Loaded.console", "DecimalLoaded.console")
        source = re.sub(r"\bfragment(_step)?\b", r"decimal_fragment\1", source)
        source = re.sub(r"\bfetched\b", "decimal_fetch", source)
        source = source.replace("Image Application.", "Image DecimalApplication.")
        result["Decimal" + name] = "Require Import DecimalFetch.\nRequire DecimalLoaded.\n" + source
    return result


def inputs(native):
    receipt = json.loads((HERE / "decimal.json").read_text())
    require(json.loads((native / "native.json").read_text()) == receipt, "receipt mismatch")
    for base, key in ((ROOT, "sources"), (native, "files")):
        for name, digest in receipt[key].items():
            require(sha(base / name) == digest, f"changed {name}")
    result = {"DecimalPacked": pack((native / "image").read_bytes())}
    for name, replacements in {
        "Loaded": [("Link Image Packed.", "Link DecimalImage DecimalPacked."),
                   ("app+196", "app+228")],
        "Call": [("AddFlag Image.", "AddFlag DecimalImage.")],
        "Request": [("AddFlag Call.", "AddFlag DecimalCall.")],
    }.items():
        source = (HERE / (name + ".v")).read_text()
        for old, new in replacements:
            require(source.count(old) == 1, f"unexpected {name} template")
            source = source.replace(old, new)
        result["Decimal" + name] = source
    result["DecimalSourceData"] = data((HERE / "pair.fen").read_bytes(),
                                       json.loads((native / "artifact").read_text()))
    for name in ("Source", "Agreement", "Program", "Exit", "Process"):
        source = (HERE / (name + ".v")).read_text()
        def specialize(match):
            mods = match.group(1).split()
            deps = ["Decimal" + m if "Decimal" + m in MODULES else m for m in mods]
            return "Require Import " + " ".join(deps) + " DecimalDigits."
        source, count = re.subn(r"Require Import ([A-Za-z0-9\s]+)\.", specialize, source)
        require(count == 1, f"unexpected imports in {name}")
        if name in ("Agreement", "Program", "Process"):
            require(source.count("[bits (x+y)]") == 1, "missing output contract")
            source = source.replace("[bits (x+y)]", "[decimal_output (x+y)]")
        result["Decimal" + name] = source
    result.update(console_sources())
    for name in MODULES:
        if name not in result:
            result[name] = (HERE / (name + ".v")).read_text()
    return result


CONTROLS = (
    ("WrongDivisor", "DecimalWrapper", "0xd2800144", "0xd2800124",
     "in proof decimal_wrapper_loaded"),
    ("WrongSite", "DecimalGraduation", "pair.fen:3:10", "pair.fen:3:11",
     'Unable to unify "diagnostic" with "List.concat [prefix; site]"'),
    ("WrongOutput", "DecimalGraduation", "chunks = [decimal_output (x+y)]",
     "chunks = [bits (x+y)]", "chunks = [bits (x + y)]"),
)


def controls(work, sources):
    commands = []
    for name, module, old, new, _ in CONTROLS:
        source = sources[module]
        require(source.count(old) == 1, f"ambiguous control {name}")
        (work / (name + ".v")).write_text(source.replace(old, new))
        commands.append(f"if check coqc -q {name}.v >{name}.log 2>&1; then exit 1; fi")
    return "\n".join(commands) + "\n"


def check(root, native):
    sources = inputs(native)
    work = Path(tempfile.mkdtemp(prefix="decimal_", dir=root))
    print(work, flush=True)
    for name, source in sources.items():
        (work / (name + ".v")).write_text(source)
    base = root / "compare_option_replay"
    prefix, marker, _ = (base / "join.sh").read_text().partition('for n in "$@"; do')
    require(marker and (base / "Link.vo").exists(), "missing replay dependencies")
    (work / "check.sh").write_text(prefix + """
for f in /proof/compare_option_replay/*.vo; do
    obj=$(basename "$f" .vo)
    if ! test -f "$obj.v"; then ln -s "$f" .; fi
done
for n in "$@"; do
    echo "$n"
    check coqc -q "$n.v" > "$n.audit"
done
""" + "check coqchk -silent " + " ".join("-norec " + n for n in MODULES) + "\n" + controls(work, sources))
    container(root, f"cd /proof/{work.name}; sh check.sh " + " ".join(MODULES),
              work / "check.log", timeout=1800)
    for name, _, _, _, expected in CONTROLS:
        log = (work / (name + ".log")).read_text()
        require("Error:" in log and expected in log, f"wrong failure for {name}")
    require(inputs(native) == sources, "inputs changed during check")
    for name in MODULES:
        print(name, sha(work / (name + ".v")), sha(work / (name + ".vo")))


if __name__ == "__main__":
    check(*(Path(arg).resolve() for arg in sys.argv[1:]))
