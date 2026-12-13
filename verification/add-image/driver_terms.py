"""Render the captured TC1 driver into the same store as checked arithmetic."""
from pathlib import Path
import sys
import json
import re

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"decimal"))
from terms import expression, kernel_definition, text, seq, number
from toolchain import require

DRIVER = """dm.run dm.run-from dm.step dm.phase dm.control dm.site tc1.step
tc1.dispatch tc1.transition tc1.lookup tc1.collect tc1.pure tc1.numbers
tc1.pure-return tc1.site""".split()


def datum(x):
    match x:
        case {"integer": n}: return "(int "+number(n)+")"
        case {"literal": "X"}: return "(VStr a)"
        case {"literal": "Y"}: return "(VStr b)"
        case {"literal": s}: return "(VStr "+text(s)+")"
        case "true" | "false": return "(VBool "+x+")"
        case list(): return "(values "+seq(x,datum)+")"
        case str(): return "(VSym "+text(x)+")"
        case _: raise ValueError(x)


def raw(x):
    match x:
        case {"literal": s}: return "(VStr "+seq(s,lambda c:str(ord(c))+"%N")+")"
        case list(): return "(values "+seq(x,raw)+")"
        case _: return datum(x)


def unresolved(d, forms, kernel):
    # Keep the capture separate from expression(), including all scope decisions.
    inputs = ["CarryTerm", "Terms", "CompareTerms", "SumTerms", "TextTerms", "KernelTerms"]
    names = [name for module in inputs for name in re.findall(
        r'^Definition \w+_name := \(t "([^"]+)"\)\.', (d.parent/(module+".v")).read_text(), re.M)]
    source = "\n\n".join((kernel/"klambda"/(n+".kl")).read_text() for n in ("sys","writer","core"))
    base = [forms[n] if n in forms else kernel_definition(source,n) for n in names]
    extra = [forms[n] for n in DRIVER+["nth"]]
    require(len(names)==len(set(names))==38 and sum(n in forms for n in names)==22,"store shape")
    lines = ["Require Import Machine Lists."]
    for label, defs in (("base",base),("extra",extra)):
        lines.extend(f"Definition {label}{i} := {raw(form)}." for i,form in enumerate(defs))
        lines.append(f"Definition raw_{label} := "+seq(range(len(defs)),lambda i:f"{label}{i}")+".")
    (d/"Raw.v").write_text("\n".join(lines)+"\n")


def generate(d,kernel):
    ds = json.loads((d/"installed.json").read_text())
    forms = {f[1]:f for f in ds}
    require(len(forms)==len(ds) and list(forms)[:len(DRIVER)]==DRIVER, "capture order")
    require(ds[len(DRIVER):]==json.loads((d.parent/"real.json").read_text())["definitions"],
            "different installed arithmetic definitions")
    forms["nth"] = kernel_definition((kernel/"klambda/sys.kl").read_text(),"nth")
    unresolved(d,forms,kernel)
    defs = ["Require Import Machine Lists.", "Definition initial (a b:text) := "+datum(
        json.loads((d/"initial.json").read_text()))+"."]
    names = []
    for i, name in enumerate(DRIVER+["nth"]):
        tag,fn,ps,body = forms[name]
        require(tag=="defun" and fn==name, "changed capture")
        defs.append(f"Definition handler{i} := FUser {seq(ps)} {expression(body,ps)}.")
        names.append(f"({text(name)},handler{i})")
    defs.append("Definition extra := ["+";\n".join(names)+"].")
    (d/"Driver.v").write_text("\n".join(defs)+"\n")
    link=(d.parent/"Link.v").read_text()
    old="map (fun p => (t (prim_name p), FPrim p)) all_prims)."
    require(link.count(old)==1, "linker changed")
    (d/"Link.v").write_text("Require Export Driver.\n"+link.replace(old,"("+old[:-2]+" ++ extra)%list)."))


if __name__ == "__main__":
    generate(Path(sys.argv[1]),Path(sys.argv[2]))
