#!/bin/sh
# usage: build-mac.sh PROGRAM.fen OUT [heap-slots] [extra clang flags...]
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
src=$1
out=$2
slots=${3:-1024}
shift 3 2>/dev/null || shift $#
flags="-DFEN_HEAP_SLOTS=$slots"
if [ "${FENRIR_MEMORY:-rc}" = rc ]; then
    flags="$flags -DFEN_MEM_RC"
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
(cd "$(dirname "$src")" && FENRIR_NATIVE_BUILD=1 sh "$root/frontend/fenrir.sh" emit "$(basename "$src")" "$work/artifact") >/dev/null
node "$root/benchmarks/koka-suite/build-koka.mjs" "$work/artifact" "$work/program.s"
clang $flags "$@" -Wall -Wextra -Werror -O2 -arch arm64 -I"$root/runtime/native" \
    "$work/program.s" "$root/benchmarks/koka-suite/driver.c" \
    "$root/runtime/native/heap.c" "$root/runtime/native/managed.c" -o "$out"
