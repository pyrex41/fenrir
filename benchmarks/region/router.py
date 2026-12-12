"""Count RC router and C instructions outside production timing on ARM64 Linux."""
from pathlib import Path
import json
import sys

sys.dont_write_bytecode=True
from measure import ROOT, sha, linux, instrument, summarize


def main(source,d):
    report=json.loads((source/"report.json").read_bytes())
    d.mkdir(parents=True)
    for name in ("router.s","router-loop.h","corpus.h","artifact","reference.c"):
        if sha(source/name)!=report["sha256"][name]:
            raise ValueError("different router build "+name)
        (d/name).write_bytes((source/name).read_bytes())
    (d/"driver.c").write_text('''#define _POSIX_C_SOURCE 200809L
#include "heap.h"
#define fenrir_entry http_benchmark_entry
#include "/src/benchmarks/attribution/timed.c"
#include "router-loop.h"
''')
    image=report["container"]
    linux(d,image,'cc -O2 -S -I/src/runtime/native reference.c -o c.s; cc --version | head -1 >compiler')
    names={f["id"]:f["name"] for f in json.loads((d/"artifact").read_bytes())["functions"]}
    result=dict(base=sha(source/"report.json"),image=image,compiler=(d/"compiler").read_text().strip(),counts={})
    for name in ("router","c"):
        code,blocks=instrument((d/(name+".s")).read_text(),names)
        (d/"count.s").write_text(code)
        linux(d,image,'''
r=/src/runtime/native
size=$2
if test "$1" = router; then
  set -- -DFEN_MEM_RC "$r/heap.c" "$r/managed.c"
else set --; fi
cc -O2 -I"$r" -no-pie -DBLOCKS="$size" count.s driver.c "$@" -o count
./count 1 >hits
''',name,str(len(blocks)))
        first,*hits=(d/"hits").read_text().splitlines()
        if int(first.split()[0])!=report["heads_per_round"]:
            raise ValueError("wrong completed work")
        row=summarize(blocks,list(map(int,hits)))
        result["counts"][name]=row
        print(name,row["instructions"],sorted(((v["instructions"],k) for k,v in row["functions"].items()),reverse=True)[:9],flush=True)
    result["files"]={str(p):sha(p) for p in [Path(__file__).resolve().relative_to(ROOT),
        Path("benchmarks/attribution/timed.c"),Path("benchmarks/attribution/blocks.py")]}
    (d/"counts.json").write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")


if __name__=="__main__":
    main(*(Path(arg).resolve() for arg in sys.argv[1:]))
