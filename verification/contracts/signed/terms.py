"""Extend the exact captured terms with sub-borrow and signed bounds."""
from capture import resolve
from render import expr, seq, text


def render(definitions):
    output = ["Require Import Machine."]
    for name, ident in [("sub-borrow", "borrow"), ("max-mag", "upper"), ("min-mag", "lower"),
                        ("fits?", "fits"), ("checked", "checked")]:
        (_, fn, params, body), = [d for d in definitions if d[1] == "tc0.i64." + name]
        output += [f"Definition {ident}_name := {text(fn)}.",
                   f"Definition {ident}_params : list name := {seq(params)}.",
                   f"Definition {ident}_body := {expr(resolve(body, params))}."]
    return "\n".join(output)+"\n"
