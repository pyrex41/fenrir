"""Incremental independent replay using the retained post_state and sequential objects."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

from check_derivation import digest
from assumption_check import check
from derive import HERE, require

sys.path.insert(0, str(HERE.parent / "contracts"))
from toolchain import container, IMAGE


MODULES = ("DerivedPair", "PlainSave", "TagIdentity", "CheckedOutput",
           "FullAddressProof", "SampleWalks", "TranslateChecked", "CheckedWitness", "SamplePair",
           "CleanCover", "CleanModel", "RunningFields", "RunningCheck", "RunningProfile",
           "ReachedPair", "DecodedPair", "TotalEffects", "TotalWord", "TotalPair",
           "TotalSample", "TraceBytes", "ReporterFrame", "SaveToSite",
           "SiteWalk", "SiteWrite", "SiteDecode", "SiteReady", "SiteExecution",
           "HelperReturn", "HelperBytes", "ReadStep", "PlainLoad",
           "ReadWord", "Reload", "ReloadPair", "SampleReload", "DecodedReload",
           "ReporterReturn", "DiagnosticBytes", "DiagnosticPolicy", "ReporterOutput",
           "CallerReady", "WrapperSelect", "AfterReport", "WrapperEntry",
           "PrefixWords", "PrefixSteps", "PrefixCall", "PrefixOutput",
           "ConsoleWords", "ConsoleMoves", "ConsoleJump", "ConsoleRoute", "WriteNumber", "WriteRequest", "PrefixRequest",
           "HostReply",
           "ConsoleReturn", "HostReturn", "PrefixDelivered",
           "LocationPage", "LocateAfterPrefix",
           "LocationRead", "LocationStage", "LocationFinish",
           "LocationWord", "LocationDecode", "LocationPath",
           "ScanStart", "ScanEntry", "ScanPath", "ScanTotal",
           "ScanByteWord", "ScanWords", "ScanIncrement",
           "ScanReceive",
           "ScanBranch", "ScanDecision", "ScanTranslate", "ScanReply", "ScanRead",
           "ScanIndex", "ScanValues", "ScanInputs", "ScanOffset", "ScanStage",
           "ScanDecode",
           "ScanFinish", "ScanRun", "ScanResult",
           "ScanFetch", "ScanFields", "ScanIteration", "ScanLoop", "ScanTrace", "ScanTrim", "ScanLength",
           "ScanComplete",
           "SiteConsole", "SiteDelivery", "SiteOutput", "OverflowStatus",
           "CallerWord", "CallerStage", "CallerRead", "CallerFinish", "CallerBytes", "CallerDecode",
           "RuntimeReturn", "RuntimeStatus",
           "OutputReturn", "EntryWord",
           "EntryCall", "EntryStage", "EntryMemory", "EntryWrite", "EntryDecode", "EntryPath", "EntryParser", "EntryBuffer", "EntryControls",
           "ParserGap",
           "InputWord", "InputStage", "InputRead", "InputFinish", "InputDecode", "InputAdvance", "InputPath",
           "Segment", "SegmentBind", "PairCount", "ClearValue", "BitCount", "CounterSteps", "CounterReady", "CounterPath",
           "DigitBounds", "DigitWindow", "DigitWord", "DigitStage", "DigitRead", "DigitFinish", "DigitDecode", "DigitResult", "DigitFields",
           "Unbias", "BitStep", "BitFields",
           "BitTest", "BitFlags", "BitBranch", "BitDecision",
           "ReadyFlags", "CompareRoute", "ToAccumulator", "AppendWord", "AppendStep",
           "AppendMath", "AppendFields",
           "CursorStep", "CursorFields", "DigitPath",
           "CountWords", "CountStep", "CountMath", "CountResult",
           "CountLink", "RepeatWords", "Countdown",
           "ParserSuffix", "ParserInvariant", "PrefixPass",
           "RepeatStep", "RepeatLink", "OuterCount",
           "PassLoop", "ReadOperand", "PairBranch",
           "ParsePair", "SignedPair",
           "EndWords", "EndLoad", "EndTest", "EndPath", "AddEntry",
           "AddLink", "ParsedSum",
           "ParsedOverflow", "AddDispatch", "CheckedPaths",
           "OutputDigit", "OutputFrame", "OutputCountdown",
           "FormatWords", "FormatMask", "FormatStep", "FormatValue", "FormatPath",
           "FormatIndex", "FormatReady", "FormatStoreWord", "FormatByte", "FormatUpdate",
           "UnsignedIndex", "FormatIssue", "FormatRequest",
           "ByteDispatch", "ByteReply", "ByteWrite", "ResultStore",
           "OutputRun", "StoreReturn", "DecodeOutput", "PutCharacter", "SegmentLift", "CharacterWritten",
           "FormatShiftWord", "ShiftDecode", "ShiftStep", "ShiftMath", "ShiftPath",
           "FormatBranchWord", "FormatBranch", "OutputDecision", "OutputTurn", "WriteShift", "FormatLoop", "BufferReady",
           "SuccessReady", "ParsedReady", "SuccessBranch", "OutputAllocate", "OutputCount", "BufferSteps", "PrepareSum", "ParsedBuffer",
           "ResultWords", "ResultSteps", "ResultCallPath", "SendPayload", "SendResult",
           "RetainSecond", "ResultFrame", "WrapperReturn", "ResultDelivery",
           "ReturnStatus", "CallerCompletion", "QuietScratch", "ExitProjection", "QuietWrapper", "ReleaseWords", "ReleaseSteps", "RecoverSlot", "ReleasePath", "SuccessExit",
           "StartupBind", "WrapperSeed", "WrapperRam", "WrapperSuccess",
           "WrapperChecked",
           "ReporterReady", "WrapperOverflow",
           "ReporterWalks", "ParsedSave", "ParsedSite",
           "ParsedHelper", "ParsedReload", "ParsedReport", "WrapperReport",
           "ReportStages", "ErrorCompletion", "WrapperError",
           "WrapperPair",
           "EntryFacts", "QuietMemory", "QuietEntry",
           "OutputLevel", "ErrorLevel", "LevelPair",
           "ReadLog",
           "QuietSetter", "SetterEntry",
           "QuietMove", "SetterCall", "SetterPath", "SetterPage", "SetterProjection",
           "OptionReturn", "LevelWord", "FourWrite", "LevelStore",
           "IssueLevel", "LevelStage", "AfterLevel", "SetterFragments", "WidthRun",
           "LevelExecution", "DispatchWords", "DispatchPath",
           "SpaceCover", "SpaceSlice", "SpaceDispatch",
           "SpaceDecode", "SpaceReturn",
           "SpaceArithmetic", "SpaceConditional",
           "SpaceCall", "SpacePath", "SpaceChain", "SpaceSequence", "SpaceInvoke",
           "ArgumentBytes", "WindowRead",
           "SeparatorWord", "SeparatorStage", "SeparatorRun", "SeparatorPath",
           "CompareOption")


def replay(root):
    out = root / "reporter_frame_replay"
    out.mkdir()  # Never accept stale objects or overwrite a prior receipt.
    jit = Path(os.environ["FENRIR_SHEN_JIT"])
    kernel = root / "pair/ShenOSKernel-43.7"
    generation = subprocess.check_output(
        [sys.executable, "-B", HERE / "check_derivation.py", jit, kernel, out],
        text=True, timeout=60)
    receipt = json.loads(generation)
    locked = json.loads((HERE / "pair_evidence.json").read_text())
    require(receipt["sha256"] == locked["sha256"], "producer identity mismatch")
    subprocess.run([sys.executable, "-B", HERE / "test_dispatch.py",
                    jit.resolve() / "bin/shen-jit", root / "pair/image"],
                   timeout=60, check=True)
    receipt["dispatch_inputs"] = {f.name: digest(f) for f in (
        root / "pair/image", HERE / "dispatch.py", HERE / "dispatch.shen",
        HERE / "test_dispatch.py", HERE / "ScanIncrement.v", HERE / "ScanBranch.v",
        HERE / "ScanDecision.v", HERE / "return_instance.py", HERE / "OptionReturn.v",
        HERE / "SetterCall.v", HERE / "classify.py", HERE / "separator.py",
        HERE / "DigitWord.v", HERE / "DigitStage.v", HERE / "DigitFinish.v",
        HERE / "DigitDecode.v", HERE / "DigitResult.v")}
    subprocess.run([sys.executable, "-B", HERE / "return_instance.py", root / "pair/image",
                    out / "SpaceReturn.v", out / "SpaceCall.v"], timeout=30, check=True)
    subprocess.run([sys.executable, "-B", HERE / "separator.py", jit.resolve() / "bin/shen-jit",
                    root / "pair/image", out], timeout=30, check=True)
    instances = ("SpaceReturn.v", "SpaceCall.v", "SeparatorWord.v",
                 "SeparatorStage.v", "SeparatorRun.v")
    for generated in instances:
        require(digest(out / generated) == digest(HERE / generated), generated + " drift")
    cover_env = dict(os.environ, SHEN_JIT=str(jit.resolve() / "bin/shen-jit"))
    subprocess.run([sys.executable, "-B", HERE / "clean_search.py", out],
                   env=cover_env, timeout=40, check=True)
    subprocess.run([sys.executable, "-B", HERE / "classify.py", root / "pair/image", out],
                   env=cover_env, timeout=40, check=True)
    for name in ("CleanCover.v", "clean_cover.json", "SpaceCover.v", "classifier.json"):
        require(digest(out / name) == digest(HERE / name), "cover drift")
    for obj in (root / "post_state").glob("*.vo"):
        if obj.stem not in {"SailGuardPair", *MODULES}:
            shutil.copyfile(obj, out / obj.name)
    for name in ("SailAlignmentCheck.vo", "SailSize.vo"):
        shutil.copyfile(root / "sequential" / name, out / name)
    shutil.copyfile(root / "guard_change/SailGuardDelta.vo", out / "SailGuardDelta.vo")
    generated_files = {"CleanCover.v", "SpaceCover.v", *instances}
    for name in [n + ".v" for n in MODULES[1:] if n + ".v" not in generated_files] + ["sail/join.sh"]:
        shutil.copy(HERE / name, out)
    source = (out / "DerivedPair.v").read_text()
    require(source.count("exact T2") == 1, "mutation site")
    (out / "WrongTranslation.v").write_text(source.replace("exact T2", "exact T1"))
    join = (out / "join.sh").read_text()
    setup, separator, _ = join.partition('for n in "$@"; do')
    require(separator, "missing compiler setup")
    (out / "reject.sh").write_text(setup + """
if check coqc -q WrongTranslation.v >negative.log 2>&1; then exit 1; fi
grep -F 'The term "T1" has type' negative.log
grep -F 'translates_to mapping t (high_at (down (sp rs))) d t' negative.log
""")
    inputs = {p.name: digest(p) for p in sorted(out.iterdir())}
    start = time.monotonic()
    container(root, "cd /proof/reporter_frame_replay; sh reject.sh; sh join.sh " + " ".join(MODULES),
              "reporter_frame_replay/proof.log", 3600)
    receipt.update(image=IMAGE, inputs=inputs, replay_seconds=time.monotonic() - start,
                   audits={n + ".audit": check(n, (out / (n + ".v")).read_text(),
                                             (out / (n + ".audit")).read_text())
                           for n in MODULES},
                   status="incremental kernel replay", application="OPEN")
    (out / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n")
    print(out / "receipt.json")


if __name__ == "__main__":
    replay(Path(sys.argv[1]).resolve())
