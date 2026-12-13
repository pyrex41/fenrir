"""Check each Rocq Print Assumptions response against its reviewed statement."""
from hashlib import sha256
import json
from pathlib import Path
import re

HERE = Path(__file__).resolve().parent


def check(module, source, output):
    policy = json.loads((HERE / "assumptions.json").read_text())
    statements = re.findall(r"^Print Assumptions ([\w.]+)\.", source, re.M)
    expected = policy["modules"][module]
    if not statements or statements != list(expected):
        raise ValueError(f"{module}: audit declarations changed")
    actual = re.split(r"(?=^Closed under the global context$|^Axioms:$)", output, flags=re.M)
    if actual[0] or len(actual) != len(statements) + 1:
        raise ValueError(f"{module}: incomplete assumption audit")
    for name, block in zip(statements, actual[1:], strict=True):
        if block.strip() != policy["blocks"][expected[name]]:
            raise ValueError(f"{module}.{name}: unexpected assumptions")
    # A matching list of assumption names cannot identify the theorem body.
    if module == "DerivedPair":
        expected_digest = json.loads((HERE / "pair_evidence.json").read_text())["sha256"]["DerivedPair.v"]
    else:
        expected_digest = sha256((HERE / (module + ".v")).read_bytes()).hexdigest()
    if sha256(source.encode()).hexdigest() != expected_digest:
        raise ValueError(f"{module}: stale proof source")
    return output
