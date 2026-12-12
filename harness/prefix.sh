#!/bin/sh
# Validate guarded byte comparisons. Missing patterns retain ordinary code.
set -eu
. "$(dirname "$0")/jit.sh"
target=$1 artifact=$2 output=$3
mode=${FENRIR_PREFIX:-checked}
case "$mode" in checked|required|ordinary) ;; *) echo 'invalid FENRIR_PREFIX' >&2; exit 2 ;; esac
if [ "${FENRIR_MEMORY:-rc}" != rc ] || [ "${FENRIR_RC_CHECK:-0}" != 0 ] ||
   [ "${FENRIR_REUSE:-legacy}" != legacy ] || [ "${FENRIR_SCAN:-checked}" != checked ] ||
   [ -n "${FENRIR_SCAN_EVIDENCE:-}" ] || [ -n "${FENRIR_REUSE_EVIDENCE:-}" ]; then
    if [ "$mode" = required ]; then echo 'required prefix optimization needs ordinary RC settings' >&2; exit 2; fi
    mode=ordinary
fi
if [ "$mode" = ordinary ]; then
    if [ -n "${FENRIR_PREFIX_EVIDENCE:-}" ]; then echo 'prefix evidence needs an enabled pass' >&2; exit 2; fi
    exit 0
fi
stage=$(mktemp -d "$output.prefix.XXXXXX")
trap 'rm -rf "$stage"' EXIT
cp "$artifact" "$stage/artifact"
cp "$output" "$stage/ordinary.s"
if ! "$jit/bin/shen-jit" script "$root/backends/arm64/byte-prefix.shen" "$jit/lib" \
    "$stage/artifact" "$stage/proposal.json" </dev/null >"$stage/producer.log" 2>&1; then
    if [ "$mode" = required ]; then tail -12 "$stage/producer.log" >&2; exit 1; fi
    printf '[]\n' >"$stage/proposal.json"
fi
if ! node "$root/tools/aarch64/check-prefix.mjs" select "$stage" "$target" "$mode" >"$stage/check.log" 2>&1; then
    tail -12 "$stage/check.log" >&2
    exit 1
fi
if [ -n "${FENRIR_PREFIX_EVIDENCE:-}" ]; then
    dest=$FENRIR_PREFIX_EVIDENCE
    mkdir "$dest"
    for n in artifact ordinary.s proposal.json selected.s decision.json; do
        cp "$stage/$n" "$dest/$n"
    done
fi
mv "$stage/selected.s" "$output"
