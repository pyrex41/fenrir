#!/bin/sh
# Select the standalone backend for the CLI and the directly linked benchmarks.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
# The pure RC pass starts with independently generated ordinary lowering.
# Its opt-out must go directly to the base emitter, including on refusal.
if [ "${FENRIR_REGION:-checked}" != ordinary ]; then
    exec sh "$root/tools/aarch64/region-image.sh" "$@"
fi
if [ "${FENRIR_COMPACT:-checked}" = required ]; then
    echo 'required compaction needs an enabled SPT region' >&2
    exit 2
fi
case ${FENRIR_NATIVE_BACKEND:-shen} in
    shen) exec sh "$root/harness/emit-arm64.sh" "$1" "$2" "$3" "${4:---application}" ;;
    javascript)
        if [ "${FENRIR_SCAN:-checked}" != checked ] || [ -n "${FENRIR_SCAN_EVIDENCE:-}" ]; then
            echo 'scan validation controls require the Shen backend' >&2
            exit 2
        fi
        if [ "$#" = 4 ]; then set -- "$1" "$2" "$3" --standalone "$4"; fi
        exec node "$root/tools/aarch64/native-image.mjs" "$@" ;;
    *) echo "unknown native backend: $FENRIR_NATIVE_BACKEND" >&2; exit 2 ;;
esac
