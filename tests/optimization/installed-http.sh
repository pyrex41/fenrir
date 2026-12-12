#!/bin/sh
# Run the installed RC and GC services through the unchanged wire corpus.
# Requires Apple Silicon, Rust and the stock ARM64 SPT Docker toolchain.
set -eu
package=$(cd "$1" && pwd)
mkdir "$2"
work=$(cd "$2" && pwd)
cd "$package/libexec/fenrir"
http="$PWD/benchmarks/http"
export FENRIR_NATIVE_BACKEND=shen FENRIR_RC_CHECK=0
export FENRIR_REUSE=legacy FENRIR_SCAN=checked
unset FENRIR_PREFIX_EVIDENCE FENRIR_SCAN_EVIDENCE FENRIR_REUSE_EVIDENCE FENRIR_PREFIX
rustc --edition=2021 -O "$http/reference.rs" -o "$work/reference"
for mode in rc gc; do
    export FENRIR_MEMORY=$mode
    for kind in mac spt; do
        if [ "$mode" = rc ]; then
            FENRIR_PREFIX=required FENRIR_PREFIX_EVIDENCE="$work/$kind-check" \
                "$package/bin/fenrir-toolchain" sh "$http/build-$kind.sh" "$work/$kind-$mode"
            "$package/bin/fenrir" verify-prefix "$work/$kind-check"
        else
            "$package/bin/fenrir-toolchain" sh "$http/build-$kind.sh" "$work/$kind-$mode"
        fi
    done
    "$package/bin/fenrir-toolchain" python3 "$http/check-service.py" \
        "$work/mac-$mode" "$work/reference" "$work/spt-$mode"
done
