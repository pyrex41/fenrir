#!/bin/sh
# Select a pure entry region over fresh, ordinary, standalone RC assembly.
# The caller owns the private stage and publishes output only on success.
set -eu
. "$(dirname "$0")/jit.sh"
target=$1
stage=$2
mode=$3
case "$target" in
    macos-arm64) entry=_fenrir_entry ;;
    solo5-arm64-spt) entry=fenrir_entry ;;
    *) exit 2 ;;
esac
case "$mode" in checked|required) ;; *) exit 2 ;; esac
[ "${FENRIR_MEMORY:-rc}" = rc ] && [ "${FENRIR_RC_CHECK:-0}" = 0 ] || exit 2

# Producer errors, including unsupported programs, must never leave a
# partial proposal in circulation. An empty proposal cannot pass verification.
propose() {
    "$jit/bin/shen-jit" script "$root/backends/arm64/bitset.shen" "$jit/lib" \
        "$stage/artifact" "$stage/bits.json" &&
    "$jit/bin/shen-jit" script "$root/backends/arm64/region.shen" "$jit/lib" \
        "$root/backends/arm64" "$stage/artifact" "$stage/part.s" "$entry" "$stage/bits.json"
}
if ! propose </dev/null >"$stage/producer.log" 2>&1; then
    if [ "$mode" = required ]; then
        tail -12 "$stage/producer.log" >&2
        exit 1
    fi
    : >"$stage/part.s"
    printf '[]\n' >"$stage/bits.json"
fi
if ! node "$root/tools/aarch64/check-region.mjs" select "$stage" "$target" "$mode" >"$stage/check.log" 2>&1; then
    tail -12 "$stage/check.log" >&2
    exit 1
fi
if [ -n "${FENRIR_REGION_EVIDENCE:-}" ]; then
    dest=$FENRIR_REGION_EVIDENCE
    mkdir "$dest"
    for name in artifact ordinary.s part.s bits.json selected.s decision.json; do
        cp "$stage/$name" "$dest/$name"
    done
fi
