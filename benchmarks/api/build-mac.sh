#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
flags=""
if [ "${FENRIR_MEMORY:-rc}" = rc ]; then
    flags="-DFEN_MEM_RC"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd "$root/benchmarks/api" && FENRIR_NATIVE_BUILD=1 sh "$root/frontend/fenrir.sh" emit app.fen "$work/artifact")
node "$root/benchmarks/api/build-api.mjs" "$work/artifact" "$work/program.s"
clang $flags -Wall -Wextra -Werror -O2 -arch arm64 -I"$root/runtime/native" \
    "$work/program.s" "$root/benchmarks/api/server-kqueue.c" \
    "$root/runtime/native/heap.c" "$root/runtime/native/managed.c" -o "$out"
