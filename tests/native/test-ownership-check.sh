#!/bin/sh
# Positive and negative cases for the frame ownership check on synthetic function bodies.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../harness/jit.sh"
# jit.sh derives root for scripts one level below the checkout; this one is two below.
root=$(cd "$here/../.." && pwd)
if [ ! -x "$jit/bin/shen-jit" ] && command -v nix >/dev/null 2>&1; then
    jit=$(cd "$root" && nix build --no-link --print-out-paths .#shen-jit)
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
"$jit/bin/shen-jit" script "$root/tests/native/ownership-check.shen" "$jit/lib/" \
    "$root/backends/arm64" "$work" > "$work/log" 2>&1 || { tail -20 "$work/log" >&2; exit 1; }
grep '^ownership check: ' "$work/log"
[ -s "$work/rejected.error" ] || { echo 'error mode wrote no diagnostic' >&2; exit 1; }
