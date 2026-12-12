"""Compare a generated pure program with the executable Shen model and both native layouts."""
import json
import os
from pathlib import Path
import random
import re
import sys
sys.dont_write_bytecode=True
from measure import command, emit, linux, sha, ROOT, HERE, JIT, TARGETS, SHARED

SEED=1763
MASK=(1<<64)-1
PREFIX=r'''
(datatype Stack Bottom (Push I64 Stack))
(define rotate {(Tuple I64 I64 I64 I64) --> I64}
  n a b c -> (if (= n 0) (- (+ a b) c) (rotate (- n 1) b c a)))
(define fill {(Tuple I64 Stack) --> Stack}
  n stack -> (if (= n 0) stack (fill (- n 1) (Push n stack))))
(define total {Stack --> I64}
  stack -> (match stack (Bottom -> 0) ((Push n rest) -> (+ n (total rest)))))
(define descend {I64 --> I64}
  n -> (if (= n 0) 0 (+ 1 (descend (- n 1)))))
(define main {I64 --> I64} x ->
'''


def program(rng):
    cases={
        0:"(/ 1 x)", 1:"(bytes-index \"AB\" (- x 2))", 2:"(bytes-index \"AB\" x)",
        3:"(rotate 23 x 7 13)", 4:"(total (fill 190 Bottom))", 5:"(descend 600)",
        6:'(bytes-length (bytes-concat "abcdefghijklmnopqrst" "abcdefghijklmnopqrst"))',
        7:'(if (= (bytes-concat "hello" "world") "helloworld") x 0)',
        8:'(bytes-index (bytes-concat "0123456789abcdef" "0123456789abcdef") 31)',
        9:"(+ (bytes-index \"\" x) (/ 1 (- x 9)))",
        10:"(+ (/ 1 (- x 10)) (bytes-index \"\" x))",
        -1:"(/ x -1)", "(- 0 2)":"(if (= (- x (* 2 (/ x 2))) 1) 1 0)",
    }
    for n in range(11,27):
        term="x"
        for _ in range(4):
            op=rng.choice(["+","-","*","/"])
            term=f"({op} {term} {rng.randrange(1,16)})"
        cases[n]=term
    body="(if (< x 0) (/ x -1) (+ x 1))"
    for n,term in reversed(list(cases.items())):
        body=f"(if (= x {n}) {term}\n    {body})"
    return PREFIX+body+")\n"


def main(out):
    out.mkdir(parents=True)
    rng=random.Random(SEED)
    xs=list(range(-5,28))+[-(1<<63),-(1<<63)+1,(1<<63)-2,(1<<63)-1]
    xs.extend(rng.randrange(-(1<<63),1<<63) for _ in range(32))
    check(out,xs,program(rng),{"Overflow","DivZero","Bounds"},prepare,SEED)


def prepare(d,entry,target):
    emit(d,entry)
    return ("ordinary","region","fallback","gc")


def check(out,xs,source,traps,generate,seed):
    (out/"probe.fen").write_text(source)
    (out/"inputs.json").write_text(json.dumps(list(map(str,xs))))
    header="static const int64_t inputs[] = {"+",".join(f"(int64_t)0x{x&MASK:016x}ULL" for x in xs)+"};"
    probe=(HERE/"probe.c").read_text().replace('#include "inputs.h"',header).replace('../../runtime/native/heap.h','heap.h')
    (out/"probe.c").write_text(probe)
    env=dict(os.environ,FENRIR_NATIVE_BUILD="1",FENRIR_NATIVE_BACKEND="shen",FENRIR_RC_CHECK="0")
    command("sh",ROOT/"frontend/fenrir.sh","emit","probe.fen","artifact",cwd=out,env=env)
    command(JIT,"script",HERE/"model.shen",JIT.parents[1]/"lib",ROOT,out/"artifact",out/"inputs.json",out/"model")
    rows=json.loads((out/"model").read_bytes())
    want=[(0,int(v[1])&MASK) if t=="Ok" and v[0]=="int" else
          ({"Overflow":1,"DivZero":2,"Bounds":4}[v],0) for t,v in rows]
    if len(want)!=len(xs) or set(v for t,v in rows if t!="Ok")!=traps or not any(t=="Ok" for t,v in rows):
        raise ValueError("incomplete model coverage")
    print("model",len(xs),"cases",flush=True)
    image=command("docker","image","inspect","--format","{{.Id}}",os.environ["FENRIR_SOLO5_IMAGE"]).strip()
    report=dict(image=image,seed=seed,jit=sha(JIT),cpu=SHARED["benchmark_cpu"](),cases=len(xs),builds={},
                inputs={n:sha(out/n) for n in ("artifact","probe.c","inputs.json","model","probe.fen")})
    baseline=None
    for key,entry in TARGETS.items():
        target="macos-arm64" if key=="mac" else "solo5-arm64-spt"
        d=out/key
        d.mkdir()
        (d/"artifact").write_bytes((out/"artifact").read_bytes())
        (d/"probe.c").write_bytes((out/"probe.c").read_bytes())
        for variant,layout in [("ordinary","rc"),("gc","gc")]:
            command("sh",ROOT/"harness/emit-arm64.sh",target,d/"artifact",d/(variant+".s"),
                    "--application",env=dict(env,FENRIR_MEMORY=layout))
        for variant in generate(d,entry,target):
            if key=="mac":
                runtime=ROOT/"runtime/native"
                flags=[] if variant=="gc" else ["-DFEN_MEM_RC"]
                command("clang","-arch","arm64","-O2","-I",runtime,*flags,"probe.c",variant+".s",
                        runtime/"heap.c",runtime/"managed.c","-o",variant,cwd=d)
                text=command(d/variant)
            else:
                text=linux(d,image,'''
export PATH=/opt/solo5-install/bin:$PATH FENRIR_SOLO5_MAIN=/work/probe.c
export FENRIR_MEMORY=rc
if test "$1" = gc; then export FENRIR_MEMORY=gc; fi
sed 's@"heap.h"@"/src/runtime/native/heap.h"@' probe.c >driver.c
export FENRIR_SOLO5_MAIN=/work/driver.c
sh /src/tools/aarch64/link-spt.sh "$1.s" "$1"
solo5-spt "$1" --solo5:quiet
''',variant)
            (d/(variant+".txt")).write_text(text)
            # Native trap sites end in a newline before the row terminator.
            lines=iter(text.splitlines())
            for x,expected in zip(xs,want,strict=True):
                line=next(lines)
                status,value,location=line.split(" ",2)
                if (int(status),int(value,16))!=expected or bool(location)!=bool(expected[0]):
                    raise ValueError((key,variant,x,line,expected))
                if expected[0] and (not re.fullmatch(r"trap at: probe\.fen:\d+:\d+",location) or next(lines)!=""):
                    raise ValueError("malformed trap location")
            if next(lines,None) is not None:
                raise ValueError("unexpected output")
            if baseline is None:
                baseline=text
            if baseline!=text:
                raise ValueError("different trap locations or results")
            report["builds"][key+"/"+variant]=dict(code=sha(d/(variant+".s")),binary=sha(d/variant),
                                                     output=sha(d/(variant+".txt")))
            print(key,variant,"passed",flush=True)
    (out/"report.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")


if __name__=="__main__":
    main(Path(sys.argv[1]).resolve())
