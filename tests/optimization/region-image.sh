#!/bin/sh
# Test selection on fresh frontend output, including unsupported syntax.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export FENRIR_MEMORY=rc FENRIR_NATIVE_BUILD=1 FENRIR_NATIVE_BACKEND=shen FENRIR_RC_CHECK=0
export FENRIR_REUSE=legacy FENRIR_SCAN=checked
unset FENRIR_SCAN_EVIDENCE FENRIR_REUSE_EVIDENCE FENRIR_REGION_EVIDENCE
driver=tools/aarch64/region-image.sh
checker=tools/aarch64/check-region.mjs
test_image() {
    stem=$1
    printf '(define main {I64 --> I64} number -> (+ number %s))\n' "$2" >"$work/$stem.fen"
    sh frontend/fenrir.sh emit "$work/$stem.fen" "$work/$stem.json"
    FENRIR_REGION=checked FENRIR_REGION_EVIDENCE="$work/$stem" \
        sh "$driver" solo5-arm64-spt "$work/$stem.json" "$work/$stem.s"
    node "$checker" replay "$work/$stem" >"$work/$stem.verdict"
    grep "^$3 solo5-arm64-spt " "$work/$stem.verdict"
    cmp "$work/$stem/selected.s" "$work/$stem.s"
}
test_image small 7 checked
grep -q '^LregionExit:' "$work/small.s"
test_image negative -2 fallback
cmp "$work/negative/ordinary.s" "$work/negative.s"
refuse() {
    if FENRIR_REGION=required sh "$driver" macos-arm64 "$work/$1.json" "$work/refused.s" 2>"$work/refused.log"; then
        echo "required region unexpectedly succeeded" >&2
        exit 1
    fi
    test ! -e "$work/refused.s"
}
refuse negative
(FENRIR_MEMORY=gc refuse small)
(FENRIR_RC_CHECK=1 refuse small)
(FENRIR_SCAN=ordinary refuse small)
(FENRIR_REUSE=ordinary refuse small)
FENRIR_REGION=ordinary sh "$driver" solo5-arm64-spt "$work/small.json" "$work/base.s"
cmp "$work/small/ordinary.s" "$work/base.s"
