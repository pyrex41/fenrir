"""Reconstruct THORN 20's positive Horn fragment. No raw tactic text from search."""
from toolchain import require

# THORN's proof terms name rules by their alpha-normalized contrapositive.
# Accept only the supported positive rules. Rocq checks unification at each step.
RULES = {
    "((fp-seq X Z) <-- (fp-one X ra off Y) (fp-one Y rb (next off) Z))":
        (2, "eapply two"),
    "((fp-one Y X W (put Y X V)) <-- (fp-at Y Z) (fp-load Z W V))":
        (2, "eapply one"),
    "((fp-at (put Z Y X) W) <-- (fp-other Y base) (fp-at Z W))":
        (2, "eapply unchanged"),
    "((fp-pair X (put (put X ra Y) rb W)) <-- (fp-other ra rb) (fp-at X Z) "
    "(fp-load Z off Y) (fp-load Z (next off) W))":
        (4, "eapply paired"),
    "((fp-at initial ptr) <--)": (0, "reflexivity"),
    "((fp-other ra base) <--)": (0, "exact sep"),
    "((fp-other ra rb) <--)": (0, "exact diff"),
    "((fp-load ptr off lo) <--)": (0, "exact low"),
    "((fp-load ptr (next off) hi) <--)": (0, "exact high"),
}


def steps(node, indent=2):
    require(isinstance(node, list) and 0 < len(node) <= 6 and indent <= 12, "bad proof tree")
    rule, *args = node
    require(isinstance(rule, str) and rule in RULES, "unknown rule")
    arity, tactic = RULES[rule]
    if arity:
        require(len(args) == arity + 1 and args.pop(0) == "fork", "bad fork")
    require(len(args) == arity, "wrong rule arity")
    yield " " * indent + tactic + "."
    for child in args:
        yield from steps(child, indent+2)


def theorem(tree):
    require(tree[:3] == ["thorn.eR", "thorn.&r", "fork"] and len(tree) == 5, "wrong goal")
    lines = ["""From Coq Require Import ZArith.
Require Import Pair.
Open Scope Z_scope.

Theorem generic : forall base a b n, a <> b -> a <> base -> safe_same base a b n.
Proof.
  intros base a b n diff sep m r lo hi low high.
  exists (put (put r a lo) b hi). split."""]
    for pred, branch in zip(["fp-seq", "fp-pair"], tree[3:], strict=True):
        head, depth, *term = branch
        require(head == ["thorn.hypdisj", [pred, "initial",
                         ["put", ["put", "initial", "ra", "lo"], "rb", "hi"]]], "wrong witness")
        require(depth == ["thorn.depth", 6 if pred == "fp-seq" else 4], "unexpected depth")
        lines.extend(steps(term))
    lines.extend(["Qed.", "Print Assumptions generic.", ""])
    return "\n".join(lines)


def site_proof(i, words, fields):
    require(len(fields) == 4 and all(type(n) is int and 0 <= n <= 504 for n in fields),
            "missing or malformed sequent")
    x, y, z = words
    base, a, b, n = fields
    return f"""
Theorem site_{i} : certified {x:#x} {y:#x} {z:#x}.
Proof.
  exists {base}, {a}, {b}, {n}. split. reflexivity.
  split. reflexivity. split. reflexivity.
  split. apply generic; discriminate.
  apply all_states. discriminate. discriminate. apply generic; discriminate.
Qed.
Print Assumptions site_{i}.
"""
