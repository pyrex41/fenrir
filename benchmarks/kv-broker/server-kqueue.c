/* Non-blocking kqueue KV & Pub-Sub broker hosting compiled Fenrir Perceus-RC store. */
#include "heap.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/event.h>
#include <sys/socket.h>
#include <unistd.h>

typedef struct { uintptr_t value, status; } fen_outcome;
extern fen_outcome fen_kv_init(int64_t);
extern fen_outcome fen_kv_exec(fen_object *);

void fen_write(const char *s, size_t n) { fwrite(s, 1, n, stderr); }
void fen_write_i64(int64_t n) { fprintf(stderr, "%" PRId64, n); }

#define MAX_CONNS 1024
#define MAX_TOPICS 16
#define READ_BUF_CAP 8192
#define WRITE_BUF_CAP 16384

typedef struct {
    int fd;
    size_t rlen;
    size_t wlen;
    size_t woff;
    uint16_t subs;
    int closing;
    int write_armed;
    char rbuf[READ_BUF_CAP];
    char wbuf[WRITE_BUF_CAP];
} conn_t;

static conn_t *conns[MAX_CONNS];
static int max_fd = 0;
static int kq_fd = -1;
static fen_object *app_state = NULL;

static void set_nonblock(int fd) {
    int flags = fcntl(fd, F_GETFL, 0);
    if (flags >= 0) fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

static void conn_close(conn_t *c) {
    if (!c) return;
    int fd = c->fd;
    if (fd >= 0 && fd < MAX_CONNS) conns[fd] = NULL;
    close(fd);
    free(c);
}

static void arm_write(conn_t *c, int enable) {
    if (c->write_armed == enable) return;
    struct kevent ev;
    EV_SET(&ev, c->fd, EVFILT_WRITE, enable ? (EV_ADD | EV_ENABLE) : EV_DELETE, 0, 0, c);
    kevent(kq_fd, &ev, 1, NULL, 0, NULL);
    c->write_armed = enable;
}

static void flush_writes(conn_t *c) {
    while (c->woff < c->wlen) {
        ssize_t n = write(c->fd, c->wbuf + c->woff, c->wlen - c->woff);
        if (n > 0) {
            c->woff += (size_t)n;
        } else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) {
            arm_write(c, 1);
            return;
        } else {
            conn_close(c);
            return;
        }
    }
    c->wlen = 0;
    c->woff = 0;
    if (c->write_armed) arm_write(c, 0);
    if (c->closing) conn_close(c);
}

static int queue_bytes(conn_t *c, const char *s, size_t n) {
    if (WRITE_BUF_CAP - c->wlen < n) {
        flush_writes(c);
        if (!conns[c->fd]) return -1;
        if (WRITE_BUF_CAP - c->wlen < n) return -1;
    }
    memcpy(c->wbuf + c->wlen, s, n);
    c->wlen += n;
    return 0;
}

static int parse_i64_tok(const char *s, size_t len, size_t *pos, int64_t *out) {
    size_t i = *pos;
    while (i < len && s[i] == ' ') ++i;
    if (i >= len) return 0;
    int neg = 0;
    if (s[i] == '-') { neg = 1; ++i; }
    if (i >= len || s[i] < '0' || s[i] > '9') return 0;
    uint64_t acc = 0;
    while (i < len && s[i] >= '0' && s[i] <= '9') {
        uint64_t d = (uint64_t)(s[i] - '0');
        if (acc > (UINT64_MAX - d) / 10) return 0;
        acc = acc * 10 + d;
        ++i;
    }
    if (neg) {
        if (acc > (uint64_t)INT64_MAX + 1) return 0;
        *out = acc == (uint64_t)INT64_MAX + 1 ? INT64_MIN : -(int64_t)acc;
    } else {
        if (acc > (uint64_t)INT64_MAX) return 0;
        *out = (int64_t)acc;
    }
    *pos = i;
    return 1;
}

