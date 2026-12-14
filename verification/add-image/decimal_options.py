"""Specialize the five-instruction quiet setter to the decimal input ELF."""
from pathlib import Path


def option_sources():
    text = Path(__file__).with_name("QuietSetter.v").read_text()
    imports = "Require Import Link Call Loaded FrameBytes QuietMemory."
    if text.count(imports) != 1:
        raise ValueError("quiet setter import boundary moved")
    return {"DecimalQuietSetter": text.replace(
        imports, "Require Import Link DecimalCall DecimalLoaded FrameBytes QuietMemory.")}
