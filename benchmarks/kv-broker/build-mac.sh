#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
flags="-DFEN_HEAP_SLOTS=4096"
if [ "${FENRIR_MEMORY:-rc}" = rc ]; then
    flags="$flags -DFEN_MEM_RC"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd "$root/benchmarks/kv-broker" && FENRIR_NATIVE_BUILD=1 sh "$root/frontend/fenrir.sh" emit broker.fen "$work/artifact")
node "$root/benchmarks/kv-broker/build-kv.mjs" "$work/artifact" "$work/program.s"
clang $flags -Wall -Wextra -Werror -O2 -arch arm64 -I"$root/runtime/native" \
    "$work/program.s" "$root/benchmarks/kv-broker/server-kqueue.c" \
    "$root/runtime/native/heap.c" "$root/runtime/native/managed.c" -o "$out"
