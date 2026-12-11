/* Generic driver for ports of the Koka/Perceus-paper benchmark suite.
 * Build with -DRESULT_TUPLE2 for programs whose main returns (Tuple I64 I64). */
#include "heap.h"
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>

#ifdef FEN_PROFILE_HEAP
extern uint64_t fen_profile_allocations, fen_profile_collections;
uint64_t fen_profile_clock_ns(void) { return 0; }
#endif
typedef struct { uintptr_t value, status; } fen_outcome;
extern fen_outcome fen_koka_main(int64_t);

void fen_write(const char *s, size_t n) { fwrite(s, 1, n, stderr); }
void fen_write_i64(int64_t n) { fprintf(stderr, "%" PRId64, n); }

static int64_t g_n;
static int g_rc;

static void *run(void *unused) {
    (void)unused;
    fen_outcome out = fen_koka_main(g_n);
    if (out.status) {
        fprintf(stderr, "fenrir trap status %" PRIu64 "\n", (uint64_t)out.status);
        g_rc = 1;
        return NULL;
    }
#ifdef RESULT_TUPLE2
    fen_object *res = (fen_object *)out.value;
    printf("%" PRId64 ", %" PRId64 "\n", (int64_t)res->fields[0], (int64_t)res->fields[1]);
#elif defined(RESULT_DERIV)
    uintptr_t cur = out.value;
    int step = 1;
    while (cur != 0) {
        fen_object *node = (fen_object *)cur;
        if (node->pointer_mask == 0) break; /* Nil */
        printf("%d count: %" PRId64 "\n", step++, (int64_t)node->fields[0]);
        cur = node->fields[1];
    }
    printf("done\n");
#else
    printf("%" PRId64 "\n", (int64_t)out.value);
#endif
    return NULL;
}

/* Deeply recursive benchmarks (cfold's reassoc recurses ~2^19 deep) overflow the 8 MB default
 * main-thread stack, so run on a thread with a 2 GB lazily-committed stack. */
int main(int argc, char **argv) {
    g_n = argc >= 2 ? atoll(argv[1]) : 0;
    pthread_attr_t attr;
    pthread_attr_init(&attr);
    pthread_attr_setstacksize(&attr, (size_t)2 << 30);
    pthread_t t;
    if (pthread_create(&t, &attr, run, NULL) != 0) { perror("pthread_create"); return 1; }
    pthread_join(t, NULL);
#ifdef FEN_PROFILE_HEAP
    fprintf(stderr, "allocs=%" PRIu64 " gcs=%" PRIu64 "\n", fen_profile_allocations, fen_profile_collections);
#endif
    return g_rc;
}
