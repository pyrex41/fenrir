"""Specialize the checked loader and call model to the decimal Solo5 ELF."""
import json
import re
from pathlib import Path
import sys
import tempfile

from assumption_check import check as check_assumptions
from decimal_body import body_sources
from decimal_options import option_sources
from decimal_parser import PARSER, parser_sources, answered_parser
from decimal_reporter import reporter_sources
from decimal_scan import STAGES, scan_sources
from decimal_spill import spill_sources, site_sources, helper_sources, reload_sources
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
           "DecimalWriteRequest", "DecimalHostReply", "DecimalSendPayload", "DecimalSend",
           "DecimalReleaseWords", "DecimalReleaseSteps", "DecimalReleasePath",
           "DecimalRuntimeReturn", "DecimalReturnStatus", "DecimalCallerCompletion",
           "DecimalQuietScratch", "DecimalExitProjection", "DecimalQuietWrapper",
           "DecimalReturn", "DecimalObserve", "DecimalSuccess", "DecimalShort", "DecimalDispatch", "DecimalTotal",
           "DecimalWriteAll", "DecimalSuccessDispatch", "DecimalConsoleRound",
           "DecimalHeaderPointer", "DecimalHeaderLength", "DecimalHeaderCall",
           "DecimalSiteCall", "DecimalOne", "DecimalStrings", "DecimalHeaderEntry",
           "DecimalFailureExit", "DecimalReport", "DecimalFailureDispatch",
           *("Decimal" + name for name in STAGES), "DecimalAfterHeader",
           "DecimalPreserve", "DecimalOverflow", "DecimalOutcome", "DecimalFromReturn",
           "DecimalCell", "DecimalBodyTarget", "DecimalBodyBranch", "DecimalBodyInvoke",
           "DecimalAddCall", "DecimalBodyRoute", "DecimalRestore",
           "DecimalInRange", "DecimalCallEntry", "DecimalToReporter",
           "DecimalMaterialize", "DecimalResume", "DecimalLinkStrings",
           *("Decimal" + n for n in PARSER), "DecimalStartup", "DecimalMemory",
           "DecimalPrepared", "DecimalParsed", "DecimalAtWrapper",
           "DecimalSpill", "DecimalStoreSite", "DecimalHelperReturn", "DecimalReload",
           "DecimalReporterEnd", "DecimalPaths", "DecimalSourcePaths",
           "DecimalQuietCopy", "DecimalOptionMatch", "DecimalOptionRam",
           "DecimalQuietCompare", "DecimalQuietSetter", "DecimalOptionRun",
           "DecimalClassified", "DecimalFinalFrame", "DecimalMust",
           "DecimalMustStartup", "DecimalRuns", "DecimalMustReporter",
           "DecimalRamPaths",
           "DecimalMustDigit", "DecimalMustWrite", "DecimalReplies", "DecimalAnsweredStartup",
           "DecimalAnsweredParser", "DecimalAnsweredCall", "DecimalAnsweredExit",
           "DecimalSuccessRun", "DecimalDiagnosticRun", "DecimalTerminal",
           "DecimalReporterRun", "DecimalCallRun", "DecimalExecution", "DecimalProgress", "DecimalMatchedPaths")


