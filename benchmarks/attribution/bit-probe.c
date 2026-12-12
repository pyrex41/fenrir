#include "../../runtime/native/heap.h"
#ifdef __APPLE__
#include <stdio.h>
#else
#include <solo5.h>
#endif

typedef struct { int64_t value; uint64_t status; } outcome;
extern outcome probe_test(fen_object *args), probe_insert(fen_object *args);
extern const char *fen_trap_location;
static uint64_t sites;

void fen_write(const char *s, size_t n) {
#ifdef __APPLE__
    fwrite(s, 1, n, stdout);
#else
    solo5_console_write(s, n);
#endif
}
void fen_write_i64(int64_t n) { (void)n; }

static int one(int64_t mask, int64_t bit) {
    int64_t present = 0, sum = 0;
    unsigned status = 0;
    if (mask >= bit) {
        if (!bit) status = 2;
        else present = (mask / bit) % 2 == 1;
    }
    for (int i = 0; i < 2; ++i) {
        fen_object args = {.fields={(uintptr_t)mask,(uintptr_t)bit},.live=FEN_IMAGE_OBJECT};
        fen_trap_location = NULL;
        outcome got = i ? probe_insert(&args) : probe_test(&args);
        if (i && !status && !present && __builtin_add_overflow(mask,bit,&sum)) status = 1;
        if (got.status != status) return 0;
        if (status) {
            if (!fen_trap_location) return 0;
            for (const char *p = fen_trap_location; *p; ++p) sites = 31*sites + (unsigned char)*p;
        } else if (fen_trap_location || got.value != (i ? (present ? mask : sum) : present)) return 0;
    }
    return 1;
}

static int run(void) {
    static int64_t xs[256] = {INT64_MIN, INT64_MIN+1, -3, -2, -1, 0, INT64_MAX-1, INT64_MAX};
    size_t n = 8;
    for (int i = 0; i <= 62; ++i) {
        int64_t bit = INT64_C(1) << i;
        xs[n++] = bit-1;
        xs[n++] = bit;
        xs[n++] = bit+1;
    }
    for (size_t i = 0; i < n; ++i)
        for (size_t j = 0; j < n; ++j)
            if (!one(xs[i],xs[j])) return 2;
#ifdef FEN_MEM_RC
    if (fen_live_objects()) return 3;
#endif
    char line[17];
    for (int i = 0; i < 16; ++i) line[i] = "0123456789abcdef"[(sites >> (4*i)) & 15];
    line[16] = '\n';
    fen_write(line, sizeof line);
    return 0;
}
#ifdef __APPLE__
int main(void) { return run(); }
#else
int solo5_app_main(const struct solo5_start_info *info) { (void)info; return run(); }
#endif
