"""Synthesize Boolean functions from complete finite observations.

Return Rocq definitions only. The consumer must supply an independent spec.
"""
from itertools import product
from discover import discover, verify


def synthesize(n, width, table):
    if type(n) is not int or not 1 <= n <= 6 or type(width) is not int or not 1 <= width <= 8:
        raise ValueError("UNKNOWN dimensions")
    if set(table) != set(product((0, 1), repeat=n)):
        raise ValueError("incomplete domain")
    if any(type(y) is not tuple or len(y) != width or
           any(type(bit) is not bool for bit in y) for y in table.values()):
        raise ValueError("invalid output")
    results = []
    for i in range(width):
        column = {x: y[i] for x, y in table.items()}
        # An identically false bit has a canonical empty disjunction.
        cubes = discover(n, lambda *x: column[x])["patterns"] if any(column.values()) else []
        evidence = verify(column, cubes)
        evidence["candidates"] = 3**n if cubes else 0
        results.append(evidence)
    return results


def definitions(n, results):
    args = " ".join(f"x{i}" for i in range(n))

    def combine(op, terms, unit):
        result = unit
        for term in reversed(terms):
            result = f"({op} {term} {result})"
        return result

    def clause(pattern):
        if len(pattern) != n or set(pattern) - {"0", "1", "any"}:
            raise ValueError("invalid pattern")
        terms = [f"x{i}" if bit == "1" else f"(negb x{i})"
                 for i, bit in enumerate(pattern) if bit != "any"]
        return combine("andb", terms, "true")

    lines = []
    for i, result in enumerate(results):
        expr = combine("orb", [clause(p) for p in result["patterns"]], "false")
        lines.append(f"Definition bit{i} ({args} : bool) : bool :=\n  {expr}.\n")
    return "".join(lines)
