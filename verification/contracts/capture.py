"""Independently reconstruct the carry term and record source dependencies."""
import json
import re
import tarfile

from toolchain import KERNEL, digest, require, sha

CARRY = "tc0.i64.add-carry"
HELPERS = {
    "sys": "reverse shen.reverse-help length shen.length-h map shen.map-h explode shen.explode-h hdstr",
    "core": "shen.+string?",
    "writer": "shen.app shen.arg->str shen.str->str",
    "track": "shen.f-error",
}


def kernel_map(kernel):
    require(sha(kernel) == KERNEL, "expected pinned ShenOSKernel 43.7 archive")
    deps = {}
    with tarfile.open(kernel) as tar:
        for file, names in HELPERS.items():
            name = f"ShenOSKernel-43.7/klambda/{file}.kl"
            body = tar.extractfile(name).read()
            lines = body.decode().splitlines()
            for fn in names.split():
                start, = [i for i, line in enumerate(lines) if line.startswith("(defun "+fn+" ")]
                end = next((i for i in range(start+1, len(lines)) if lines[i].startswith("(defun ")), len(lines))
                deps[fn] = dict(file=name, line=start+1, fileSha256=digest(body),
                                blockSha256=digest("\n".join(lines[start:end]).encode()))
    return deps


def calls(tree):
    if not isinstance(tree, list) or not tree:
        return set()
    head, *args = tree
    if head == "cond":
        return set().union(*(calls(x) for pair in args for x in pair))
    names = set() if head in ("let", "lambda", "and", "if", "or") else {head}
    return names.union(*(calls(arg) for arg in args))


def source_map(src, definitions, kernel, buri):
    lines = {m[1]: i for i, line in enumerate(src.read_text().splitlines(), 1)
             if (m := re.match(r"^\(define (\S+)", line))}
    require(list(lines) == [d[1] for d in definitions], "source and installed names disagree")
    mapped = {}
    for form in definitions:
        tag, name, params, body = form
        require(tag == "defun", "not a KLambda definition")
        mapped[name] = dict(line=lines[name], parameters=params, calls=sorted(calls(body)),
                            sha256=digest(json.dumps(form, separators=(",", ":")).encode()))
    # Specialize only the initial case split for the reachability inventory.
    # Keep the full, unspecialized definition and every other arm in the capture.
    entry = definitions[-1]
    require(entry[1] == "tc0.arithmetic" and entry[3][0] == "cond"
            and entry[3][1][0][1] == ["=", "add", entry[2][0]], "changed dispatch")
    todo = calls(["cond", entry[3][1]])
    deps = set()
    while todo:
        fn = todo.pop()
        deps.add(fn)
        if fn in mapped:
            todo.update(set(mapped[fn]["calls"]) - deps)
    helpers = kernel_map(kernel)
    syntax = (buri/"rocq/KLSyntax.v").read_text()
    primitives = set(re.findall(r'\| P\w+ => "([^"]+)"',
                                syntax.split("Definition prim_name")[1].split("Definition prim_arity")[0]))
    unknown = deps - mapped.keys() - helpers.keys() - primitives
    require(not unknown, f"unclassified calls {unknown}")
    return dict(definitions=mapped, addArm=sorted(deps & mapped.keys()),
                directPrimitives=sorted(deps & primitives), directHelpers=sorted(deps & helpers.keys()),
                kernelSources=helpers, kernelArchive=KERNEL)


def resolve(x, env):
    def go(y):
        return resolve(y, env)
    match x:
        case []: return ["nil"]
        case {"integer": n}: return ["num", n]
        case ["cond", *pairs]: return ["cond", [[go(c), go(b)] for c, b in pairs]]
        case ["let", v, a, b]: return ["let", v, go(a), resolve(b, env + [v])]
        case ["if", c, a, b]: return ["if", go(c), go(a), go(b)]
        case ["and", a, b]: return ["and", go(a), go(b)]
        case [str(f), *args] if f not in env: return ["call", f, list(map(go, args))]
        case "true" | "false": return ["bool", x]
        case str(): return ["var" if x in env else "sym", x]
        case _: raise ValueError(x)


def check_capture(path, witness):
    raw = json.loads(path.read_text())
    pairs = json.loads(path.with_suffix(".json.carry").read_text())
    case = dict(pairs)
    require(len(pairs) == len(case), "duplicate carry field")
    require(raw["witness"] == witness, "wrong 9 + 1 witness")
    require(raw["positive"] == raw["negative"] == ["trap", "overflow"], "overflow witness")
    (_, name, params, body), = [d for d in raw["definitions"] if d[1] == CARRY]
    require(case["raw"][1] == [[name, params, resolve(body, params)]], "wrong installed carry term")
    require(case["raw-result"] == ["rejected", "body-shape"]
            and case["stale"] == ["rejected", "stale-program"]
            and case["no-measure"] == ["rejected", "missing-measure"]
            and case["result"][-1] == ["strict decrease"] * 5 + ["unreachable for proper digits"],
            "unexpected obligations or control")
    return raw, case
