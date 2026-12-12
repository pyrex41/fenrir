#include "heap.h"
#include "stream-io.h"

typedef struct { fen_object *value; uintptr_t status; } outcome;
extern outcome record_under_test(fen_object *);
extern fen_object *fen_allocate_full(unsigned mask, unsigned tag);
extern const char *fen_trap_location;
static const char *sites[2][3];

/* The stream exports its pair updater. Exercise private, shared and
 * immutable inputs, including a late failure after earlier additions fit. */
static int one(int mode, int64_t key, int failure) {
    fen_object literal = {.tag = 10, .live = (FEN_IMAGE_OBJECT << 2) | 3};
    fen_object *record = mode == 2 ? &literal : fen_allocate_full(0,10);
    if (!record) return 0;
    int odd = (uint64_t)key & 1;
    int first = odd ? 4 : 1;
    int64_t before[7] = {2, 3, 7, 8, 4, 9, 15};
    if (failure >= 0) before[first+failure] = INT64_MAX;
    for (int i = 0; i < 7; i++) record->fields[i] = before[i];
    if (mode == 1) fen_dup(record);
    fen_object args = {.fields = {(uintptr_t)record, (uintptr_t)key, 5, 17}, .live = FEN_IMAGE_OBJECT};
    fen_trap_location = NULL;
    outcome got = record_under_test(&args);
    if (mode) {
        for (int i = 0; i < 7; i++)
            if (record->fields[i] != (uintptr_t)before[i]) return 0;
        if (mode == 1) fen_drop(record);
    }
    if (failure >= 0) {
        if (got.status != 1 || !fen_trap_location) return 0;
        const char **site = &sites[odd][failure];
        if (!*site) *site = fen_trap_location;
        if (*site != fen_trap_location || (failure && *site == sites[odd][failure-1])) return 0;
    } else {
        if (got.status || fen_trap_location || !got.value || got.value->tag != 10) return 0;
        if ((got.value == record) != (mode == 0)) return 0;
        before[first]++;
        before[first+1] += 5;
        before[first+2] += 17;
        for (int i = 0; i < 7; i++)
            if (got.value->fields[i] != (uintptr_t)before[i]) return 0;
        fen_drop(got.value);
    }
    return !fen_live_objects();
}

int stream_process(size_t unused) {
    (void)unused;
    static const int64_t keys[] = {INT64_MIN, INT64_MIN+1, -3, -2, -1, 0, 1, 2, INT64_MAX-1, INT64_MAX};
    for (unsigned k = 0; k < sizeof keys / sizeof *keys; ++k)
        for (int failure = -1; failure < 3; failure++)
            for (int mode = 0; mode < 3; mode++)
                if (!one(mode,keys[k],failure)) return 2;
    return stream_write(0,"PASS\n",5);
}
