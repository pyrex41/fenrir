#!/bin/sh
# The same ELF assembly is used by Linux and SPT. Build a separate counted
# executable under Linux. Never include the counted binary in a timing pair.
set -eu
export PATH=/opt/solo5-install/bin:$PATH
export FENRIR_SOLO5_MAIN=/src/benchmarks/prover/timed-spt.c
runtime=/src/runtime/native
timer=/src/benchmarks/attribution/timed.c
spt=solo5-spt
case "$1" in
build)
    cc --version | head -1
    aarch64-solo5-none-static-cc --version | head -1
    for mode in rc gc c; do
        flags=
        if [ "$mode" = rc ]; then flags=-DFEN_MEM_RC; fi
        export FENRIR_MEMORY=$mode
        if [ "$mode" = c ]; then
            cc -O2 -S reference.c -o c.s
            src=reference.c
        else
            src=$mode.s
        fi
        sh /src/tools/aarch64/link-spt.sh "$src" "$mode.spt"
        cc -O2 -no-pie $flags "$timer" "$src" "$runtime/heap.c" "$runtime/managed.c" -o "$mode.linux"
        for env in spt linux; do
            objdump -d "$mode.$env" > "$mode.$env.dis"
            size "$mode.$env"
        done
    done ;;
count)
    shift
    for mode in rc gc c; do
        flags=
        if [ "$mode" = rc ]; then flags=-DFEN_MEM_RC; fi
        cc -O2 -no-pie $flags -DBLOCKS="$1" "$timer" "$mode.count.s" "$runtime/heap.c" "$runtime/managed.c" -o "$mode.count"
        ./"$mode.count" 1 > "$mode.hits"
        shift
    done ;;
run)
    env=$2
    shift 2
    while [ "$#" -gt 0 ]; do
        if [ "$env" = spt ]; then
            "$spt" "$1.spt" --solo5:quiet "$2"
        else
            ./"$1.linux" "$2"
        fi
        shift 2
    done ;;
*) exit 2 ;;
esac