/* Returns 1 if handled as Pub-Sub command, 0 to dispatch to Fenrir kv-exec. */
static int try_pubsub(conn_t *c, const char *line, size_t len) {
    char out[64];
    if (len >= 10 && memcmp(line, "SUBSCRIBE ", 10) == 0) {
        size_t pos = 10;
        int64_t topic = 0;
        if (!parse_i64_tok(line, len, &pos, &topic) || topic < 0 || topic >= MAX_TOPICS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
        } else {
            c->subs |= (uint16_t)(1u << topic);
            queue_bytes(c, "+OK\r\n", 5);
        }
        return 1;
    }
    if (len >= 12 && memcmp(line, "UNSUBSCRIBE ", 12) == 0) {
        size_t pos = 12;
        int64_t topic = 0;
        if (!parse_i64_tok(line, len, &pos, &topic) || topic < 0 || topic >= MAX_TOPICS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
        } else {
            c->subs &= (uint16_t)~(1u << topic);
            queue_bytes(c, "+OK\r\n", 5);
        }
        return 1;
    }
    if (len >= 8 && memcmp(line, "PUBLISH ", 8) == 0) {
        size_t pos = 8;
        int64_t topic = 0, val = 0;
        if (!parse_i64_tok(line, len, &pos, &topic) || topic < 0 || topic >= MAX_TOPICS ||
            !parse_i64_tok(line, len, &pos, &val)) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return 1;
        }
        char msg[64];
        int mlen = snprintf(msg, sizeof msg, "MSG %" PRId64 " %" PRId64 "\r\n", topic, val);
        uint16_t mask = (uint16_t)(1u << topic);
        int64_t delivered = 0;
        for (int fd = 0; fd <= max_fd; ++fd) {
            conn_t *peer = conns[fd];
            if (peer && !peer->closing && (peer->subs & mask)) {
                if (queue_bytes(peer, msg, (size_t)mlen) == 0) {
                    ++delivered;
                    if (peer != c) flush_writes(peer);
                }
            }
        }
        int n = snprintf(out, sizeof out, ":%" PRId64 "\r\n", delivered);
        if (conns[c->fd]) queue_bytes(c, out, (size_t)n);
        return 1;
    }
    return 0;
}

static void handle_line(conn_t *c, const char *line, size_t len) {
    if (len == 0) return;
    if (try_pubsub(c, line, len)) return;

    static struct { fen_object hdr; unsigned char data[READ_BUF_CAP]; } req_obj = {
        .hdr = {.tag = FEN_BYTE_LEAF_TAG, .live = FEN_IMAGE_OBJECT}
    };
    req_obj.hdr.fields[0] = (uintptr_t)len;
    memcpy(req_obj.data, line, len);

    fen_object args = {
        .fields = {(uintptr_t)app_state, (uintptr_t)&req_obj.hdr},
        .live = FEN_IMAGE_OBJECT
    };
    fen_outcome out = fen_kv_exec(&args);
    if (out.status) {
        fprintf(stderr, "fenrir trap status %" PRIu64 "\n", (uint64_t)out.status);
        exit(1);
    }
    fen_object *reply = (fen_object *)out.value;
    fen_object *new_state = (fen_object *)reply->fields[0];
    int64_t kind = (int64_t)reply->fields[1];
    int64_t v1 = (int64_t)reply->fields[2];
    int64_t v2 = (int64_t)reply->fields[3];
    int64_t v3 = (int64_t)reply->fields[4];
#ifdef FEN_MEM_RC
    fen_dup(new_state);
    fen_drop(reply);
#endif
    app_state = new_state;

    char resp[96];
    int n = 0;
    switch (kind) {
        case 0: n = snprintf(resp, sizeof resp, "+OK\r\n"); break;
        case 1: n = snprintf(resp, sizeof resp, "$%" PRId64 "\r\n", v1); break;
        case 2: n = snprintf(resp, sizeof resp, "$-1\r\n"); break;
        case 3: n = snprintf(resp, sizeof resp, ":%" PRId64 "\r\n", v1); break;
        case 4: n = snprintf(resp, sizeof resp, "+PONG\r\n"); break;
        case 5: n = snprintf(resp, sizeof resp, "*%" PRId64 " %" PRId64 " %" PRId64 "\r\n", v1, v2, v3); break;
        case 6: n = snprintf(resp, sizeof resp, "-ERR no_snapshot\r\n"); break;
        case 8: n = snprintf(resp, sizeof resp, "+BYE\r\n"); c->closing = 1; break;
        default: n = snprintf(resp, sizeof resp, "-ERR bad_cmd\r\n"); break;
    }
    queue_bytes(c, resp, (size_t)n);
}

