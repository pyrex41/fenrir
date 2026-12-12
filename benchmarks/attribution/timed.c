#ifndef __APPLE__
#define _POSIX_C_SOURCE 200809L
#endif
#include <inttypes.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

struct outcome { int64_t value; uint64_t status; };
extern struct outcome fenrir_entry(int64_t);
void fen_write(const char *s, size_t n) { fwrite(s, 1, n, stderr); }
void fen_write_i64(int64_t v) { fprintf(stderr, "%" PRId64, v); }

static uint64_t nanos(void) {
#ifdef __APPLE__
    return clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
#else
    struct timespec t;
    if (clock_gettime(CLOCK_MONOTONIC, &t)) abort();
    return (uint64_t)t.tv_sec * 1000000000 + t.tv_nsec;
#endif
}

#ifdef BLOCKS
uint64_t hits[BLOCKS];
#endif

int main(int argc, char **argv) {
    if (argc != 2) return 2;
    char *end;
    long rounds = strtol(argv[1], &end, 10);
    if (*end || rounds < 0 || rounds > 100000) return 2;
    uint64_t start = nanos();
    struct outcome result = fenrir_entry(rounds);
    uint64_t elapsed = nanos() - start;
    if (result.status) return 1;
    printf("%" PRId64 " %" PRIu64 "\n", result.value, elapsed);
#ifdef BLOCKS
    for (size_t i = 0; i < BLOCKS; ++i) printf("%" PRIu64 "\n", hits[i]);
#endif
}
