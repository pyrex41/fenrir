"""Render resolved installed definitions and their pinned kernel dependencies."""
import json
from pathlib import Path
import re
import sys
import tarfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"contracts"))
from render import text as symbol, seq, number
from toolchain import KERNEL, require, sha


def text(name):
    if name in ("shen.fail!", "@s"):
        return f'(t "{name}")'
    return symbol(name)


def kernel_definition(source, name):
    # These blocks use only plain ASCII tokens, lists and unescaped strings.
    # Preserve the literal newline on the unreachable reverse error path.
    start = source.index("(defun "+name+" ")
    block = source[start:source.index("\n\n", start)]
    stack = [[]]
    for token in re.findall(r'"[^"]*"|\(|\)|[^\s()"]+', block):
        if token == "(":
            stack.append([])
        elif token == ")":
            body = stack.pop()
            stack[-1].append(body)
            if len(stack) == 1:
                break
        elif token.startswith('"'):
            require("\\" not in token, "escaped kernel literal")
            stack[-1].append({"literal": token[1:-1]})
        elif re.fullmatch("-?[0-9]+", token):
            stack[-1].append({"integer": token})
        else:
            stack[-1].append(token)
    ((form,),) = stack
    require(form[:2] == ["defun", name], "kernel body mismatch")
    return form


def expression(x, env):
    def sub(y):
        return expression(y, env)
    match x:
        case {"literal": s}:
            return "(EStr [" + "; ".join(f"{ord(c)}%N" for c in s) + "])"
        case {"integer": n}: return "(ENum (NInt "+number(n)+"))"
        case []: return "ENil"
        case ["cond", *pairs]:
            return "(ECond "+seq(pairs,lambda p: "("+sub(p[0])+", "+sub(p[1])+")")+")"
        case ["or", a, b]: return "(EOr "+sub(a)+" "+sub(b)+")"
        case ["and", a, b]: return "(EAnd "+sub(a)+" "+sub(b)+")"
        case ["let", v, a, b]:
            return "(ELet "+text(v)+" "+sub(a)+" "+expression(b,env+[v])+")"
        case ["if", c, a, b]: return "(EIf "+sub(c)+" "+sub(a)+" "+sub(b)+")"
        case ["lambda", x, e]: return "(ELam "+text(x)+" "+expression(e,env+[x])+")"
        case [str(f), *args] if f in env:
            return "(EApp (EVar "+text(f)+") "+seq(args,sub)+")"
        case [str(f), *args]: return "(ECall "+text(f)+" "+seq(args,sub)+")"
        case "true" | "false": return "(EBool "+x+")"
        case str(): return ("(EVar " if x in env else "(ESym ")+text(x)+")"
        case _: raise ValueError(x)


def generate(real, kernel, group="compare"):
    require(sha(kernel) == KERNEL, "expected kernel 43.7")
    with tarfile.open(kernel) as tar:
        source = "\n\n".join(tar.extractfile(f"ShenOSKernel-43.7/klambda/{part}.kl").read().decode()
                              for part in ["sys", "writer", "core"])
    forms = {d[1]:d for d in json.loads(real.read_text())["definitions"]}
    aliases = {"reverse":"reverse", "shen.reverse-help":"rev_aux",
               "length":"size", "shen.length-h":"size_aux",
               "tc0.i64.cmp-msd":"msd", "tc0.i64.cmp-length":"by_size", "tc0.i64.cmp":"cmp"}
    if group == "sum":
        aliases = {"tc0.i64.drop-zeros":"drop", "tc0.i64.strip":"strip",
                   "tc0.i64.add-mag":"plus_mag", "tc0.i64.sub-mag":"minus_mag", "tc0.i64.add":"add"}
    elif group == "io":
        aliases = {"tc0.i64."+n:n.replace("-", "_") for n in
                   ["digit", "norm", "mag", "parse-chars", "parse", "digits", "show"]}
        aliases["tc0.arithmetic"] = "arithmetic"
    elif group == "kernel":
        aliases = {"empty?":"empty_p", "fail":"fail", "shen.list?":"list_p",
                   "shen.arg->str":"arg_str", "shen.str->str":"str_str", "shen.app":"app_str",
                   "shen.+string?":"nonempty", "hdstr":"first_char", "explode":"explode",
                   "shen.explode-h":"explode_aux", "map":"map_list", "shen.map-h":"map_aux"}
    else:
        require(group == "compare", "unknown capture group")
    terms = ["Require Import Machine."]
    for fn, label in aliases.items():
        _, name, params, body = forms[fn] if fn in forms else kernel_definition(source, fn)
        require(name == fn, "name mismatch")
        terms += [f"Definition {label}_name := {text(name)}.",
                  f"Definition {label}_params : list name := {seq(params)}.",
                  f"Definition {label}_body := {expression(body,params)}."]
    return "\n".join(terms)+"\n"


if __name__ == "__main__":
    print(generate(Path(sys.argv[1]),Path(sys.argv[2]),*sys.argv[3:]), end="")
