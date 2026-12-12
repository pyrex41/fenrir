#!/bin/sh
# Validate a complete keyed byte fold. Missing patterns retain ordinary code.
set -eu
. "$(dirname "$0")/jit.sh"
target=$1 artifact=$2 output=$3
mode=${FENRIR_SPAN_LOOP:-checked}
case "$mode" in checked|required|ordinary) ;; *) echo 'invalid FENRIR_SPAN_LOOP' >&2; exit 2 ;; esac
if [ "${FENRIR_MEMORY:-rc}" != rc ] || [ "${FENRIR_RC_CHECK:-0}" != 0 ] ||
   [ "${FENRIR_REUSE:-legacy}" != legacy ] || [ "${FENRIR_SCAN:-checked}" != checked ] ||
   [ -n "${FENRIR_SCAN_EVIDENCE:-}" ] || [ -n "${FENRIR_REUSE_EVIDENCE:-}" ]; then
    if [ "$mode" = required ]; then echo 'required span loop needs ordinary RC settings' >&2; exit 2; fi
    mode=ordinary
fi
if [ "$mode" = ordinary ]; then
    if [ -n "${FENRIR_SPAN_EVIDENCE:-}" ]; then echo 'span evidence needs an enabled pass' >&2; exit 2; fi
    exit 0
fi
stage=$(mktemp -d "$output.loop.XXXXXX")
trap 'rm -rf "$stage"' EXIT
cp "$artifact" "$stage/artifact"
cp "$output" "$stage/ordinary.s"
passes=$root/benchmarks/optimization
propose() {
    pass=$1
    shift
    "$jit/bin/shen-jit" script "$passes/$pass/propose.shen" "$jit/lib" "$stage/artifact" "$@"
}
if ! (
    propose fields "$stage/leaves.json" &&
    propose path "$stage/leaves.json" "$stage/path.json" &&
    propose sum rc "$stage/sum.json" &&
    propose span-loop "$stage/sum.json" "$stage/path.json" "$stage/proposal.json"
) </dev/null >"$stage/producer.log" 2>&1; then
    if [ "$mode" = required ]; then tail -12 "$stage/producer.log" >&2; exit 1; fi
    for n in leaves path sum proposal; do printf '[]\n' >"$stage/$n.json"; done
fi
if ! node "$passes/span-loop/check.mjs" select "$stage" "$target" "$mode" >"$stage/check.log" 2>&1; then
    tail -12 "$stage/check.log" >&2
    exit 1
fi
if [ -n "${FENRIR_SPAN_EVIDENCE:-}" ]; then
    dest=$FENRIR_SPAN_EVIDENCE
    mkdir "$dest"
    for n in artifact ordinary.s leaves.json path.json sum.json proposal.json selected.s decision.json; do
        cp "$stage/$n" "$dest/$n"
    done
fi
mv "$stage/selected.s" "$output"
