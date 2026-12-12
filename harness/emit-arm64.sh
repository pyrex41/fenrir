#!/bin/sh
set -eu
. "$(dirname "$0")/jit.sh"
target=$1 artifact=$2 output=$3 profile=$4
exports=${5:-[]}
case "$target" in
    macos-arm64) entry=_fenrir_entry ;;
    solo5-arm64-spt) entry=fenrir_entry ;;
    *) exit 2 ;;
esac
case "$profile" in
    --proof-call) kind=proof-call ;;
    --proof-expr) kind=proof-expr ;;
    *) kind=standalone ;;
esac
if [ "$kind" = standalone ] && [ "$profile" != --application ]; then
    node "$root/tools/aarch64/shen-profile.mjs" "$target" "$artifact" "$output.stamp" "$profile"
fi
mode=${FENRIR_SCAN:-checked}
case "$mode" in
    checked|required|ordinary) ;;
    *) echo 'FENRIR_SCAN must be checked, required or ordinary' >&2; exit 2 ;;
esac
stage=$(mktemp -d "$output.scan.XXXXXX")
trap 'rm -rf "$stage"' EXIT
proposal=$stage/plan.json
if [ "$mode" = ordinary ]; then proposal=; fi
"$jit/bin/shen-jit" script "$root/backends/arm64/emit.shen" "$jit/lib/" \
    "$root/backends/arm64" "$artifact" "$stage/base.s" "$entry" "$exports" "${6:-[]}" \
    "$root/spec/native/standalone-v1.json" "$kind" "${FENRIR_MEMORY:-rc}" "$proposal" > "$output.log" 2>&1 || {
    if [ -s "$stage/base.s.error" ]; then cat "$stage/base.s.error" >&2; else tail -8 "$output.log" >&2; fi
    exit 1
}
if [ ! -e "$proposal" ]; then proposal=; fi
if [ -n "$proposal" ] || [ "$mode" = required ] || [ -n "${FENRIR_SCAN_EVIDENCE:-}" ]; then
    node "$root/tools/aarch64/check-scan.mjs" select "$artifact" "$stage/base.s" "$proposal" \
         "$stage/selected.s" "$target" "${FENRIR_MEMORY:-rc}" "$mode" "${FENRIR_SCAN_EVIDENCE:-}"
    mv "$stage/selected.s" "$output"
else
    mv "$stage/base.s" "$output"
fi
[ "$kind" = standalone ] && [ "$profile" != --application ] || exit 0
cat "$output.stamp" >> "$output"
