"""Rebuild with required selection and compare to a completed installed campaign."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import shutil
import subprocess
import tarfile


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main(campaign,out,compact):
    package=Path((campaign/"package").read_text().strip())
    root=package/"libexec/fenrir"
    cli=package/"bin/fenrir"
    results={}
    out.mkdir(parents=True)
    env={k:v for k,v in os.environ.items() if not k.startswith("FENRIR_")}
    env.update(FENRIR_MEMORY="rc",FENRIR_NATIVE_BACKEND="shen")
    for target in ["solo5-arm64-spt","macos-arm64"]:
        base=campaign/target
        spt=target=="solo5-arm64-spt"
        prover=json.loads((base/"prover/report.json").read_bytes())
        if spt:
            env["FENRIR_SOLO5_IMAGE"]=prover["container"]
        for lane in ("search","check","router","stream"):
            key=target+"/"+lane
            work=out/key
            work.mkdir(parents=True)
            evidence=work/"decision"
            def run(*args,settings=None):
                subprocess.run([package/"bin/fenrir-toolchain",*args],check=True,timeout=240,
                               cwd=work,env={**env,**(settings or {})})
            mode="region"
            if lane=="router":
                mode="prefix"
                src=base/lane
                inputs=json.loads((src/"report.json").read_bytes())["sha256"]
                if sha(src/"artifact")!=inputs["artifact"]:
                    raise ValueError("changed application")
                run("node",root/"benchmarks/http/build-service.mjs",src/"artifact","router.s",target,
                    settings=dict(FENRIR_PREFIX="required",FENRIR_PREFIX_EVIDENCE=str(evidence)))
                got=sha(work/"router.s")
                expected=inputs["router.s"]
                kind="assembly"
            elif lane=="stream":
                mode="span"
                name="fenrir.spt" if spt else "fenrir"
                script="build-spt.sh" if spt else "build-mac.sh"
                run("sh",root/"benchmarks/framed-log"/script,work/name,
                    settings=dict(FENRIR_SPAN_LOOP="required",FENRIR_SPAN_EVIDENCE=str(evidence)))
                got=sha(work/name)
                expected=(json.loads((base/"stream/report.json").read_bytes())["guest_sha256"]["fenrir"]
                          if spt else sha(base/"stream"/name))
                kind="guest" if spt else "local executable"
            else:
                opts=dict(FENRIR_REGION="required",FENRIR_REGION_EVIDENCE=str(evidence))
                if spt:
                    if compact:
                        opts["FENRIR_COMPACT"]="required"
                    src=base/"prover"/lane
                    inputs=prover["lanes"][lane]["sha256"]
                    if sha(src/"artifact")!=inputs["artifact"]:
                        raise ValueError("changed artifact")
                    run("sh",root/"tools/aarch64/native-image.sh",target,src/"artifact","program.s",settings=opts)
                    got=sha(work/"program.s")
                    expected=inputs["program.s"]
                    kind="assembly"
                else:
                    src=base/"prover"/(lane+".fen")
                    inputs=prover["images"][lane]
                    if sha(src)!=inputs["source_sha256"]:
                        raise ValueError("changed source")
                    shutil.copyfile(src,work/src.name)
                    run(cli,"build","--target",target,src.name,"-o",work/lane,settings=opts)
                    got=sha(work/lane)
                    expected=inputs["image_sha256"]
                    kind="executable"
            run(cli,"verify-"+mode,evidence)
            if got!=expected:
                raise ValueError((key,kind,got,expected))
            decision=json.loads((evidence/"decision.json").read_bytes())
            if decision["target"]!=target or decision["verdict"]!="checked" or decision["mode"]!="required":
                raise ValueError("wrong decision")
            if compact and spt and mode=="region":
                if decision["policy"]!="required" or decision["outcome"]!="checked":
                    raise ValueError("SPT compaction unavailable")
            results[key]=dict(kind=kind,sha256=got,pass_name=mode,
                              files={p.name:sha(p) for p in evidence.iterdir()})
            print(key,kind,"matched",flush=True)
    with tarfile.open(out/"code.tar.gz","x:gz") as tar:
        for key,item in results.items():
            for name in sorted(item["files"]):
                buf=(out/key/"decision"/name).read_bytes()
                info=tarfile.TarInfo(key+"/"+name)
                info.size=len(buf)
                tar.addfile(info,io.BytesIO(buf))
    (out/"report.json").write_text(json.dumps(dict(package=str(package),kernels=results),
                                               sort_keys=True,indent=2)+"\n")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("campaign",type=Path)
    parser.add_argument("out",type=Path)
    parser.add_argument("--compact",action="store_true",help="require the SPT compaction pass")
    args=parser.parse_args()
    main(args.campaign.resolve(),args.out.resolve(),args.compact)
