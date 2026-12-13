"""Second-kernel rendering of the discovered three-input Boolean cover."""
import json
from pathlib import Path


def formula(rows):
    clauses = []
    for row in rows:
        if len(row) != 3 or set(row) - {"0", "1", "any"}:
            raise ValueError("invalid Boolean cube")
        terms = [("~" if bit == "0" else "") + name
                 for name, bit in zip("xyz", row) if bit != "any"]
        clauses.append("(" + " /\\ ".join(terms or ["T"]) + ")")
    return " \\/ ".join(clauses or ["F"])


rows = json.loads(Path(__file__).with_name("clean_cover.json").read_text())["patterns"]
print(f"""let fenrir_cover = TAUT `({formula(rows)}) <=> ~((x /\\ y) \\/ z)`;;
let fenrir_control = can TAUT `({formula(rows[1:])}) <=> ~((x /\\ y) \\/ z)`;;
if hyp fenrir_cover = [] && not fenrir_control then
  (print_thm fenrir_cover; print_newline (); print_endline "FENRIR_HOL_PASS")
else failwith "cover or mutation";;
exit 0;;""")
