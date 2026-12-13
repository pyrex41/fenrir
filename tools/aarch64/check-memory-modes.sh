#!/bin/sh
# Native regression check for both memory modes; this is what CI runs.
#   1. bin/fenrir test over every annotated program, once with reference counting
#      (leak check on) and once with tracing GC.
#   2. compare-memory-modes.py over every program, annotated or not: both modes
#      must build and behave identically.
# Every step runs even if an earlier one fails, so one run reports everything.
# Usage: check-memory-modes.sh [TARGET]      (default macos-arm64)
set -u
root=$(cd "$(dirname "$0")/../.." && pwd)
target=${1:-macos-arm64}
cd "$root" || exit 2

annotated=$(grep -l '^\\\\ > outcome: ' tests/native/*.fen examples/*.fen)
[ -n "$annotated" ] || { echo 'no annotated programs found' >&2; exit 2; }

status=0
echo '== frame ownership check cases'
sh tests/native/test-ownership-check.sh || status=1
python3 tests/native/test-memory-modes.py || status=1
for memory in rc gc; do
    echo "== annotated programs, FENRIR_MEMORY=$memory"
    # shellcheck disable=SC2086
    FENRIR_MEMORY=$memory FENRIR_RC_CHECK=1 bin/fenrir test --target "$target" $annotated || status=1
done
echo '== reference counting against tracing GC, all programs'
python3 tools/aarch64/compare-memory-modes.py "$target" --suite || status=1
exit "$status"
