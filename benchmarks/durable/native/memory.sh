# Keep the emitted object layout and the port's C ABI together.
# JavaScript and handwritten C reference workers use the GC ABI.
if [ "$handler" != program.s ] || [ "${FENRIR_NATIVE_BACKEND:-shen}" = javascript ]; then
    if [ "${FENRIR_MEMORY:-gc}" != gc ]; then
        echo 'this reference worker requires the GC layout' >&2
        exit 2
    fi
    FENRIR_MEMORY=gc
fi
export FENRIR_MEMORY="${FENRIR_MEMORY:-rc}"
case "$FENRIR_MEMORY" in
    rc) mem_flag=-DFEN_MEM_RC ;;
    gc) mem_flag= ;;
    *) echo 'expected FENRIR_MEMORY=rc or gc' >&2; exit 2 ;;
esac
