#include "heap.h"
#include "stream-io.h"

typedef struct { int64_t result; uintptr_t status; } outcome;
extern outcome span_under_test(fen_object *);
extern const char *fen_trap_location;
static struct { fen_object leaf; unsigned char payload[33]; } buf;
static const char *locations[5];

static int one(int64_t i, int64_t end, int64_t initial, int64_t expected, uintptr_t status) {
    fen_object args = {.fields = {(uintptr_t)&buf.leaf, i, end, initial}, .live = FEN_IMAGE_OBJECT};
    fen_trap_location = NULL;
    outcome got = span_under_test(&args);
    if (got.status != status) return 0;
    if (!status) return got.result == expected && !fen_trap_location;
    if (!fen_trap_location) return 0;
    if (!locations[status]) locations[status] = fen_trap_location;
    return locations[status] == fen_trap_location;
}

int stream_process(size_t unused) {
    (void)unused;
    buf.leaf.tag = FEN_BYTE_LEAF_TAG;
    buf.leaf.live = FEN_IMAGE_OBJECT;
    buf.leaf.fields[0] = sizeof buf.payload;
    for (unsigned i = 0; i < sizeof buf.payload; ++i) buf.payload[i] = 255 - i;
    for (int i = 0; i <= 33; ++i) {
        int64_t sum = 0;
        for (int end = i; end <= 33; ++end) {
            if (end > i) sum += buf.payload[end-1];
            if (!one(i, end, INT64_MIN, INT64_MIN + sum, 0) ||
                !one(i, end, INT64_MAX - sum, INT64_MAX, 0)) return 2;
            if (sum && !one(i, end, INT64_MAX - sum + 1, 0, 1)) return 2;
        }
    }
    if (!one(-1, 1, 0, 0, 4) || !one(33, 34, 0, 0, 4) ||
        !one(32, 31, 0, 0, 4) || !one(45, 45, -7, -7, 0) ||
        !one(-1, -1, 3, 3, 0)) return 2;
    if (locations[1] == locations[4]) return 2;
    const char *add = locations[1];
    locations[1] = NULL;
    if (!one(INT64_MAX, 0, 0, 0, 1) || locations[1] == add) return 2;
#ifdef FEN_MEM_RC
    if (fen_live_objects() != 0) return 2;
#endif
    return stream_write(0, "PASS\n", 5);
}
