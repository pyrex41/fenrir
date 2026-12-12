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
compact=${FENRIR_COMPACT:-checked}
case "$compact" in checked|required|ordinary) ;; *) echo 'invalid FENRIR_COMPACT' >&2; exit 2 ;; esac
if [ "$target" != solo5-arm64-spt ] || ! grep -q '^checked ' "$stage/check.log"; then
    if [ "$compact" = required ]; then echo 'compaction needs a checked SPT region' >&2; exit 2; fi
    compact=ordinary
fi
extra=
if [ "$compact" != ordinary ] && { [ "$compact" = required ] ||
        grep -Eq '^adrp .*Lbytes|^ldr x.*, \[x.*#|^b LregionJoin' "$stage/part.s"; }; then
    pass=$root/benchmarks/optimization/compact
    node "$pass/check.mjs" tokens "$stage"
    if ! "$jit/bin/shen-jit" script "$pass/propose.shen" "$jit/lib" "$stage/tokens.json" "$stage/compact.json" \
        </dev/null >"$stage/compact.log" 2>&1; then
        if [ "$compact" = required ]; then tail -12 "$stage/compact.log" >&2; exit 1; fi
        printf '[]\n' >"$stage/compact.json"
    fi
    node "$pass/image.mjs" select "$stage" "$compact" >"$stage/compact-result.log"
    mv "$stage/final.json" "$stage/decision.json"
    mv "$stage/final.s" "$stage/selected.s"
    extra=compact.json
fi
if [ -n "${FENRIR_REGION_EVIDENCE:-}" ]; then
    dest=$FENRIR_REGION_EVIDENCE
    mkdir "$dest"
    for name in artifact ordinary.s part.s bits.json selected.s decision.json $extra; do
        cp "$stage/$name" "$dest/$name"
    done
fi
