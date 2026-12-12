"""Exercise completion and side exits after a varying number of fast iterations."""
import json
import os
from pathlib import Path
import random
import shutil
import subprocess
import sys
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/"path"))
from combined import SUM, api, command, jit, sha, stream

MAC=api["MAC"]


def build_mac(parent,d):
    d.mkdir(parents=True)
    w=parent/MAC
    for name in ("artifact","ordinary.s","leaves.json"):
        shutil.copyfile(w/name,d/name)
    shutil.copyfile(w/"proposal.json",d/"path.json")
    command(jit/"bin/shen-jit","script",SUM/"propose.shen",jit/"lib",d/"artifact","rc",d/"sum.json")
    command(jit/"bin/shen-jit","script",HERE/"propose.shen",jit/"lib",d/"artifact",
            d/"sum.json",d/"path.json",d/"proposal.json")
    command("node",HERE/"check.mjs","select",d,MAC,"required")
    command("sh",HERE.parent/"path/link.sh",d,MAC,"unused",
            env=dict(os.environ,FENRIR_MEMORY="rc",FENRIR_RC_CHECK="0"))
    for name in ("ordinary","selected"):
        if command(d/(name+"-probe"))!=b"PASS\n":
            raise ValueError("bad ownership probe")
    print(command(sys.executable,stream/"check.py",d/"selected-stream-main").decode().strip(),flush=True)


def cases():
    rng=random.Random(4835)
    for width in [*range(1,9),None]:
        rows=[[0,0,0] for _ in range(64)]
        buf=bytearray()
        # A full first chunk initializes all 64 keys. Subsequent chunks
        # contain both complete records and records split at logical EOF.
        for i in range(5500):
            key=i%64 if i<1024 else rng.randrange(64)
            n=5 if i<1024 else width if width else rng.choice([0,1,3,7,8,9,16,255,256])
            payload=rng.randbytes(n)
            buf.extend((n+1).to_bytes(2,"big")+bytes([key])+payload)
            row=rows[key]
            row[0]+=1
            row[1]+=n
            row[2]+=sum(payload)
        expected="".join(f"{i} {a} {b} {c}\n" for i,(a,b,c) in enumerate(rows)).encode()
        yield bytes(buf),0,expected
    prefix=bytes(buf[:8192])+b"\0\2\3\xff"*57
    for suffix,delta in [(b"\0\0"+bytes(15),0),(b"\0\2\x40"+bytes(15),2),(b"\0\6\0\0",4)]:
        yield prefix+suffix,1,f"reject {len(prefix)+delta}\n".encode()


def main(parent,spt,out):
    mac=out/MAC
    build_mac(parent,mac)
    image=os.environ["FENRIR_SOLO5_IMAGE"]
    for d in (mac,spt):
        command("node",HERE/"check.mjs","replay",d)
    for i,(data,status,result) in enumerate(cases()):
        disk=out/"disk"
        disk.write_bytes(data+bytes((-len(data))%512))
        for name in ("ordinary-stream-main","selected-stream-main"):
            for size in [31,8192,65536]:
                proc=subprocess.run([mac/name,str(size)],input=data,capture_output=True,timeout=60)
                want=(status,b"",result) if status else (status,result,b"")
                if (proc.returncode,proc.stdout,proc.stderr)!=want:
                    raise ValueError((i,name,size,proc.returncode,proc.stderr[:80]))
            proc=subprocess.run(["docker","run","--rm","--network","none","--platform","linux/arm64",
                "-v",f"{disk}:/data:ro","-v",f"{spt/name}:/guest:ro","--entrypoint","sh",image,"-ec",
                'cp /data /tmp/input; exec /opt/solo5-install/bin/solo5-spt --block:input=/tmp/input /guest --solo5:quiet "$1"',
                "sh",str(len(data))],capture_output=True,timeout=60)
            if (proc.returncode,proc.stdout,proc.stderr)!=(status,result,b""):
                raise ValueError((i,name,proc.returncode,proc.stdout[:100],proc.stderr[:80]))
        print("case",i,"passed",flush=True)
    disk.unlink()
    files={str(d.name)+"/"+n:sha(d/n) for d in [mac,spt] for n in (
        "artifact","ordinary.s","selected.s","decision.json","ordinary-stream-main","selected-stream-main")}
    (out/"cases.json").write_text(json.dumps(dict(files=files,image=image,seed=4835,cases=i+1),indent=2,sort_keys=True)+"\n")


if __name__=="__main__":
    main(*(Path(n).resolve() for n in sys.argv[1:]))
