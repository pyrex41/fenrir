/* Standalone CLI benchmark & differential-test driver for Fenrir App 3 compiler. */
#include "heap.h"
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#ifdef FEN_PROFILE_HEAP
extern uint64_t fen_profile_allocations, fen_profile_collections;
#endif
typedef struct { uintptr_t value, status; } fen_outcome;
extern fen_outcome fen_bench_run(fen_object *);
extern fen_outcome fen_compile_one(fen_object *);

void fen_write(const char *s, size_t n) { fwrite(s, 1, n, stderr); }
void fen_write_i64(int64_t n) { fprintf(stderr, "%" PRId64, n); }

uint64_t fen_profile_clock_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc >= 4 && strcmp(argv[1], "one") == 0) {
        int64_t depth = atoll(argv[2]);
        int64_t seed = atoll(argv[3]);
        fen_object args = {
            .fields = {(uintptr_t)depth, (uintptr_t)seed},
            .live = FEN_IMAGE_OBJECT
        };
        fen_outcome out = fen_compile_one(&args);
        if (out.status) {
            fprintf(stderr, "trap %" PRIu64 "\n", (uint64_t)out.status);
            return 1;
        }
        fen_object *res = (fen_object *)out.value;
        printf("orig=%" PRId64 " opt=%" PRId64 " bc=%" PRId64 " hash=%" PRId64 " ok=%" PRId64 "\n",
               (int64_t)res->fields[0], (int64_t)res->fields[1],
               (int64_t)res->fields[2], (int64_t)res->fields[3],
               (int64_t)res->fields[4]);
#ifdef FEN_MEM_RC
        fen_drop(res);
#endif
        return 0;
    }

    int64_t iters = argc >= 2 ? atoll(argv[1]) : 500;
    int64_t depth = argc >= 3 ? atoll(argv[2]) : 9;

    fen_object args = {
        .fields = {(uintptr_t)iters, (uintptr_t)depth},
        .live = FEN_IMAGE_OBJECT
    };
    uint64_t t0 = fen_profile_clock_ns();
    fen_outcome out = fen_bench_run(&args);
    uint64_t t1 = fen_profile_clock_ns();
    if (out.status) {
        fprintf(stderr, "trap %" PRIu64 "\n", (uint64_t)out.status);
        return 1;
    }
    fen_object *res = (fen_object *)out.value;
    int64_t orig = (int64_t)res->fields[0];
    int64_t opt = (int64_t)res->fields[1];
    int64_t bc = (int64_t)res->fields[2];
    int64_t hash = (int64_t)res->fields[3];
    int64_t ok = (int64_t)res->fields[4];
#ifdef FEN_MEM_RC
    fen_drop(res);
#endif
    double ms = (double)(t1 - t0) / 1e6;
#ifdef FEN_PROFILE_HEAP
    printf("orig=%" PRId64 " opt=%" PRId64 " bc=%" PRId64 " hash=%" PRId64 " ok=%" PRId64 " ms=%.3f allocs=%" PRIu64 " gcs=%" PRIu64 "\n",
           orig, opt, bc, hash, ok, ms, fen_profile_allocations, fen_profile_collections);
#else
    printf("orig=%" PRId64 " opt=%" PRId64 " bc=%" PRId64 " hash=%" PRId64 " ok=%" PRId64 " ms=%.3f\n",
           orig, opt, bc, hash, ok, ms);
#endif
    return ok ? 0 : 1;
}
