"""Regression checks for the incremental compiler proof assumption gate."""
from pathlib import Path
import sys

from assumption_check import check
from replay_derivation import MODULES


def run(dirs):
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
