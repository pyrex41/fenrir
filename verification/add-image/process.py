"""Recheck quiet launch and return through the linked exit_group request."""
import argparse
from pathlib import Path
import shutil

from native import HERE, read, require, sha, write
from pack import pack
from toolchain import container


def check(base, name, replay):
    require(name.isascii() and name.isidentifier(),"invalid directory")
    src=base/"program"
    require(read(src/"program.json")==read(HERE/"program.json"),"wrong source proof")
    for n,h in read(src/"program.json")["inputs"].items():
        require(sha(src/n)==h,"changed program input "+n)
    out=base/name
    out.mkdir()
    for n in ("Exit.v","Process.v"):
        shutil.copyfile(HERE/n,out/n)
    image=base/"pair/image"
    require(sha(image)==read(HERE/"application.json")["image"],"wrong image")
    # Independent changes to the exit call number and to quiet-log stack bounds.
    for n,offset,mask in [("sysno",0x29c0,32),("stack",0x1c60,4<<8)]:
        altered=bytearray(image.read_bytes())
        altered[4096+offset:4100+offset]=(int.from_bytes(altered[4096+offset:4100+offset],
                                            "little")^mask).to_bytes(4,"little")
        (out/n).mkdir()
        (out/n/"Packed.v").write_text(pack(altered))
    shutil.copyfile(HERE/"Loaded.v",out/"Loaded.v")
    result=container(base,f"""
cd /proof/{name}
cp ../program/*.vo .
compile() {{ /proof/buri/scripts/rocq coqc -q -Q /proof/buri/rocq Buri "$1.v"; }}
compile Exit
compile Process
for c in sysno stack; do
  cp *.vo Loaded.v Exit.v "$c/"
  (cd "$c"
   compile Packed
   compile Loaded > loaded.log
   if compile Exit > failure.log 2>&1; then exit 1; else test "$?" = 1; fi)
done
/proof/buri/scripts/rocq coqchk -silent -Q /proof/buri/rocq Buri Process Capture
""",name+"/proof.log",timeout=3000)
    require(result.splitlines()==["Closed under the global context"]*4,"unexpected assumptions")
    controls={}
    for n in ("sysno","stack"):
        log=(out/n/"failure.log").read_text()
        require('File "./Exit.v"' in log and "Unable to unify" in log,"unexpected failure "+n)
        controls[n]=log.splitlines()[0]
    receipt=dict(format="fenrir-quiet-process/1", program=sha(src/"program.json"),
                 closed=4,coqchk=["Process","Capture"],controls=controls,
                 tools={n:sha(HERE/n) for n in ["process.py","pack.py"]},
                 sources={n:sha(out/n) for n in ["Loaded.v","Exit.v","Process.v"]},
                 scope="quiet local startup summary and exit slice through exit_group SVC")
    if replay:
        require(receipt==read(HERE/"process.json"),"different process check")
    write(out/"process.json",receipt)
    print("Checked the local process and rejected altered stack and syscall words")


if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--from",dest="base",type=Path,required=True)
    p.add_argument("--name",default="process")
    p.add_argument("--replay",action="store_true")
    args=p.parse_args()
    check(args.base.resolve(),args.name,args.replay)
