"""Relocate the reporter scan proofs to the decimal executable."""
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent
STAGES = (
    "LocationPage", "LocationRead", "LocationFinish", "LocationDecode",
    "ScanStart", "ScanEntry", "ScanIndex", "ScanValues", "ScanInputs",
    "ScanDecode", "ScanFinish", "ScanResult", "ScanBranch", "ScanIncrement",
    "ScanDecision", "ScanFetch", "ScanFields", "ScanIteration", "ScanLoop",
    "ScanLength", "ScanComplete",
)


def scan_sources():
    sources = {}
    for name in STAGES:
        source = (HERE / (name + ".v")).read_text()
        if name == "ScanInputs":
            # The old sample starts at a different reporter. Rebuild its
            # memory premise independently from decimal_strings.
            source = source[:source.index("Definition through_scan_entry")]
            source += """Lemma inputs_from_strings ram : strings ram -> scan_inputs ram.
Proof.
  intro M. split;[exact M|]. intros rs d i R D L.
  exact (index_read rs ram d i R D M L).
Qed.
Print Assumptions inputs_from_strings.
"""
        if name == "ScanLoop":
            total = (HERE / "ScanTotal.v").read_text()
            lemma = total[total.index("Theorem diagnostic_scan"):total.index("Lemma reject_stuck")]
            lemma = re.sub(r"\b(message|site_bytes)\b", r"DecimalImage.\1", lemma)
            lemma = re.sub(r"\bsite\b", "Application.site", lemma)
            source = source.replace("Theorem compiled_iteration", lemma + "Theorem compiled_iteration")
        # The scan preserves its incoming SP independently of the caller layout.
        source = source.replace("frame l", "l")
        source = source.replace("Application.addr 39", "DecimalWrapper.addr 47")
        source = re.sub(r"\bImage\.", "DecimalImage.", source)
        source = re.sub(r"\bApplication\.site\b", "DecimalApplication.site", source)
        source = re.sub(r"\bwrapper_word (\d+)", lambda m: f"decimal_word {int(m[1])+8}", source)
        source = re.sub(r'0000000000102A(90|94|98|9C|A0|A4|A8|AC)"',
                        lambda m: f'0000000000102A{int(m[1],16)+32:02X}"', source)
        for old, new in (("fragment", "decimal_fragment"), ("fragment_step", "decimal_fragment_step"),
                         ("fetched", "decimal_fetch"), ("strings", "decimal_strings"),
                         ("bytes_agree", "decimal_bytes_agree"), ("diagnostic_buffers", "decimal_loaded_strings"),
                         ("image_ram", "decimal_image_ram")):
            source = re.sub(r"\b" + old + r"\b", new, source)
        for dep in sources:
            source = re.sub(r"\b" + dep[7:] + r"\b", dep, source)
        sources["Decimal" + name] = ("Require Import DecimalWords DecimalFetch DecimalStrings.\n"
                                    "Require DecimalWrapper DecimalApplication DecimalImage.\n" + source)
    return sources
