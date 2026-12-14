#!/usr/bin/env python3
"""Preflight the Decimal replay inputs without invoking Rocq or Docker.

This records generated sources and the inherited proof objects used by
the Decimal loader, including the relocated scan proofs.  A snapshot can be
exported once from a qualified build and checked before convenience replays.
"""
import argparse
import hashlib
import json
import re
from pathlib import Path

import check_decimal

HERE = Path(__file__).resolve().parent


def digest(path):
    h = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1 << 20), b""):
            h.update(block)
    return h.hexdigest()


def dependencies(source):
    source = re.sub(r"\(\*.*?\*\)", " ", source, flags=re.S)
    for match in re.finditer(r"\bRequire\s+(?:(?:Import|Export)\s+)?([\w.\s]+?)\.(?=\s|$)", source):
        yield from match[1].split()


def preflight(native, replay):
    sources = check_decimal.inputs(native)
    declared = list(check_decimal.MODULES)
    if len(set(declared)) != len(declared) or set(sources) != set(declared):
        raise SystemExit("replay order must include every generated source exactly once")
    if not (replay / "Link.vo").is_file() or not (replay / "join.sh").is_file():
        raise SystemExit("missing replay dependencies")

    position = {name: i for i, name in enumerate(declared)}
    order_errors = []
    for name in declared:
        for dep in dependencies(sources[name]):
            if dep in position and position[dep] >= position[name]:
                order_errors.append(f"{name} requires {dep} after it")
    if order_errors:
        raise SystemExit("dependency order errors:\n" + "\n".join(order_errors))

    inherited = {}
    for obj in sorted(replay.glob("*.vo")):
        if obj.stem not in position:
            inherited[obj.name] = digest(obj)
    manifest = {
        "format": "fenrir-decimal-preflight/1",
        "join": digest(replay / "join.sh"),
        "driver": {p.name: digest(p) for p in (
            HERE / "assumption_check.py", HERE / "assumptions.json",
            HERE / "check_decimal.py", HERE / "decimal_scan.py", HERE / "decimal_body.py",
            HERE / "decimal_reporter.py", HERE / "decimal_parser.py",
            HERE / "decimal_spill.py", HERE / "decimal_options.py",
            HERE.parent / "contracts" / "toolchain.py")},
        "native_json": digest(native / "native.json"),
        "sources": {name: hashlib.sha256(text.encode()).hexdigest()
                    for name, text in sorted(sources.items())},
        "inherited_objects": inherited,
        "modules": declared,
    }
    return manifest


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("native", type=Path,
                        help="qualified native build containing native.json")
    parser.add_argument("replay", type=Path,
                        help="compare_option_replay directory")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--export", type=Path, help="write a preflight snapshot")
    group.add_argument("--verify", type=Path, help="verify an existing snapshot")
    args = parser.parse_args()
    manifest = preflight(args.native.resolve(), args.replay.resolve())
    if args.export:
        args.export.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
        print(f"wrote {args.export}")
    else:
        expected = json.loads(args.verify.read_text())
        if expected != manifest:
            raise SystemExit("preflight snapshot mismatch")
        print("Decimal replay inputs and dependency order match snapshot")


if __name__ == "__main__":
    main()
