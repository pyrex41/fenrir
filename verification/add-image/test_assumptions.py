"""Regression checks for the incremental compiler proof assumption gate."""
from hashlib import sha256
import json
from pathlib import Path
import sys

from assumption_check import check
from replay_derivation import MODULES


def registered_sources(rows):
    """Check the subset with explicit source digests in the obligation register."""
    seen = set()
    for row in rows:
        if "sha256" not in row:
            continue
        source = row["source"]
        if source in seen or source not in {name + ".v" for name in MODULES}:
            raise ValueError(f"duplicate or unregistered source: {source}")
        if sha256(Path(__file__).with_name(source).read_bytes()).hexdigest() != row["sha256"]:
            raise ValueError(f"stale obligation digest: {source}")
        seen.add(source)
    return seen


def run(dirs):
    register = Path(__file__).with_name("clean_obligations.json")
    rows = json.loads(register.read_text())["obligations"]
    bound = registered_sources(rows)
    for source in sorted(bound):
        try:
            registered_sources([{"source": source, "sha256": "0" * 64}])
        except ValueError as err:
            if str(err) != f"stale obligation digest: {source}":
                raise
        else:
            raise AssertionError(f"stale digest accepted for {source}")
    print(f"{len(bound)} registered digests verified and stale replacements rejected")

    seen = set()
    for folder in dirs:
        for p in sorted(folder.glob("*.audit")):
            name = p.stem
            if name not in MODULES:
                continue
            source = p.with_suffix(".v").read_text()
            output = p.read_text()
            check(name, source, output)
            for altered, audit in [(source, output + "ready_after : forall t, True\n"),
                                   (source, ""), (source + "\nPrint Assumptions extra.", output)]:
                try:
                    check(name, altered, audit)
                except ValueError:
                    continue
                raise AssertionError(f"unexpected acceptance in {name}")
            try:
                check(name, "Goal False. Admitted.\n" + source, output)
            except ValueError as err:
                if str(err) != f"{name}: stale proof source":
                    raise
            else:
                raise AssertionError(f"stale proof accepted in {name}")
            seen.add(name)
    if seen != set(MODULES):
        raise ValueError(f"missing modules: {set(MODULES) - seen}")
    print(f"{len(seen)} module audits verified, four mutations rejected per module")


if __name__ == "__main__":
    run([Path(arg) for arg in sys.argv[1:]])