static void handle_read(conn_t *c) {
    int eof = 0;
    for (;;) {
        if (c->rlen == READ_BUF_CAP) {
            queue_bytes(c, "-ERR line_too_long\r\n", 20);
            c->closing = 1;
            flush_writes(c);
            return;
        }
        ssize_t n = read(c->fd, c->rbuf + c->rlen, READ_BUF_CAP - c->rlen);
        if (n > 0) {
            c->rlen += (size_t)n;
        } else if (n == 0) {
            if (c->rlen == 0 && c->wlen == 0) { conn_close(c); return; }
            eof = 1;
            break;
        } else if (errno == EAGAIN || errno == EWOULDBLOCK) {
            break;
        } else {
            conn_close(c);
            return;
        }
    }

    size_t consumed = 0;
    while (consumed < c->rlen && !c->closing) {
        char *nl = memchr(c->rbuf + consumed, '\n', c->rlen - consumed);
        if (!nl) break;
        size_t line_len = (size_t)(nl - (c->rbuf + consumed));
        size_t clean_len = line_len;
        if (clean_len > 0 && c->rbuf[consumed + clean_len - 1] == '\r') --clean_len;
        handle_line(c, c->rbuf + consumed, clean_len);
        if (!conns[c->fd]) return;
        consumed += line_len + 1;
    }
    if (consumed > 0) {
        memmove(c->rbuf, c->rbuf + consumed, c->rlen - consumed);
        c->rlen -= consumed;
    }
    if (eof) c->closing = 1;
    if (c->wlen > 0 || c->closing) flush_writes(c);
}

int main(int argc, char **argv) {
    signal(SIGPIPE, SIG_IGN);
    int port = argc >= 2 ? atoi(argv[1]) : 0;

    fen_outcome init = fen_kv_init(0);
    if (init.status) {
        fprintf(stderr, "kv_init trap %" PRIu64 "\n", (uint64_t)init.status);
        return 1;
    }
    app_state = (fen_object *)init.value;

    int lfd = socket(AF_INET, SOCK_STREAM, 0);
    if (lfd < 0) { perror("socket"); return 1; }
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    setsockopt(lfd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
    set_nonblock(lfd);

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof addr);
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)port);
    if (bind(lfd, (struct sockaddr *)&addr, sizeof addr) < 0) { perror("bind"); return 1; }
    if (listen(lfd, 512) < 0) { perror("listen"); return 1; }

    socklen_t alen = sizeof addr;
    getsockname(lfd, (struct sockaddr *)&addr, &alen);
    fprintf(stderr, "listening 127.0.0.1:%d\n", ntohs(addr.sin_port));
    fflush(stderr);

    kq_fd = kqueue();
    if (kq_fd < 0) { perror("kqueue"); return 1; }
    struct kevent kev;
    EV_SET(&kev, lfd, EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, NULL);
    kevent(kq_fd, &kev, 1, NULL, 0, NULL);

    struct kevent events[128];
    for (;;) {
        int nev = kevent(kq_fd, NULL, 0, events, 128, NULL);
        if (nev < 0) {
            if (errno == EINTR) continue;
            perror("kevent");
            return 1;
        }
        for (int i = 0; i < nev; ++i) {
            if ((int)events[i].ident == lfd) {
                for (;;) {
                    int cfd = accept(lfd, NULL, NULL);
                    if (cfd < 0) {
                        if (errno == EAGAIN || errno == EWOULDBLOCK) break;
                        break;
                    }
                    if (cfd >= MAX_CONNS) { close(cfd); continue; }
                    set_nonblock(cfd);
                    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
                    conn_t *c = calloc(1, sizeof *c);
                    c->fd = cfd;
                    conns[cfd] = c;
                    if (cfd > max_fd) max_fd = cfd;
                    struct kevent cev;
                    EV_SET(&cev, cfd, EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, c);
                    kevent(kq_fd, &cev, 1, NULL, 0, NULL);
                }
            } else {
                int fd = (int)events[i].ident;
                if (fd < 0 || fd >= MAX_CONNS || !conns[fd]) continue;
                conn_t *c = conns[fd];
                if (events[i].filter == EVFILT_READ) handle_read(c);
                else if (events[i].filter == EVFILT_WRITE) flush_writes(c);
            }
        }
    }
    return 0;
}
