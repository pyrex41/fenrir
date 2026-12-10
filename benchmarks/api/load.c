/* Multi-connection keep-alive HTTP/1.1 load generator with exact per-request latency percentiles. */
#include <arpa/inet.h>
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

typedef struct {
    int port;
    int requests;
    int worker_id;
    uint64_t *latencies_ns;
    int errors;
} worker_arg_t;

static int read_response(int fd, char *buf, size_t cap) {
    size_t got = 0;
    size_t head_end = 0;
    size_t content_len = 0;
    while (got < cap) {
        ssize_t n = read(fd, buf + got, cap - got);
        if (n <= 0) return -1;
        got += (size_t)n;
        if (!head_end) {
            for (size_t i = 0; i + 3 < got; ++i) {
                if (buf[i] == '\r' && buf[i+1] == '\n' && buf[i+2] == '\r' && buf[i+3] == '\n') {
                    head_end = i + 4;
                    const char *p = buf;
                    const char *end = buf + head_end;
                    while (p < end) {
                        const char *nl = memchr(p, '\n', (size_t)(end - p));
                        if (!nl) break;
                        if ((size_t)(nl - p) >= 15 && strncasecmp(p, "content-length:", 15) == 0) {
                            content_len = (size_t)strtoul(p + 15, NULL, 10);
                            break;
                        }
                        p = nl + 1;
                    }
                    break;
                }
            }
        }
        if (head_end && got >= head_end + content_len) return 0;
    }
    return -1;
}

static void *worker_fn(void *arg) {
    worker_arg_t *w = (worker_arg_t *)arg;
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    int one = 1;
    setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
    struct sockaddr_in addr = {0};
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)w->port);
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) < 0) {
        w->errors = w->requests;
        close(fd);
        return NULL;
    }

    char req_post[256], req_get[256], rbuf[1024];
    int id = w->worker_id & 63;
    int post_len = snprintf(req_post, sizeof req_post,
        "POST /orders HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\n"
        "Content-Type: application/json\r\nContent-Length: %d\r\n\r\n{\"id\":%d,\"amount\":123}",
        id < 10 ? 21 : 22, id);
    int get_len = snprintf(req_get, sizeof req_get,
        "GET /orders/%d HTTP/1.1\r\nHost: localhost\r\nAuthorization: Bearer secret-token\r\n\r\n", id);

    /* Mixed realistic API workload: 50% POST /orders (write + Perceus reuse), 50% GET /orders/:id */
    for (int i = 0; i < w->requests; ++i) {
        const char *msg = (i & 1) == 0 ? req_post : req_get;
        size_t len = (size_t)((i & 1) == 0 ? post_len : get_len);
        uint64_t t0 = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
        if (write(fd, msg, len) != (ssize_t)len || read_response(fd, rbuf, sizeof rbuf) < 0) {
            w->errors++;
            break;
        }
        w->latencies_ns[i] = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - t0;
    }
    close(fd);
    return NULL;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
    return (x > y) - (x < y);
}

int main(int argc, char **argv) {
    if (argc != 4) {
        fprintf(stderr, "usage: load PORT CONNS REQS_PER_CONN\n");
        return 2;
    }
    int port = atoi(argv[1]);
    int nconns = atoi(argv[2]);
    int reqs = atoi(argv[3]);
    size_t total = (size_t)nconns * (size_t)reqs;
    uint64_t *all = calloc(total, sizeof(uint64_t));
    pthread_t *threads = calloc((size_t)nconns, sizeof(pthread_t));
    worker_arg_t *args = calloc((size_t)nconns, sizeof(worker_arg_t));

    uint64_t start = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW);
    for (int i = 0; i < nconns; ++i) {
        args[i] = (worker_arg_t){port, reqs, i, all + (size_t)i * (size_t)reqs, 0};
        pthread_create(&threads[i], NULL, worker_fn, &args[i]);
    }
    int errors = 0;
    for (int i = 0; i < nconns; ++i) {
        pthread_join(threads[i], NULL);
        errors += args[i].errors;
    }
    uint64_t elapsed_ns = clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) - start;
    qsort(all, total, sizeof(uint64_t), cmp_u64);
    double rps = (double)total / ((double)elapsed_ns / 1e9);
    printf("{\"total\":%zu,\"errors\":%d,\"rps\":%.1f,\"p50_us\":%.1f,\"p99_us\":%.1f,\"p999_us\":%.1f}\n",
           total, errors, rps,
           (double)all[(size_t)(total * 0.50)] / 1e3,
           (double)all[(size_t)(total * 0.99)] / 1e3,
           (double)all[(size_t)(total * 0.999)] / 1e3);
    free(all); free(threads); free(args);
    return errors ? 1 : 0;
}
