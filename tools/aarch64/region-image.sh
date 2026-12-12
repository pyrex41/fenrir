#!/bin/sh
# Checked scalar region for standalone applications. Keep the ordinary
# pipeline intact for proof profiles and for explicit comparison runs.
set -eu
root=$(cd "$(dirname "$0")/../.." && pwd)
region=${FENRIR_REGION:-checked}
case "$region" in
    ordinary|checked|required) ;;
    *) echo 'FENRIR_REGION must be ordinary, checked or required' >&2; exit 2 ;;
esac
# Never bypass proof, ownership, RC-debug or explicitly selected scan modes.
if [ "${FENRIR_NATIVE_BACKEND:-shen}" != shen ] || [ "${FENRIR_MEMORY:-rc}" != rc ] ||
   [ "${FENRIR_RC_CHECK:-0}" != 0 ] || [ "${FENRIR_REUSE:-legacy}" != legacy ] ||
   [ "${FENRIR_SCAN:-checked}" != checked ] || [ -n "${FENRIR_SCAN_EVIDENCE:-}" ] ||
   [ -n "${FENRIR_REUSE_EVIDENCE:-}" ] || [ "${4:-}" = --proof-call ] || [ "${4:-}" = --proof-expr ]; then
    if [ "$region" = required ]; then
        echo 'required regions need ordinary standalone Shen RC settings' >&2
        exit 2
    fi
    region=ordinary
fi
if [ "$region" = ordinary ] && [ -n "${FENRIR_REGION_EVIDENCE:-}" ]; then
    echo 'region evidence requires an enabled RC region proposal' >&2
    exit 2
fi
if [ "$region" != ordinary ]; then
    stage=$(mktemp -d "$3.region.XXXXXX")
    trap 'rm -rf "$stage"' EXIT
    cp "$2" "$stage/artifact"
    sh "$root/harness/emit-arm64.sh" "$1" "$stage/artifact" "$stage/ordinary.s" "${4:---application}"
    sh "$root/harness/region.sh" "$1" "$stage" "$region"
    mv "$stage/selected.s" "$3"
    exit 0
fi
FENRIR_REGION=ordinary exec sh "$root/tools/aarch64/native-image.sh" "$@"
