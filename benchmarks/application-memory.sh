# Shared ABI for the generated entry points and their native callers.
# C references have no Fenrir-owned results to release.
memory_flags=
if [ "${impl:-fenrir}" = c ]; then return 0; fi
# The JS comparison emitter only supports the GC ABI.
if [ "${FENRIR_NATIVE_BACKEND:-shen}" = javascript ]; then
    : "${FENRIR_MEMORY:=gc}"
    [ "$FENRIR_MEMORY" = gc ] || { echo 'JavaScript emitter requires gc' >&2; exit 2; }
fi
export FENRIR_MEMORY="${FENRIR_MEMORY:-rc}"
case "$FENRIR_MEMORY" in rc|gc) ;; *) echo 'expected rc or gc' >&2; exit 2 ;; esac
if [ "$FENRIR_MEMORY" = rc ]; then
    memory_flags=-DFEN_MEM_RC
    if [ "${FENRIR_RC_CHECK:-0}" = 1 ]; then memory_flags="$memory_flags -DFEN_RC_CHECK"; fi
fi
