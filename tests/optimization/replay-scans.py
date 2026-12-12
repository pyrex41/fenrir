"""Replay all eight recorded proposals against freshly lowered ordinary code."""
import json
import os
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory

root=Path(__file__).resolve().parents[2]
data=root/'verification/extensions/scans'
for target in ['macos-arm64','solo5-arm64-spt']:
    for memory in ['rc','gc']:
        for case in ['http','fields']:
            with TemporaryDirectory() as tmp:
                d=Path(tmp)
                saved=data/target/memory/case
                original=data/'macos-arm64/rc'/case
                raw=original/'artifact.json'
                proposal=saved/'proposal.json'
                env=dict(os.environ,FENRIR_SCAN='ordinary',FENRIR_MEMORY=memory,FENRIR_SCAN_EVIDENCE='')
                exports=[['response','http_response']] if case=='http' else []
                def run(*args):
                    subprocess.run(args,cwd=root,env=env,check=True,timeout=180)
                run('sh','harness/emit-arm64.sh',target,raw,d/'base.s','--application',json.dumps(exports))
                run('node','tools/aarch64/check-scan.mjs','select',raw,d/'base.s',proposal,
                    d/'result.s',target,memory,'required',d/'verification')
                generated=d/'verification/decision.json'
                if generated.read_bytes()!=(saved/'decision.json').read_bytes():
                    raise ValueError(f'{target} {memory} {case} changed')
                run('bin/fenrir','verify-scan',d/'verification')
                if saved==original:
                    run('bin/fenrir','verify-scan',saved)
