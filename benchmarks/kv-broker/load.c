/* Multi-threaded TCP load generator for App 2 (KV & Pub-Sub Broker).
 * Usage: load <port> <regime: steady|snapshots> <threads> <ops_per_thread> */
#include <arpa/inet.h>
#include <inttypes.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <time.h>
#include <unistd.h>

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int connect_port(int port) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return -1;
    int one = 1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
    struct sockaddr_in addr;
    memset(&addr, 0, sizeof addr);
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)port);
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static int send_all(int fd, const char *buf, size_t len) {
    size_t off = 0;
    while (off < len) {
        ssize_t n = write(fd, buf + off, len - off);
        if (n <= 0) return -1;
        off += (size_t)n;
    }
    return 0;
}

static int recv_line(int fd, char *buf, size_t cap) {
    size_t len = 0;
    while (len + 1 < cap) {
        char ch;
        ssize_t n = read(fd, &ch, 1);
        if (n <= 0) return -1;
        buf[len++] = ch;
        if (ch == '\n') {
            buf[len] = '\0';
            return (int)len;
        }
    }
    return -1;
}

/* Protocol mode (argv[5]):
 *   default    : Fenrir line protocol
 *   "resp"     : Redis RESP protocol (steady regime only)
 *   "memcached": Memcached ASCII protocol (steady regime only) */
static int g_proto = 0; /* 0=line, 1=resp, 2=memcached */

static int fmt_set(char *req, size_t cap, int key, int64_t val) {
    char k[16], v[24];
    int lk = snprintf(k, sizeof k, "%d", key);
    int lv = snprintf(v, sizeof v, "%" PRId64, val);
    if (g_proto == 1) return snprintf(req, cap, "*3\r\n$3\r\nSET\r\n$%d\r\n%s\r\n$%d\r\n%s\r\n", lk, k, lv, v);
    if (g_proto == 2) return snprintf(req, cap, "set %s 0 0 %d\r\n%s\r\n", k, lv, v);
    return snprintf(req, cap, "SET %d %" PRId64 "\r\n", key, val);
}

static int fmt_get(char *req, size_t cap, int key) {
    char k[16];
    int lk = snprintf(k, sizeof k, "%d", key);
    if (g_proto == 1) return snprintf(req, cap, "*2\r\n$3\r\nGET\r\n$%d\r\n%s\r\n", lk, k);
    if (g_proto == 2) return snprintf(req, cap, "get %s\r\n", k);
    return snprintf(req, cap, "GET %d\r\n", key);
}

/* One reply: a status/int line, or in RESP mode a bulk string ($N then payload line),
 * or in memcached mode VALUE <k> <flags> <bytes>\r\n<payload>\r\nEND\r\n. */
static int recv_reply(int fd, char *buf, size_t cap) {
    int n = recv_line(fd, buf, cap);
    if (n <= 0) return n;
    if (g_proto == 1 && buf[0] == '$' && buf[1] != '-') {
        char tmp[128];
        if (recv_line(fd, tmp, sizeof tmp) < 0) return -1;
    } else if (g_proto == 2 && strncmp(buf, "VALUE ", 6) == 0) {
        char tmp[128];
        if (recv_line(fd, tmp, sizeof tmp) < 0) return -1; /* payload */
        if (recv_line(fd, tmp, sizeof tmp) < 0) return -1; /* END */
    }
    return n;
}

typedef struct {
    int tid;
    int port;
    int regime; /* 0 = steady, 1 = snapshots */
    int ops;
    uint64_t *lats;
    int errors;
} worker_t;

