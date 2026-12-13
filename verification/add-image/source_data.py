"""Serialize literal source bytes and artifact fields without interpreting expressions."""
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]/"contracts"))
from render import seq, text
from toolchain import require


def literal(x):
    if type(x) is list:
        return "(values "+seq(x,literal)+")"
    if type(x) is str:
        return "(VStr "+text(x)+")"
    raise ValueError("bad artifact field")


def data(source, artifact):
    f, = artifact["functions"]
    pos, = [r for r in artifact["source_map"] if r["id"]=="10"]
    require(artifact["entry"] == f["name"] and artifact["input_schema"]["type"] == f["argument_type"],
            "mismatched signature")
    signature = [f[n] for n in ("name","id","parameter_id","argument_type","result_type","effects")]
    return ("Require Import Machine Lists.\n"
            "Definition source_bytes : text := "+seq(source,lambda i:str(i)+"%N")+".\n"
            "Definition signature := "+literal(signature)+".\n"
            "Definition expression := "+literal(f["body"])+".\n"
            "Definition position := "+literal([pos[k] for k in ("file","line","column","id")])+".\n")


if __name__ == "__main__":
    print(data(Path(sys.argv[1]).read_bytes(),json.loads(Path(sys.argv[2]).read_text())),end="")
