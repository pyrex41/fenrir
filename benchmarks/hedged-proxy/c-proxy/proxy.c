/* App 4 C reference: event-driven timer/state-machine hedged-request proxy
 * with manual task/timer teardown matching Fenrir C1 & Rust Tokio semantics. */
#include <inttypes.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

typedef enum {
    EV_REPLICA = 0,
    EV_TIMEOUT = 1
} ev_kind_t;

typedef struct {
    int active;
    ev_kind_t kind;
    int rid;
    int64_t deadline_ns;
    int64_t lat_us;
    int is_err;
    int64_t val;
} task_t;

static int64_t next_rng(int64_t s) {
    int64_t v = s * 1103515245 + 12345;
    int64_t r = v % 2147483647;
    return r < 0 ? r + 2147483647 : r;
}

static int64_t mod_pos(int64_t x, int64_t m) {
    int64_t r = x % m;
    return r < 0 ? r + m : r;
}

static int64_t hash_step(int64_t h, int64_t x) {
    int64_t v = h * 131 + (x + 1000007);
    int64_t r = v % 1000000007;
    return r < 0 ? r + 1000000007 : r;
}

static int64_t replica_lat(int64_t s) {
    if (mod_pos(s, 100) < 15) return 5000 + mod_pos(next_rng(s), 20000);
    return 100 + mod_pos(next_rng(s), 400);
}

static int replica_err(int64_t s) {
    return mod_pos(next_rng(next_rng(s)), 100) < 10;
}

typedef struct { int64_t st, val, lat; } hedge_res_t;

static hedge_res_t hedge_one(int64_t req_id, int64_t seed) {
    int64_t s0 = next_rng(seed);
    int64_t s1 = next_rng(s0);
    int64_t s2 = next_rng(s1);
    int64_t seeds[3] = {s0, s1, s2};

    task_t tasks[4];
    for (int i = 0; i < 3; ++i) {
        int64_t lat = replica_lat(seeds[i]);
        tasks[i] = (task_t){
            .active = 1,
            .kind = EV_REPLICA,
            .rid = i,
            .deadline_ns = lat * 1000,
            .lat_us = lat,
            .is_err = replica_err(seeds[i]),
            .val = req_id * 10 + i
        };
    }
    tasks[3] = (task_t){
        .active = 1,
        .kind = EV_TIMEOUT,
        .rid = 3,
        .deadline_ns = 3000000,
        .lat_us = 3000,
        .is_err = 0,
        .val = 0
    };

    int errs = 0;
    hedge_res_t out = {1, 0, 3000};
    for (;;) {
        if (errs >= 3) {
            out = (hedge_res_t){2, 0, 0};
            break;
        }
        int best = -1;
        for (int i = 0; i < 4; ++i) {
            if (!tasks[i].active) continue;
            if (best < 0 || tasks[i].deadline_ns < tasks[best].deadline_ns) best = i;
        }
        if (best < 0) {
            out = (hedge_res_t){1, 0, 3000};
            break;
        }
        tasks[best].active = 0;
        if (tasks[best].kind == EV_TIMEOUT) {
            out = (hedge_res_t){1, 0, 3000};
            break;
        }
        if (tasks[best].is_err) {
            ++errs;
            continue;
        }
        out = (hedge_res_t){0, tasks[best].val, tasks[best].lat_us};
        break;
    }

    /* Manual cancellation/teardown of all remaining tasks */
    for (int i = 0; i < 4; ++i) tasks[i].active = 0;
    return out;
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    int64_t n = argc >= 2 ? atoll(argv[1]) : 1000;
    uint64_t t0 = now_ns();
    int64_t ok_cnt = 0, to_cnt = 0, err_cnt = 0, sum_lat = 0, acc_hash = 17;
    for (int64_t i = 0; i < n; ++i) {
        hedge_res_t r = hedge_one(i, 1000 + i * 7919);
        if (r.st == 0) ++ok_cnt;
        else if (r.st == 1) ++to_cnt;
        else ++err_cnt;
        sum_lat += r.lat;
        acc_hash = hash_step(hash_step(acc_hash, r.st), r.val);
    }
    uint64_t t1 = now_ns();
    printf("(tuple %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 " %" PRId64 ")\n",
           ok_cnt, to_cnt, err_cnt, sum_lat, acc_hash);
    fprintf(stderr, "ms=%.3f\n", (double)(t1 - t0) / 1e6);
    return 0;
}