static void *worker_fn(void *arg) {
    worker_t *w = (worker_t *)arg;
    int fd = connect_port(w->port);
    if (fd < 0) { w->errors = w->ops; return NULL; }

    char req[64], resp[128];
    uint64_t state = (uint64_t)(w->tid * 2654435761u + 17);
    int sid = w->tid % 4;
    int snap_key = (w->tid * 13) & 255;

    for (int i = 0; i < w->ops; ++i) {
        state = state * 6364136223846793005ULL + 1442695040888963407ULL;
        int key = (int)((state >> 32) & 255);
        int64_t val = (int64_t)(state & 0xFFFFF);
        int rlen = 0;

        if (w->regime == 0) {
            /* Regime A: 50/50 SET/GET, 0 snapshots */
            if (i & 1) rlen = fmt_get(req, sizeof req, key);
            else rlen = fmt_set(req, sizeof req, key, val);
        } else {
            /* Regime B: interleaved SNAPSHOT -> 5x SET (CoW) -> SNAP_GET -> SNAP_CLOSE */
            int phase = i & 7;
            if (phase == 0) rlen = snprintf(req, sizeof req, "SNAPSHOT %d\r\n", sid);
            else if (phase <= 5) rlen = snprintf(req, sizeof req, "SET %d %" PRId64 "\r\n", key, val);
            else if (phase == 6) rlen = snprintf(req, sizeof req, "SNAP_GET %d %d\r\n", sid, snap_key);
            else rlen = snprintf(req, sizeof req, "SNAP_CLOSE %d\r\n", sid);
        }

        uint64_t t0 = now_ns();
        if (send_all(fd, req, (size_t)rlen) < 0 || recv_reply(fd, resp, sizeof resp) < 0) {
            ++w->errors;
            break;
        }
        w->lats[i] = now_ns() - t0;
    }

    close(fd);
    return NULL;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

int main(int argc, char **argv) {
    if (argc < 5) {
        fprintf(stderr, "usage: load <port> <steady|snapshots> <threads> <ops_per_thread>\n");
        return 1;
    }
    int port = atoi(argv[1]);
    int regime = strcmp(argv[2], "snapshots") == 0 ? 1 : 0;
    if (argc >= 6) {
        if (strcmp(argv[5], "resp") == 0) g_proto = 1;
        else if (strcmp(argv[5], "memcached") == 0) g_proto = 2;
    }
    if (g_proto && regime) { fprintf(stderr, "external protocol modes support only the steady regime\n"); return 2; }
    int nthreads = atoi(argv[3]);
    int ops = atoi(argv[4]);

    /* Pre-warm all 256 keys so tree is populated before timing starts. */
    int wfd = connect_port(port);
    if (wfd < 0) { perror("warmup connect"); return 1; }
    char req[64], resp[128];
    for (int k = 0; k < 256; ++k) {
        int n = fmt_set(req, sizeof req, k, k * 10);
        if (send_all(wfd, req, (size_t)n) < 0 || recv_line(wfd, resp, sizeof resp) < 0) {
            fprintf(stderr, "warmup failed\n");
            close(wfd);
            return 1;
        }
    }
    close(wfd);

    size_t total = (size_t)nthreads * (size_t)ops;
    uint64_t *all_lats = calloc(total, sizeof(uint64_t));
    worker_t *workers = calloc((size_t)nthreads, sizeof(worker_t));
    pthread_t *threads = calloc((size_t)nthreads, sizeof(pthread_t));

    uint64_t t0 = now_ns();
    for (int i = 0; i < nthreads; ++i) {
        workers[i] = (worker_t){
            .tid = i, .port = port, .regime = regime, .ops = ops,
            .lats = all_lats + (size_t)i * (size_t)ops, .errors = 0
        };
        pthread_create(&threads[i], NULL, worker_fn, &workers[i]);
    }
    int errors = 0;
    for (int i = 0; i < nthreads; ++i) {
        pthread_join(threads[i], NULL);
        errors += workers[i].errors;
    }
    uint64_t elapsed_ns = now_ns() - t0;

    if (errors) {
        fprintf(stderr, "errors: %d\n", errors);
        return 1;
    }
    qsort(all_lats, total, sizeof(uint64_t), cmp_u64);
    double rps = (double)total / ((double)elapsed_ns / 1e9);
    double p50 = (double)all_lats[total * 50 / 100] / 1000.0;
    double p99 = (double)all_lats[total * 99 / 100] / 1000.0;
    double p999 = (double)all_lats[total * 999 / 1000] / 1000.0;
    printf("rps=%.1f p50_us=%.1f p99_us=%.1f p999_us=%.1f\n", rps, p50, p99, p999);
    free(all_lats);
    free(workers);
    free(threads);
    return 0;
}
