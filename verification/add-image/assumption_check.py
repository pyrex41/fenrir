"""Check each Rocq Print Assumptions response against its reviewed statement."""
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
    return output
