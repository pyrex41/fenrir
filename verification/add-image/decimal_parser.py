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


def answered_parser():
    """Reuse the loop invariants and proofs with Buri replies at both loads."""
    src = parser_sources()
    header = src["DecimalEndPath"].split("Definition check_end :=")[0]
    sections = [header, r"""
Require Import DecimalEndPath DecimalMustDigit DecimalReplies.
(* An unexpected memory change permits any next register file. The proof
   of a unique successor must therefore rule out every such change. *)
Definition read_reply ram rs (op:Mon unit) t (v:unit) :=
  exists actual out, answered rs ram op actual out v /\ (out = ram -> t = actual).

Lemma answered_digit_run x y rs ram pc i last :
  ready_at rs -> register_lookup R2 rs = request_at i ->
  (i <= 128)%nat -> request_buffer x y ram ->
  (read_reply ram (reset rs) (__DecodeA64 pc (decimal_word 7)) last tt <->
   last = digit_final (mark_pair 633 rs) (request_octet x y i)).
Proof.
  intros R B L In.
  destruct (answered_all _ _ _ _ _ (digit_must x y rs ram pc i R B L In))
    as ((t&out&[]&Run)&All).
  split.
  - intros (r&m&M&K). destruct (All r m tt M) as (E&Same).
    exact (eq_trans (K Same) E).
  - intros ->. exists t,out. split;[exact Run|].
    intros _. exact (eq_sym (proj1 (All t out tt Run))).
Qed.
"""]
    selected = {
        "DigitResult": "fetch_digit fetch_digit_iff",
        "DigitFields": "load_fields",
        "DigitPath": "digit_path read_and_advance",
        "PrefixPass": "prefix_pass",
        "PassLoop": "digit_iteration iteration_progress",
        "ReadOperand": "read_operand operand_progress",
        "ParsePair": "operand_path parse_pair operand_path_progress parse_pair_progress",
        "SignedPair": "compiled_operands",
        "EndLoad": "fetch_end end_run",
        "EndPath": "parse_checked checked_request",
    }
    names = {n for ns in selected.values() for n in ns.split()} | {"digit_run"}
    pattern = re.compile(r"\b(" + "|".join(sorted(names)) + r")\b")
    for module, ns in selected.items():
        for n in ns.split():
            text = src["Decimal" + module]
            start = re.search(r"^(Definition|Lemma|Theorem) " + n + r"\b", text, re.M)
            if start is None:
                raise ValueError(f"Missing {module}.{n}")
            end = r"\.$" if start[1] == "Definition" else r"^Qed\."
            body = text[start.start():]
            stop = re.search(end, body, re.M)
            if stop is None:
                raise ValueError(f"Unterminated {module}.{n}")
            body = body[:stop.end()]
            body = re.sub(r"\bbyte_run\b", "read_reply", body)
            sections.append(pattern.sub(r"answered_\1", body))
    sections.append("Print Assumptions answered_checked_request.\n")
    return "\n".join(sections)
