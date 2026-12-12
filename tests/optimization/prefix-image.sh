#!/bin/sh
# Exercise application dispatch and independent selection on both ABIs.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export FENRIR_NATIVE_BUILD=1 FENRIR_NATIVE_BACKEND=shen FENRIR_MEMORY=rc
export FENRIR_RC_CHECK=0 FENRIR_REUSE=legacy FENRIR_SCAN=checked
unset FENRIR_SCAN_EVIDENCE FENRIR_REUSE_EVIDENCE FENRIR_PREFIX_EVIDENCE FENRIR_PREFIX
(cd benchmarks/http && sh "$root/frontend/fenrir.sh" emit service.fen "$work/artifact")
build() {
    node benchmarks/http/build-service.mjs "$work/artifact" "$work/$1.s" "$target"
}
refuse() {
    if FENRIR_PREFIX=required build refused 2>"$work/log"; then
        echo 'unexpected prefix selection' >&2
        exit 1
    fi
    grep -Eq 'required prefix optimization needs ordinary RC settings|prefix validation requires the Shen backend' "$work/log"
    test ! -e "$work/refused.s"
}
for target in solo5-arm64-spt macos-arm64; do
    (FENRIR_PREFIX_EVIDENCE="$work/$target" build default)
    node tools/aarch64/check-prefix.mjs replay "$work/$target" >"$work/verdict"
    grep "^checked $target " "$work/verdict"
    cmp "$work/default.s" "$work/$target/selected.s"
    (FENRIR_PREFIX=ordinary build ordinary)
    cmp "$work/ordinary.s" "$work/$target/ordinary.s"
    (FENRIR_PREFIX=required build required)
    cmp "$work/default.s" "$work/required.s"
done
(FENRIR_MEMORY=gc refuse)
(FENRIR_RC_CHECK=1 refuse)
(FENRIR_SCAN=ordinary refuse)
(FENRIR_REUSE=ordinary refuse)
(FENRIR_NATIVE_BACKEND=javascript refuse)
