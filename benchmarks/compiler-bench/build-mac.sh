#!/bin/sh
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
out=$1
flags="-DFEN_HEAP_SLOTS=65536"
if [ "${FENRIR_MEMORY:-rc}" = rc ]; then
    flags="$flags -DFEN_MEM_RC"
fi
if [ "${FENRIR_PROFILE:-0}" = 1 ]; then
    flags="$flags -DFEN_PROFILE_HEAP"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd "$root/benchmarks/compiler-bench" && FENRIR_NATIVE_BUILD=1 sh "$root/frontend/fenrir.sh" emit compiler.fen "$work/artifact")
node "$root/benchmarks/compiler-bench/build-compiler.mjs" "$work/artifact" "$work/program.s"
clang $flags -Wall -Wextra -Werror -O2 -arch arm64 -I"$root/runtime/native" \
    "$work/program.s" "$root/benchmarks/compiler-bench/driver.c" \
    "$root/runtime/native/heap.c" "$root/runtime/native/managed.c" -o "$out"
