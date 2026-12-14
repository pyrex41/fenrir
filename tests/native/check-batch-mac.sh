#!/bin/sh
# Exercise both entry ABIs in the same multi-image build.
set -eu
cd "$(dirname "$0")/../.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
dir=$work/images
FENRIR_MEMORY=rc bin/fenrir build-many --target macos-arm64 -o "$dir" \
    examples/list-sum.fen tests/native/discontinue-joins-child.fen \
    examples/transaction.fen examples/checked-pair.fen
for image in list-sum transaction checked-pair; do
    for n in 0 1 7 10; do "$dir/$image" "$n"; done > "$work/single"
    "$dir/$image" --batch 0 1 7 10 > "$work/batch"
    cmp "$work/single" "$work/batch"
done
"$dir/discontinue-joins-child" 0 > "$work/task"
grep -qx 42 "$work/task"
status=0
"$dir/discontinue-joins-child" --batch 0 1 2>/dev/null || status=$?
test "$status" = 2
status=0
"$dir/checked-pair" --batch 3 1!live 4 > "$work/prefix" || status=$?
test "$status" = 2
printf '9\n' | cmp - "$work/prefix"

# A later source must not inherit declarations from an earlier program.
printf '%s\n' '(define main {I64 --> (Tuple I64 Bool)} n -> (quotient-or-product n))' > "$work/invalid.fen"
status=0
bin/fenrir build-many --target macos-arm64 -o "$work/rejected" \
    examples/checked-pair.fen "$work/invalid.fen" 2>"$work/error" || status=$?
test "$status" = 1
grep -q 'invalid.fen' "$work/error"
test ! -e "$work/rejected/invalid"
