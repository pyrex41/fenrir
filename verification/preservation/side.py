"""Bind the Perceus ABI table and one-shot count check to their actual sources."""
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT/"verification/decimal"))
from terms import expression, text, seq
from toolchain import require

NAMES = {"tc.same-lengths?":"counts", "pc.size-class":"classify",
         "pc.size-class-bytes":"byte_size", "pc.size-class-fields":"slots"}


def render(path):
    defs = json.loads(path.read_text())
    require([d[1] for d in defs] == list(NAMES), "changed installed definitions")
    out = ["Require Export Machine CompareTerms Lists."]
    for form, name, params, body in defs:
        require(form == "defun", "not installed KLambda")
        fn = NAMES[name]
        out += [f"Definition {fn}_name := {text(name)}.",
                f"Definition {fn}_params : list name := {seq(params)}.",
                f"Definition {fn}_body := {expression(body,params)}."]
    out += ["Definition side_store := Store [] [] ("]
    fns = [*NAMES.values(),"size","size_aux"]
    for fn in fns:
        out.append(f" ({fn}_name,FUser {fn}_params {fn}_body) ::")
    out += [" map (fun p => (t (prim_name p), FPrim p)) all_prims).",
            "Lemma builtins p : installed side_store p. Proof. destruct p; reflexivity. Qed."]
    for fn in fns:
        out += [f"Lemma def_{fn} : user side_store {fn}_name {fn}_params {fn}_body.",
                "Proof. reflexivity. Qed."]
    out.append("Global Opaque side_store.")
    header = (ROOT/"runtime/native/heap.h").read_text()
    for name in ["bytes","fields"]:
        block = header.split(f"fen_size_class_{name}(uint8_t sc) {{")[1].split("return t[sc & 3u];")[0]
        match = re.fullmatch(r"\s*static const uint8_t t\[4\] = \{(\d+), (\d+), (\d+), (\d+)\};\s*",block)
        require(match, "changed C size-class table")
        out.append("Definition abi_"+name+" : list Z := ["+";".join(v+"%Z" for v in match.groups())+"].")
    return "\n".join(out)+"\n"


if __name__ == "__main__":
    print(render(Path(sys.argv[1])), end="")


def assembly(folder):
    # Pass the literal text into Rocq. No instruction decoding in the renderer.
    out = ["From Coq Require Import String List.", "Import ListNotations.", "Open Scope string_scope."]
    for name in ["standalone", "expression", "managed"]:
        lines = (folder/(name+".s")).read_text().splitlines()
        require(lines and all(re.fullmatch(r"[a-zA-Z0-9 :,#.]+", s) for s in lines), "invalid instruction")
        out.append(f"Definition {name}_add : list string := [" +
                   "; ".join('"'+s+'"' for s in lines) + "].")
    return "\n".join(out)+"\n"
