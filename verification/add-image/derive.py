"""Replay the inert THORN word proofs in a fixed conditional Rocq theorem."""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def term(t):
    match t:
        case "gpr":
            return "D"
        case ["sp", f]:
            return f"(proj1 (valid_fields _ {term(f)}))"
        case ["idle", q]:
            return f"(proj2 (proj2 {term(q)}))"
        case "given":
            return "F"
        case "first":
            return "W1"
        case "second":
            return "W2"
        case "tlo":
            return "T1"
        case "thi":
            return "T2"
        case ["clear", f]:
            return f"(cleared_fields _ {term(f)})"
        case ["plain", f]:
            return f"(proj1 (proj2 (valid_fields _ {term(f)})))"
        case ["quiet", f]:
            return f"(proj1 (proj2 (proj2 (valid_fields _ {term(f)}))))"
        case ["aligned", w]:
            return f"(aligned_word _ _ _ {term(w)})"
        case _:
            raise ValueError("unrecognized premise")


def replay(tree):
    require(len(tree) == 4 and tree[0] == "linked", "pair shape")
    state = ["state", "r", "initial", "m"]
    lines = []
    for edge, address, reg in zip(tree[1:3], ["low", "high"], ["r1", "r30"], strict=True):
        require(len(edge) == 4 and edge[0] == "write", "write shape")
        _, before, after, proof = edge
        require(before == state, "stale input")
        state = ["state", "r", "cleared", ["put", state[3], [address, "p"], [reg, "r"]]]
        require(after == state, "wrong output")
        require(len(proof) == 6 and proof[0] == "step", "word proof")
        args = "|".join("exact " + term(x) for x in proof[1:])
        lines.append(f"    - eapply step_word; [{args}].")
    match tree[3]:
        case ["run", ["store", fields, aligned], kind, sp, idle]:
            run = "|".join("exact " + term(x) for x in (kind, sp, idle))
            access = f"(proj2 (proj2 (proj2 (valid_fields _ {term(fields)}))))"
        case _:
            raise ValueError("run proof")
    goal = (HERE / "pair_goal.v.in").read_text()
    return goal + """Proof.
  intros F D W1 W2 (T1&T2) t.
  assert (Steps:linked_steps l mapping rs ram d t t (saved_ram mapping rs ram)).
  { eexists. split.
""" + "\n".join(lines) + f"""
  }}
  split;[exact Steps|]. eapply linked_run; [exact Steps| |{run}].
  apply can_store; [exact {access}|exact {term(aligned)}].
Qed.
Print Assumptions derived_pair.
"""


if __name__ == "__main__":
    bare, diagnostic, conditional = json.loads(Path(sys.argv[1]).read_text())
    Path(sys.argv[2]).write_text(replay(conditional))
