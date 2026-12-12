"""Construct an explicit immutable initial store. Every lookup is proved."""
from pathlib import Path
import re
import sys

MODULES = ["CarryTerm", "Terms", "CompareTerms", "SumTerms", "TextTerms", "KernelTerms"]


def generate(folder):
    names = []
    for source in MODULES:
        names += re.findall(r"^Definition (\w+)_name :=", (folder/(source+".v")).read_text(), re.M)
    if len(set(names)) != len(names) or len(names) != 38:
        raise ValueError(names)
    output = ["Require Export Machine Carry Borrow Bounds Lists Order Compare Magnitudes Signed " +
              " ".join(MODULES)+".",
              "Definition linked := Store [] [] ("]
    output.extend(f"  ({n}_name, FUser {n}_params {n}_body) ::" for n in names)
    output += ["  map (fun p => (t (prim_name p), FPrim p)) all_prims).",
               "Lemma core p : installed linked p. Proof. destruct p;reflexivity. Qed."]
    for n in names:
        output.append(f"Lemma has_{n} : user linked {n}_name {n}_params {n}_body.")
        output.append("Proof. reflexivity. Qed.")
    output += ["Global Opaque linked.", "Create HintDb definitions.",
               "#[export] Hint Resolve core "+" ".join("has_"+n for n in names)+" : definitions."]
    return "\n".join(output)+"\n"


if __name__ == "__main__":
    print(generate(Path(sys.argv[1])), end="")
