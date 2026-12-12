#!/bin/sh
# Build and exercise both persistent native callers with each heap layout.
set -eu
[ "$#" = 1 ] || { echo 'usage: check-application-layouts.sh NEW_DIRECTORY' >&2; exit 2; }
mkdir "$1"
out=$(cd "$1" && pwd)
cd "$(dirname "$0")/../.."
export FENRIR_RC_CHECK=1
for mode in rc gc; do
    export FENRIR_MEMORY=$mode
    for platform in spt mac; do
        echo "BUILD $platform $mode"
        sh benchmarks/http/build-$platform.sh "$out/http-$platform-$mode"
        sh benchmarks/framed-log/build-$platform.sh "$out/stream-$platform-$mode"
    done
    python3 - "$out" "$mode" <<'PY'
import runpy
import sys
from pathlib import Path
out = Path(sys.argv[1])
mode = sys.argv[2]
wire = runpy.run_path("benchmarks/http/check-service.py")
for server in ([out/("http-mac-"+mode),"0"],[sys.executable,"benchmarks/http/run-spt.py",out/("http-spt-"+mode),"0"]):
    with wire["server"](server) as address:
        wire["check"](address)
    print("PASS",server[-2])
PY
    python3 benchmarks/framed-log/check.py "$out/stream-mac-$mode"
    python3 benchmarks/framed-log/check-spt.py "$out/stream-spt-$mode"
done
