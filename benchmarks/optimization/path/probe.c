#include "heap.h"
#include "stream-io.h"

typedef struct { fen_object *value; uintptr_t status; } outcome;
extern outcome path_under_test(fen_object *);
extern fen_object *fen_allocate_full(unsigned mask, unsigned tag);
extern const char *fen_trap_location;
static fen_object vacant = {.tag = 9, .live = FEN_IMAGE_OBJECT << 2};

static int one(int64_t key, int sharing, int failure) {
    int index = key < 0 ? 0 : (key % 16) / 2;
    int first = key % 2 == 0 ? 1 : 4;
    fen_object *leaf = fen_allocate_full(0,10);
    fen_object *parent = fen_allocate_full(255,12);
    if (!leaf || !parent) return 0;
    int64_t before[7] = {0,1,2,3,4,5,6};
    if (failure >= 0) before[first+failure] = INT64_MAX;
    for (int i = 0; i < 7; ++i) leaf->fields[i] = before[i];
    for (int i = 0; i < 8; ++i) parent->fields[i] = (uintptr_t)(i == index ? leaf : &vacant);
    if (sharing == 1) fen_dup(parent);
    if (sharing == 2) fen_dup(leaf);
    if (sharing == 3) {
        fen_dup(leaf);
        parent->fields[index ^ 1] = (uintptr_t)leaf;
    }
    fen_object args = {.fields = {(uintptr_t)parent, (uintptr_t)key, 10, 100}, .live = FEN_IMAGE_OBJECT};
    fen_trap_location = NULL;
    outcome got = path_under_test(&args);
    if (sharing == 1 || sharing == 2 || (sharing == 3 && !got.status)) {
        if (sharing == 1 && parent->fields[index] != (uintptr_t)leaf) return 0;
        for (int i = 0; i < 7; ++i) if (leaf->fields[i] != (uintptr_t)before[i]) return 0;
    }
    if (failure >= 0) {
        if (got.status != 1 || !fen_trap_location) return 0;
    } else {
        if (got.status || fen_trap_location || !got.value || got.value->tag != 12) return 0;
        fen_object *updated = (fen_object *)got.value->fields[index];
        if (!updated || updated->tag != 10 || (sharing && updated == leaf)) return 0;
        if (sharing == 1 && got.value == parent) return 0;
        for (int i = 0; i < 8; ++i) if (i != index) {
            fen_object *want = sharing == 3 && i == (index ^ 1) ? leaf : &vacant;
            if (got.value->fields[i] != (uintptr_t)want) return 0;
        }
        before[first]++;
        before[first+1] += 10;
        before[first+2] += 100;
        for (int i = 0; i < 7; ++i) if (updated->fields[i] != (uintptr_t)before[i]) return 0;
        fen_drop(got.value);
    }
    if (sharing == 1) fen_drop(parent);
    if (sharing == 2) fen_drop(leaf);
    return !fen_live_objects();
}

int stream_process(size_t unused) {
    (void)unused;
    for (int i = -2; i < 18; ++i) {
        int64_t key = i == 16 ? INT64_MIN : i == 17 ? INT64_MAX : i;
        for (int sharing = 0; sharing < 4; ++sharing)
            for (int failure = -1; failure < 3; ++failure)
                if (!one(key,sharing,failure)) return 2;
    }
    return stream_write(0,"PASS\n",5);
}
