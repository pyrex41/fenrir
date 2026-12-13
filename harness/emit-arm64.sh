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
operations=${6:-[]}
# FENRIR_OWNERSHIP_CHECK applies the frame ownership rules of backends/arm64/ownership.shen
# to the reference-counting code: error (default) rejects the program, warn prints the
# findings and continues, off skips the check.
ownership=${FENRIR_OWNERSHIP_CHECK:-error}
case "$ownership" in
    error|warn|off) ;;
    *) echo 'FENRIR_OWNERSHIP_CHECK must be error, warn or off' >&2; exit 2 ;;
esac
emit_variant() {
"$jit/bin/shen-jit" script "$root/backends/arm64/emit.shen" "$jit/lib/" \
    "$root/backends/arm64" "$artifact" "$1" "$entry" "$exports" "$operations" \
    "$root/spec/native/standalone-v1.json" "$kind" "${FENRIR_MEMORY:-rc}" "$2" "$3" "$ownership" > "$output.log" 2>&1 || {
    if [ -s "$1.error" ]; then cat "$1.error" >&2; else tail -8 "$output.log" >&2; fi
    exit 1
}
if [ -s "$1.ownership" ]; then sed 's/^/ownership warning: /' "$1.ownership" >&2; fi
}
reuse=${FENRIR_REUSE:-legacy}
case "$reuse" in
    legacy|ordinary) emit_variant "$stage/base.s" "$proposal" "$reuse" ;;
    checked|required)
        if [ "${FENRIR_MEMORY:-rc}" != rc ]; then
            echo 'constructor reuse requires RC' >&2
            exit 2
        fi
        emit_variant "$stage/plain.s" "$proposal" ordinary
        alternate=
        if [ -n "$proposal" ]; then alternate=$stage/alternate.json; fi
        emit_variant "$stage/reuse.s" "$alternate" "$stage/reuse.json"
        node "$root/tools/aarch64/check-reuse.mjs" select "$artifact" "$stage/plain.s" \
            "$stage/reuse.s" "$stage/reuse.json" "$stage/base.s" "$target" "$reuse" "${FENRIR_REUSE_EVIDENCE:-}"
        if cmp -s "$stage/base.s" "$stage/reuse.s"; then proposal=$alternate; fi ;;
    *) echo 'FENRIR_REUSE must be legacy, ordinary, checked or required' >&2; exit 2 ;;
esac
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
