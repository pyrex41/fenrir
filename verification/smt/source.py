"""Symbolic evaluation of a Fenrir artifact's scalar fragment, following the Shen model.

The rules mirror models/tc0/i64.shen and models/tc1/handler-machine.shen: arithmetic is
on mathematical integers and traps with Overflow when the result does not fit I64;
division truncates toward zero and traps with DivZero before any overflow check;
operands are evaluated left to right. Integers are computed in bit-vectors wide enough
to hold the exact result, then range-checked.

Scope: int, bool, unit, var, let, if, tuple, project, direct call, emit of an I64, and
the primitives add sub mul div neg eq lt le gt ge not. Anything else is unsupported.
"""
import z3

from arm64 import Unsupported, bv

OVERFLOW, DIV_ZERO = 1, 2


def fits(exact):
    """An exact result of width > 64 is representable as I64."""
    low = z3.Extract(63, 0, exact)
    return z3.SignExt(exact.size() - 64, low) == exact


class Evaluator:
    def __init__(self, artifact, feasible, max_depth=64):
        self.functions = {f["name"]: f for f in artifact["functions"]}
        self.feasible = feasible
        self.max_depth = max_depth
        self.outcomes = []      # (conditions, ("ok", value) | ("trap", code, node), events)

    def run(self, entry, argument):
        function = self.functions[entry]
        self.result_type = function["result_type"]
        env = {function["parameter_id"]: argument}
        self.eval(function["body"], env, ([], []), 0, self.finish)
        return self.outcomes

    def finish(self, value, state):
        conditions, events = state
        if isinstance(value, z3.BoolRef):
            value = z3.If(value, bv(1), bv(0))
        elif not isinstance(value, z3.BitVecRef):
            raise Unsupported(f"result of type {self.result_type}")
        self.outcomes.append((conditions, ("ok", value), events))

    def trap(self, code, node, state):
        conditions, events = state
        self.outcomes.append((conditions, ("trap", code, node), events))

    def branch(self, condition, state, when_true, when_false):
        conditions, events = state
        for c, k in ((condition, when_true), (z3.Not(condition), when_false)):
            if self.feasible(conditions + [c]):
                k((conditions + [c], list(events)))

    def checked(self, exact, node, state, k):
        """Continue with the I64 value of `exact`, or trap with Overflow if it does not fit."""
        self.branch(fits(exact), state,
                    lambda s: k(z3.Extract(63, 0, exact), s),
                    lambda s: self.trap(OVERFLOW, node, s))

    def eval_list(self, expressions, env, state, depth, k, done=()):
        if not expressions:
            return k(list(done), state)
        self.eval(expressions[0], env, state, depth,
                  lambda v, s: self.eval_list(expressions[1:], env, s, depth, k, done + (v,)))

    def eval(self, e, env, state, depth, k):
        kind, node = e[0], e[1]
        if kind == "int":
            return k(bv(int(e[2])), state)
        if kind == "bool":
            return k(z3.BoolVal(bool(e[2])), state)
        if kind == "unit":
            return k(None, state)
        if kind == "var":
            return k(env[e[2]], state)
        if kind == "let":
            return self.eval(e[3], env, state, depth,
                             lambda v, s: self.eval(e[4], {**env, e[2]: v}, s, depth, k))
        if kind == "if":
            return self.eval(e[2], env, state, depth,
                             lambda c, s: self.branch(c, s,
                                                      lambda t: self.eval(e[3], env, t, depth, k),
                                                      lambda f: self.eval(e[4], env, f, depth, k)))
        if kind == "tuple":
            return self.eval_list(e[2:], env, state, depth, k)
        if kind == "project":
            return self.eval(e[2], env, state, depth, lambda v, s: k(v[int(e[3])], s))
        if kind == "prim":
            return self.eval_list(e[3:], env, state, depth,
                                  lambda vs, s: self.primitive(e[2], node, vs, s, k))
        if kind == "call":
            if e[2] not in self.functions:
                raise Unsupported(f"call to {e[2]}")
            if depth >= self.max_depth:
                raise Unsupported("call depth bound reached (recursion)")
            callee = self.functions[e[2]]
            return self.eval(e[3], env, state, depth,
                             lambda v, s: self.eval(callee["body"], {callee["parameter_id"]: v},
                                                    s, depth + 1, k))
        if kind == "emit":
            def emitted(v, s):
                if not isinstance(v, z3.BitVecRef):
                    raise Unsupported("emit of a value that is not an I64")
                conditions, events = s
                label = f'emit "{e[2]}": '.encode()
                k(None, (conditions, events + [("text", label), ("i64", v), ("text", b"\n")]))
            return self.eval(e[3], env, state, depth, emitted)
        raise Unsupported(f"expression form {kind}")

    def primitive(self, op, node, values, state, k):
        if op == "not":
            return k(z3.Not(values[0]), state)
        if op == "neg":
            return self.checked(-z3.SignExt(1, values[0]), node, state, k)
        a, b = values
        if op == "eq":
            return k(a == b, state)
        if op in ("lt", "le", "gt", "ge"):
            return k({"lt": a < b, "le": a <= b, "gt": a > b, "ge": a >= b}[op], state)
        if op == "add":
            return self.checked(z3.SignExt(1, a) + z3.SignExt(1, b), node, state, k)
        if op == "sub":
            return self.checked(z3.SignExt(1, a) - z3.SignExt(1, b), node, state, k)
        if op == "mul":
            return self.checked(z3.SignExt(64, a) * z3.SignExt(64, b), node, state, k)
        if op == "div":
            quotient = z3.SignExt(1, a) / z3.SignExt(1, b)      # signed, truncating, exact in 65 bits
            return self.branch(b == 0, state,
                               lambda s: self.trap(DIV_ZERO, node, s),
                               lambda s: self.checked(quotient, node, s, k))
        raise Unsupported(f"primitive {op}")
