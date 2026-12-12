"""Apply the installed region pipeline to generated differential cases on both ABIs."""
import json
import os
from pathlib import Path
import random
import sys
sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"benchmarks/region"))
from differential import program, SEED, check
from measure import command


def prepare(d,entry,target):
    evidence=d/"bundle"
    spt=target=="solo5-arm64-spt"
    env=dict(os.environ,FENRIR_REGION="required",FENRIR_MEMORY="rc",FENRIR_REGION_EVIDENCE=str(evidence))
    if spt:
        env["FENRIR_COMPACT"]="required"
    command("sh",ROOT/"tools/aarch64/native-image.sh",target,d/"artifact",d/"selected.s",env=env)
    command(ROOT/"bin/fenrir","verify-region",evidence)
    if (d/"ordinary.s").read_bytes()!=(evidence/"ordinary.s").read_bytes():
        raise ValueError("unexpected ordinary assembly")
    decision=json.loads((evidence/"decision.json").read_bytes())
    if spt:
        if decision["outcome"]!="checked":
            raise ValueError(decision)
        command("sh",ROOT/"tools/aarch64/native-image.sh",target,d/"artifact",d/"uncompacted.s",
                env=dict(env,FENRIR_REGION_EVIDENCE="",FENRIR_COMPACT="ordinary"))
        return ("ordinary","uncompacted","selected","gc")
    if (evidence/"compact.json").exists():
        raise ValueError("unexpected macOS compaction")
    return ("ordinary","selected","gc")


if __name__=="__main__":
    out=Path(sys.argv[1]).resolve()
    out.mkdir(parents=True)
    rng=random.Random(SEED)
    xs=list(range(-5,28))+[-(1<<63),-(1<<63)+1,(1<<63)-2,(1<<63)-1]
    xs.extend(rng.randrange(-(1<<63),1<<63) for _ in range(32))
    check(out,xs,program(rng),{"Overflow","DivZero","Bounds"},prepare,SEED)
