#define _POSIX_C_SOURCE 200809L
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef struct { int64_t value; uint64_t status; } pair;
extern pair c_fn(int64_t x);
extern pair fenrir_fn(int64_t x);

static uint64_t now(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts)) exit(2);
    return (uint64_t)ts.tv_sec * UINT64_C(1000000000) + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    if (!strcmp(argv[1], "probe")) {
        for (int i = 2; i < argc; i++) {
            int64_t x = strtoimax(argv[i], NULL, 10);
            pair a = fenrir_fn(x), b = c_fn(x);
            if (a.status != b.status || (!a.status && a.value != b.value)) return 1;
            if (a.status) printf("%" PRIu64 "\n", a.status);
            else printf("0:%" PRId64 "\n", a.value);
        }
        return 0;
    }
    if (argc != 3 || (strcmp(argv[1], "c") && strcmp(argv[1], "fenrir"))) return 2;
    pair (*fn)(int64_t) = !strcmp(argv[1], "c") ? c_fn : fenrir_fn;
    uint64_t n = strtoumax(argv[2], NULL, 10), sum = 0;
    for (uint64_t i = 0; i < 4096; i++) {
        pair p = fn((int64_t)((i * UINT64_C(2654435761)) & 255) - 32);
        sum += p.status ? p.status : (uint64_t)p.value;
    }
    uint64_t start = now();
    for (uint64_t i = 0; i < n; i++) {
        // Vary runtime inputs; wrap only the benchmark checksum, not the kernels.
        pair p = fn((int64_t)((i * UINT64_C(2654435761)) & 255) - 32);
        sum += p.status ? p.status : (uint64_t)p.value;
    }
    printf("%" PRIu64 " %" PRIu64 "\n", now() - start, sum);
    return 0;
}
