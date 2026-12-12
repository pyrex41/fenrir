"""Repeat sequent and THORN search on retained words. No linking or Rocq invocation."""
from copy import deepcopy
import json
import os
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parents[2]/"verification/theorems"
sys.dont_write_bytecode = True
sys.path.insert(0, str(HERE))
from check import produce, require, sha, theorem, site_proof


def replay(kernel, out):
    receipt = json.loads((HERE/"proof.json").read_bytes())
    for name, expected in receipt["sources"].items():
        require(sha(HERE/name) == expected, "changed proof source "+name)
    for name in ["Sites.v", "result.json"]:
        require(sha(HERE/name) == receipt["outputs"][name], "changed evidence "+name)
    recorded = receipt["sites"]
    require(len(recorded) == 10, "incomplete site list")
    cases = [{"words": site["words"]} for site in recorded]
    # Exercise the full positive imm7 range, including destination two
    # aliasing the base, which does not affect the second scalar address.
    for i in range(1, 64):
        cases.append({"words": [0xf9400000 + 1024*i + 30, 0xf9400000 + 1024*(i+1),
                                0xa9400000 + 32768*i + 30]})
    for site in recorded:
        for bit in range(96):
            words = site["words"].copy()
            words[bit//32] ^= 1 << (bit % 32)
            cases.append({"words": words})
    jit = Path(os.environ["FENRIR_SHEN_JIT"]).resolve()/"bin/shen-jit"
    proof = produce(kernel, jit, cases, out)
    require(all(case["fields"] == [0, 30, 0, 8*i] for i, case in enumerate(cases[10:73], 1)),
            "valid offset rejected")
    require(all(case["fields"] == [] for case in cases[73:]), "bit flip escaped")
    fields, expected = json.loads((HERE/"result.json").read_bytes())
    require(proof == expected and fields == [s["fields"] for s in cases[:10]] + [[]]*8,
            "different proof search")
    script = theorem(proof)
    for i, site in enumerate(recorded):
        require(cases[i]["fields"] == site["fields"], "different sequent")
        script += site_proof(i, site["words"], site["fields"])
    require(script == (HERE/"Sites.v").read_text(), "different proof reconstruction")
    for bad in ["witness", "rule"]:
        forged = deepcopy(proof)
        if bad == "witness":
            forged[3][0][1][-1][-1] = "lo"
        else:
            forged[3][2] = "unchecked"
        try:
            theorem(forged)
        except ValueError:
            continue
        raise ValueError("accepted forged "+bad)
    print("Reproduced THORN tree and site scripts, checked 63 offsets and rejected 960 mutations")


if __name__ == "__main__":
    with TemporaryDirectory() as work:
        replay(Path(sys.argv[1]).resolve(), Path(work))
