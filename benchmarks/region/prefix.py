"""Compare validated byte comparisons against the exact installed router and C guests."""
import itertools
import json
from pathlib import Path
import random
import shutil
import sys

sys.dont_write_bytecode=True
from measure import JIT, ROOT, SHARED, command, docker, interval, linux, sha


def main(source,d):
    report=json.loads((source/"report.json").read_bytes())
    image=report["container"]
    if report["target"]!="solo5-arm64-spt" or report["guest_cpu"]!=SHARED["benchmark_cpu"]():
        raise ValueError("different execution target")
    d.mkdir(parents=True)
    for name in ("router.s","router-loop.h","corpus.h","artifact","main.c","fenrir.spt","c.spt"):
        shutil.copy2(source/name,d/("ordinary.s" if name=="router.s" else name))
        if sha(d/("ordinary.s" if name=="router.s" else name))!=report["sha256"][name]:
            raise ValueError("different router build "+name)
    command(JIT,"script",ROOT/"backends/arm64/byte-prefix.shen",JIT.parents[1]/"lib",d/"artifact",d/"proposal.json")
    command("node",ROOT/"tools/aarch64/check-prefix.mjs","select",d,report["target"],"required")
    linux(d,image,'''
export PATH=/opt/solo5-install/bin:$PATH FENRIR_MEMORY=rc FENRIR_SOLO5_MAIN=/work/main.c
sh /src/tools/aarch64/link-spt.sh selected.s selected.spt
''')
    names=("fenrir","selected","c")
    orders=list(itertools.permutations(names))*4
    random.Random(1147).shuffle(orders)
    rounds=report["rounds"]
    commands=[(m,rounds) for order in [names,*orders] for m in order]
    lines=docker(d,image,"run","spt",*(str(x) for pair in commands for x in pair)).splitlines()
    rows=[]
    for (variant,n),line in zip(commands,lines,strict=True):
        count,ns=map(int,line.split())
        if count!=n*report["heads_per_round"] or ns<=0:
            raise ValueError((variant,line))
        rows.append(dict(name=variant,rounds=n,ns=ns,result=count))
    pairs=[{r["name"]:r["ns"] for r in rows[i:i+3]} for i in range(3,len(rows),3)]
    ratios={m:interval([p["selected"]/p[m] for p in pairs]) for m in ("fenrir","c")}
    result=dict(base=sha(source/"report.json"),image=image,cpu=report["guest_cpu"],jit=sha(JIT),
                script=sha(Path(__file__)),samples=rows,ratios=ratios,
                files={p.name:sha(p) for p in sorted(d.iterdir()) if p.is_file()})
    (d/"times.json").write_text(json.dumps(result,sort_keys=True,indent=2)+"\n")
    print(ratios)


if __name__=="__main__":
    main(*(Path(arg).resolve() for arg in sys.argv[1:]))
