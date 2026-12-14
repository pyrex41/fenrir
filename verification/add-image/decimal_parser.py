"""Replay the valid two-operand path with fetches from the decimal ELF."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
PARSER = (
    "BitTest", "BitBranch", "BitDecision", "EndWords", "EndTest",
    "EntryCall", "EntryPath", "EntryParser", "InputAdvance", "InputPath",
    "DigitResult", "CounterSteps", "CounterReady", "CounterPath",
    "DigitFields", "BitFields", "CompareRoute", "ToAccumulator", "AppendFields",
    "CursorFields", "DigitPath", "CountLink", "CountResult", "ParserInvariant",
    "PrefixPass", "RepeatLink", "PassLoop", "OuterCount", "ReadOperand",
    "PairBranch", "ParsePair", "SignedPair", "EndLoad", "EndPath",
)


def parser_sources():
    sources = {}
    for name in PARSER:
        s = (HERE / (name + ".v")).read_text()
        # Input handoff is a separate dependency. The call has its own proof.
        boundary = {"CounterPath": "Theorem input_to_digit", "EndWords": "Lemma add_call_word"}
        if name in boundary:
            s = s[:s.index(boundary[name])]
        if name == "BitTest":
            s = s.replace("54000488", "54000588").replace("0000000000000090", "00000000000000B0")
        if name == "EndWords":
            s = s.replace("35000384", "35000484").replace("0000000000000070", "0000000000000090")
        s = re.sub(r"\bfragment(_step)?\b", r"decimal_fragment\1", s)
        s = re.sub(r"\bfetched\b", "decimal_fetch", s)
        s = re.sub(r"\bwrapper_word\b", "decimal_word", s)
        for dep in sources:
            s = re.sub(r"\b" + dep[7:] + r"\b", dep, s)
        sources["Decimal" + name] = "Require Import DecimalWords DecimalFetch.\n" + s
    return sources
