#!/bin/sh
set -eu
package=$1
profile=$2
work=$3
mkdir "$work"
for name in bin/fenrir harness/region.sh tools/aarch64/check-region.mjs backends/arm64/region.shen tools/aarch64/region-image.sh; do
    cmp "$name" "$package/libexec/fenrir/$name"
done
export FENRIR_MEMORY=rc FENRIR_NATIVE_BACKEND=shen FENRIR_REGION=required FENRIR_COMPACT=ordinary
for target in solo5-arm64-spt macos-arm64; do
    for lane in search check; do
        dir=$work/$target-$lane
        mkdir "$dir"
        cp "$profile/$lane/benchmark.fen" "$dir/benchmark.fen"
        (
            cd "$dir"
            FENRIR_REGION_EVIDENCE="$dir/evidence" timeout 420 "$package/bin/fenrir" run --target "$target" benchmark.fen 1 >result
            cat result
            if test "$lane" = check; then expected=6; else expected=10; fi
            test "$(cat result)" = "$expected"
            timeout 120 "$package/bin/fenrir" verify-region evidence >replay
            grep "^checked $target " replay
        )
    done
done
