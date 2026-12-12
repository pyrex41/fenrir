#!/bin/sh
# Link the same selected/ordinary assembly with either the ownership probe
# or the real stream adapter. Check the probe separately from timings.
set -eu
root=$(cd "$(dirname "$0")/../../.." && pwd)
impl=fenrir
. "$root/benchmarks/application-memory.sh"
work=$(cd "$1" && pwd)
shift
case "$1" in
    macos-arm64)
        cd "$work"
        for code in ordinary selected; do
            for fixture in optimization/fields/probe framed-log/stream-main; do
                clang -arch arm64 -O2 -Wall -Wextra -Werror $memory_flags \
                    -I"$root/runtime/native" -I"$root/benchmarks/framed-log" "$code.s" \
                    "$root/benchmarks/$fixture.c" "$root/benchmarks/framed-log/stream-darwin.c" \
                    "$root/runtime/native/heap.c" "$root/runtime/native/managed.c" \
                    -o "$code-$(basename "$fixture")"
            done
        done ;;
    solo5-arm64-spt)
        docker run --rm --network none --platform linux/arm64 --user "$(id -u):$(id -g)" \
            -e memory_flags="$memory_flags" -v "$root:/src:ro" -v "$work:/build" -w /build \
            --entrypoint sh "$2" -ec '
            export PATH=/opt/solo5-install/bin:$PATH
            echo "{\"type\":\"solo5.manifest\",\"version\":1,\"devices\":[{\"name\":\"input\",\"type\":\"BLOCK_BASIC\"}]}" > manifest.json
            solo5-elftool gen-manifest manifest.json manifest.c
            for src in manifest.c /src/benchmarks/framed-log/stream-spt.c /src/benchmarks/framed-log/stream-main.c \
                /src/benchmarks/optimization/fields/probe.c /src/runtime/native/heap.c /src/runtime/native/managed.c \
                ordinary.s selected.s; do
                aarch64-solo5-none-static-cc $memory_flags -O2 -Wall -Wextra -Werror \
                    -I/src/runtime/native -I/src/benchmarks/framed-log -c "$src"
            done
            for code in ordinary selected; do
                for fixture in probe stream-main; do
                    aarch64-solo5-none-static-ld -z solo5-abi=spt manifest.o stream-spt.o heap.o \
                        managed.o "$code.o" "$fixture.o" -o "$code-$fixture"
                done
            done' ;;
    *) exit 2 ;;
esac