def diagnostic_calls(words):
    """Instantiate the checked BL proof for both overflow calls."""
    template = (HERE / "DecimalConsoleCall.v").read_text()
    result = {}
    for name, index in (("Header", 45), ("Site", 53)):
        pc = 0x1029F8 + 4 * index
        offset = 0x1022A0 - pc
        opcode = 0x94000000 | ((offset // 4) & 0x3FFFFFF)
        require(words[index] == opcode, f"unexpected console call at {pc:#x}")
        source = template
        for old, new in (("decimal_console", f"decimal_{name.lower()}_call"),
                         ("word 39", f"word {index}"),
                         ("97FFFE03", f"{opcode:08X}"),
                         ("FFFFFFFFFFFFF80C", f"{offset % (1 << 64):016X}"),
                         ("0000000000102A94", f"{pc:016X}"),
                         ("0000000000102A98", f"{pc + 4:016X}")):
            require(old in source, f"missing call template value {old}")
            source = source.replace(old, new)
        result[f"Decimal{name}Call"] = source
    return result


def console_sources():
    """Specialize console and stack release proofs to the decimal ELF."""
    result = {}
    for name in ("ConsoleRoute", "WriteRequest", "HostReply", "SendPayload",
                 "ReleaseWords", "ReleaseSteps", "ReleasePath"):
        source = (HERE / (name + ".v")).read_text()
        if name.startswith("Release"):
            source = "Require Import DecimalWords.\n" + source
            for i in (32, 33, 34):
                source = source.replace(f"wrapper_word {i}", f"decimal_word {i + 8}")
            for old, new in (("910103FF", "910083FF"), ("0000000000000040", "0000000000000020"),
                             ("102A78", "102A98"), ("102A80", "102AA0"), ("102AB4", "102AD4")):
                source = source.replace(old, new)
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


def return_sources():
    """Relocate the shared caller restore, return and quiet exit proofs."""
    result = {}
    for name in ("RuntimeReturn", "ReturnStatus", "CallerCompletion",
                 "QuietScratch", "ExitProjection", "QuietWrapper"):
        source = (HERE / (name + ".v")).read_text()
        if name == "RuntimeReturn":
            # The same RET and link register are used in both images.
            before, marker, tail = source.partition("Definition runtime_return rs last")
            require(marker, "missing runtime return")
            source = before.split("Definition runtime_link")[0] + """
Require Import RuntimeReturn.
Lemma decimal_ret_word : decimal_word 56 = at_setter 2.
Proof. reflexivity. Qed.
""" + marker + tail.replace("wrapper_return_word", "decimal_ret_word")
        for dep in result:
            source = re.sub(r"\b" + dep[7:] + r"\b", dep, source)
        source = re.sub(r"\bExit\b", "DecimalExit", source)
        source = re.sub(r"\bfragment(_step)?\b", r"decimal_fragment\1", source)
        source = re.sub(r"\bfetched\b", "decimal_fetch", source)
        for old, new in (("wrapper_word 47", "decimal_word 55"),
                         ("wrapper_word 48", "decimal_word 56"),
                         ("102AB4", "102AD4"), ("102AB8", "102AD8")):
            source = source.replace(old, new)
        if name != "QuietScratch":
            source = "Require Import DecimalFetch DecimalWords RuntimeReturn.\n" + source
        result["Decimal" + name] = source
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
    result.update(diagnostic_calls(receipt["decoded"]["app"]))
    result.update(console_sources())
    result.update(return_sources())
    result.update(scan_sources())
    result.update(body_sources())
    result.update(parser_sources())
    result["DecimalAnsweredParser"] = answered_parser()
    result.update(option_sources())
    result.update(reporter_sources())
    for generate in (spill_sources, site_sources, helper_sources, reload_sources):
        result.update(generate())
    for name in MODULES:
        if name not in result:
            result[name] = (HERE / (name + ".v")).read_text()
    return result


CONTROLS = (
    ("WrongRAMReply", "DecimalReplies", "r : mword 56)) = bv_unsigned w",
     "r : mword 56)) = bv_unsigned w + 1", "bv_unsigned w + 1"),
    ("WrongReadPosition", "DecimalMustDigit", "    t = digit_final (mark_pair 633 rs) (request_octet x y i)",
     "    t = digit_final (mark_pair 633 rs) (request_octet x y (S i))",
     "request_octet x y (S i)"),
    ("WrongByteUpdate", "DecimalMustWrite", r"    t = stored_state rs /\ out = update_byte ram rs.",
     r"    t = stored_state rs /\ out = ram.", "stored_state rs ∧ out = ram"),
    ("WrongScan", "DecimalScanEntry", "0000000000102AB4", "0000000000102A94",
     'HexString.Raw.to_N "0000000000102A94"'),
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
    obj=${f##*/}
    obj=${obj%.vo}
    if ! test -f "$obj.v"; then ln -s "$f" .; fi
done
for n in "$@"; do
    echo "$n"
    check coqc -q "$n.v" > "$n.audit"
done
""" + "check coqchk -silent " + " ".join("-norec " + n for n in MODULES) + "\n" + controls(work, sources))
    container(root, f"cd /proof/{work.name}; sh check.sh " + " ".join(MODULES),
              work / "check.log", timeout=14400)
    for name in ("DecimalMust", "DecimalRuns", "DecimalReplies",
                 "DecimalAnsweredStartup", "DecimalMatchedPaths"):
        check_assumptions(name, sources[name], (work / (name + ".audit")).read_text())
    for name, _, _, _, expected in CONTROLS:
        log = (work / (name + ".log")).read_text()
        require("Error:" in log and expected in log, f"wrong failure for {name}")
    require(inputs(native) == sources, "inputs changed during check")
    for name in MODULES:
        print(name, sha(work / (name + ".v")), sha(work / (name + ".vo")))


if __name__ == "__main__":
    check(*(Path(arg).resolve() for arg in sys.argv[1:]))
