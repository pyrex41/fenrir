"""Count generated AArch64 instructions for the mixed stream in a Linux control."""
from pathlib import Path
import json
import os
import runpy
import sys

sys.dont_write_bytecode=True
from measure import ROOT, command, sha, linux, instrument, summarize, SHARED, JIT

STREAM=ROOT/"benchmarks/framed-log"
sys.path.insert(0,str(STREAM))
write_workload=runpy.run_path(str(STREAM/"measure.py"))["write_workload"]


def main(out,comparison=None):
    out.mkdir(parents=True)
    image=command("docker","image","inspect","--format","{{.Id}}",os.environ["FENRIR_SOLO5_IMAGE"]).strip()
    expected=write_workload(out/"corpus","mixed")
    env=dict(os.environ,FENRIR_NATIVE_BUILD="1",FENRIR_NATIVE_BACKEND="shen",
             FENRIR_SCAN="checked",FENRIR_SPAN_LOOP="ordinary",FENRIR_REUSE="legacy",FENRIR_RC_CHECK="0")
    modes=("rc","gc","c")
    if comparison:
        modes=("ordinary","combined","c")
        report=json.loads((comparison/"report.json").read_bytes())
        if image!=report["image"] or sha(out/"corpus")!=report["files"]["mixed.input"]:
            raise ValueError("mismatched comparison")
        for name in ("fold/artifact.json","ordinary.s","selected.s"):
            if sha(comparison/name)!=report["files"][name]:
                raise ValueError("different timed input "+name)
        (out/"artifact").write_bytes((comparison/"fold/artifact.json").read_bytes())
    else:
        command("sh",ROOT/"frontend/fenrir.sh","emit","stream.fen",out/"artifact",cwd=STREAM,env=env)
    names={f["id"]:f["name"] for f in json.loads((out/"artifact").read_bytes())["functions"]}
    inputs=[STREAM/n for n in ("stream.fen","processor.fen","stream-main.c","stream-darwin.c",
                              "stream-io.h","reference.c","build-stream.mjs","measure.py")]
    inputs.extend([Path(__file__).resolve(),ROOT/"benchmarks/attribution/blocks.py",ROOT/"benchmarks/region/measure.py"])
    report=dict(image=image,jit=sha(JIT),cpu=SHARED["benchmark_cpu"](),builds={},
                sources={**SHARED["shared_inputs"](),**{str(p.relative_to(ROOT)):sha(p) for p in inputs}})
    if comparison:
        report["comparison"]=sha(comparison/"report.json")
    for mode in modes:
        layout="rc" if mode in ("ordinary","combined") else mode
        d=out/mode
        d.mkdir()
        (d/"corpus").write_bytes((out/"corpus").read_bytes())
        if comparison and mode!="c":
            name="selected.s" if mode=="combined" else "ordinary.s"
            (d/"program.s").write_bytes((comparison/name).read_bytes())
        elif mode!="c":
            command("node",STREAM/"build-stream.mjs",out/"artifact",d/"program.s","solo5-arm64-spt",
                    env=dict(env,FENRIR_MEMORY=mode))
        linux(d,image,'''
cd /work
if test "$1" = c; then
  cc -O2 -S /src/benchmarks/framed-log/reference.c -o program.s
fi
cc --version | head -1 >cc.txt
''',mode)
        raw=(d/"program.s").read_text()
        code,blocks=instrument(raw,names)
        (d/"count.s").write_text(code)
        (d/"counters.c").write_text('''#include <stdio.h>
unsigned long hits[BLOCKS];
__attribute__((destructor)) static void report(void) {
    for (int i = 0; i < BLOCKS; i++) fprintf(stderr, "%lu\\n", hits[i]);
}
''')
        linux(d,image,'''
b=/src/benchmarks/framed-log
r=/src/runtime/native
n=$2
if test "$1" = c; then
  set --
else
  mode=$1
  set -- "$b/stream-main.c" "$r/heap.c" "$r/managed.c"
  if test "$mode" = rc; then set -- -DFEN_MEM_RC "$@"; fi
fi
cc -no-pie -O2 -I"$r" -DBLOCKS="$n" count.s counters.c "$b/stream-darwin.c" "$@" -o count
./count 8192 <corpus >summary 2>hits
objdump -d count >count.dis
''',layout,str(len(blocks)))
        if (d/"summary").read_bytes()!=expected:
            raise ValueError("output mismatch")
        # The RC emitter uses FL... for labels inside a function's fast path.
        # They retain the enclosing function, like L... labels in ordinary code.
        current="entry"
        for i,(label,insns) in enumerate(blocks):
            if not label.startswith("FL"):
                current=label
            blocks[i]=(current,insns)
        row=summarize(blocks,list(map(int,(d/"hits").read_text().splitlines())))
        report["builds"][mode]=row
        row["files"]={p.name:sha(p) for p in sorted(d.iterdir())}
        print(mode,row["instructions"],sorted(((r["instructions"],k) for k,r in row["functions"].items()),reverse=True)[:6],flush=True)
    report.update(artifact=sha(out/"artifact"),corpus=sha(out/"corpus"),compiler=(d/"cc.txt").read_text().strip())
    (out/"counts.json").write_text(json.dumps(report,sort_keys=True,indent=2)+"\n")


if __name__=="__main__":
    main(*(Path(arg).resolve() for arg in sys.argv[1:]))
