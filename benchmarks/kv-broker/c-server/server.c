/* Matched C kqueue KV & Pub-Sub broker with hand-written manual-RC CoW 4-way radix tree. */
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

#define MAX_CONNS 1024
#define MAX_TOPICS 16
#define MAX_SNAPS 4
#define READ_BUF_CAP 8192
#define WRITE_BUF_CAP 16384

/* ---- Manual-RC persistent 4-level 4-way radix tree (256 keys) ---- */
typedef struct {
    int present;
    int64_t val;
} slot_t;

typedef struct {
    uint32_t rc;
    slot_t s[4];
} l1_t;

typedef struct {
    uint32_t rc;
    l1_t *c[4];
} l2_t;

typedef struct {
    uint32_t rc;
    l2_t *c[4];
} l3_t;

typedef struct {
    uint32_t rc;
    l3_t *c[4];
} tree_t;

static l1_t *l1_new(void) {
    l1_t *n = calloc(1, sizeof *n);
    n->rc = 1;
    return n;
}
static void l1_dup(l1_t *n) { if (n) ++n->rc; }
static void l1_drop(l1_t *n) { if (n && --n->rc == 0) free(n); }

static l2_t *l2_new(l1_t *a, l1_t *b, l1_t *c, l1_t *d) {
    l2_t *n = malloc(sizeof *n);
    n->rc = 1;
    n->c[0] = a; n->c[1] = b; n->c[2] = c; n->c[3] = d;
    return n;
}
static void l2_dup(l2_t *n) { if (n) ++n->rc; }
static void l2_drop(l2_t *n) {
    if (n && --n->rc == 0) {
        for (int i = 0; i < 4; ++i) l1_drop(n->c[i]);
        free(n);
    }
}

static l3_t *l3_new(l2_t *a, l2_t *b, l2_t *c, l2_t *d) {
    l3_t *n = malloc(sizeof *n);
    n->rc = 1;
    n->c[0] = a; n->c[1] = b; n->c[2] = c; n->c[3] = d;
    return n;
}
static void l3_dup(l3_t *n) { if (n) ++n->rc; }
static void l3_drop(l3_t *n) {
    if (n && --n->rc == 0) {
        for (int i = 0; i < 4; ++i) l2_drop(n->c[i]);
        free(n);
    }
}

static tree_t *tree_new(l3_t *a, l3_t *b, l3_t *c, l3_t *d) {
    tree_t *t = malloc(sizeof *t);
    t->rc = 1;
    t->c[0] = a; t->c[1] = b; t->c[2] = c; t->c[3] = d;
    return t;
}
static void tree_dup(tree_t *t) { if (t) ++t->rc; }
static void tree_drop(tree_t *t) {
    if (t && --t->rc == 0) {
        for (int i = 0; i < 4; ++i) l3_drop(t->c[i]);
        free(t);
    }
}

static tree_t *tree_init(void) {
    l1_t *l1 = l1_new();
    l1->rc = 4;
    l2_t *l2 = l2_new(l1, l1, l1, l1);
    l2->rc = 4;
    l3_t *l3 = l3_new(l2, l2, l2, l2);
    l3->rc = 4;
    return tree_new(l3, l3, l3, l3);
}

static slot_t tree_get(const tree_t *t, int64_t k) {
    if (k < 0 || k >= 256) return (slot_t){0, 0};
    int i0 = (int)((k >> 6) & 3);
    int i1 = (int)((k >> 4) & 3);
    int i2 = (int)((k >> 2) & 3);
    int i3 = (int)(k & 3);
    return t->c[i0]->c[i1]->c[i2]->s[i3];
}

static l1_t *l1_set(l1_t *n, int i, slot_t v) {
    if (n->rc == 1) {
        n->s[i] = v;
        return n;
    }
    l1_t *m = malloc(sizeof *m);
    *m = *n;
    m->rc = 1;
    m->s[i] = v;
    l1_drop(n);
    return m;
}

static l2_t *l2_set(l2_t *n, int idx, slot_t v) {
    int q = idx >> 2, r = idx & 3;
    if (n->rc == 1) {
        n->c[q] = l1_set(n->c[q], r, v);
        return n;
    }
    l2_t *m = malloc(sizeof *m);
    m->rc = 1;
    for (int i = 0; i < 4; ++i) {
        m->c[i] = n->c[i];
        l1_dup(m->c[i]);
    }
    m->c[q] = l1_set(m->c[q], r, v);
    l2_drop(n);
    return m;
}

static l3_t *l3_set(l3_t *n, int idx, slot_t v) {
    int q = idx >> 4, r = idx & 15;
    if (n->rc == 1) {
        n->c[q] = l2_set(n->c[q], r, v);
        return n;
    }
    l3_t *m = malloc(sizeof *m);
    m->rc = 1;
    for (int i = 0; i < 4; ++i) {
        m->c[i] = n->c[i];
        l2_dup(m->c[i]);
    }
    m->c[q] = l2_set(m->c[q], r, v);
    l3_drop(n);
    return m;
}

static tree_t *tree_set(tree_t *t, int64_t k, slot_t v) {
    int q = (int)((k >> 6) & 3), r = (int)(k & 63);
    if (t->rc == 1) {
        t->c[q] = l3_set(t->c[q], r, v);
        return t;
    }
    tree_t *m = malloc(sizeof *m);
    m->rc = 1;
    for (int i = 0; i < 4; ++i) {
        m->c[i] = t->c[i];
        l3_dup(m->c[i]);
    }
    m->c[q] = l3_set(m->c[q], r, v);
    tree_drop(t);
    return m;
}

/* ---- Broker state & kqueue server ---- */
static tree_t *live_tree = NULL;
static tree_t *snaps[MAX_SNAPS];
static int64_t key_count = 0;
static int64_t ops_count = 0;
static int64_t active_snaps = 0;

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

static void handle_line(conn_t *c, const char *line, size_t len) {
    if (len == 0) return;
    char resp[96];
    if (len >= 4 && memcmp(line, "GET ", 4) == 0) {
        size_t pos = 4;
        int64_t k = 0;
        if (!parse_i64_tok(line, len, &pos, &k)) { queue_bytes(c, "-ERR bad_cmd\r\n", 14); return; }
        ++ops_count;
        slot_t s = tree_get(live_tree, k);
        if (!s.present) queue_bytes(c, "$-1\r\n", 5);
        else { int n = snprintf(resp, sizeof resp, "$%" PRId64 "\r\n", s.val); queue_bytes(c, resp, (size_t)n); }
        return;
    }
    if (len >= 4 && memcmp(line, "SET ", 4) == 0) {
        size_t pos = 4;
        int64_t k = 0, v = 0;
        if (!parse_i64_tok(line, len, &pos, &k) || !parse_i64_tok(line, len, &pos, &v) || k < 0 || k >= 256) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return;
        }
        slot_t cur = tree_get(live_tree, k);
        if (!cur.present) ++key_count;
        live_tree = tree_set(live_tree, k, (slot_t){1, v});
        ++ops_count;
        queue_bytes(c, "+OK\r\n", 5);
        return;
    }
    if (len >= 4 && memcmp(line, "DEL ", 4) == 0) {
        size_t pos = 4;
        int64_t k = 0;
        if (!parse_i64_tok(line, len, &pos, &k) || k < 0 || k >= 256) {
            queue_bytes(c, ":0\r\n", 4);
            return;
        }
        ++ops_count;
        slot_t cur = tree_get(live_tree, k);
        if (!cur.present) {
            queue_bytes(c, ":0\r\n", 4);
        } else {
            live_tree = tree_set(live_tree, k, (slot_t){0, 0});
            --key_count;
            queue_bytes(c, ":1\r\n", 4);
        }
        return;
    }
    if (len >= 9 && memcmp(line, "SNAPSHOT ", 9) == 0) {
        size_t pos = 9;
        int64_t sid = 0;
        if (!parse_i64_tok(line, len, &pos, &sid) || sid < 0 || sid >= MAX_SNAPS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return;
        }
        if (snaps[sid]) tree_drop(snaps[sid]);
        else ++active_snaps;
        tree_dup(live_tree);
        snaps[sid] = live_tree;
        ++ops_count;
        queue_bytes(c, "+OK\r\n", 5);
        return;
    }
    if (len >= 9 && memcmp(line, "SNAP_GET ", 9) == 0) {
        size_t pos = 9;
        int64_t sid = 0, k = 0;
        if (!parse_i64_tok(line, len, &pos, &sid) || !parse_i64_tok(line, len, &pos, &k) || sid < 0 || sid >= MAX_SNAPS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return;
        }
        ++ops_count;
        if (!snaps[sid]) { queue_bytes(c, "-ERR no_snapshot\r\n", 18); return; }
        slot_t s = tree_get(snaps[sid], k);
        if (!s.present) queue_bytes(c, "$-1\r\n", 5);
        else { int n = snprintf(resp, sizeof resp, "$%" PRId64 "\r\n", s.val); queue_bytes(c, resp, (size_t)n); }
        return;
    }
    if (len >= 11 && memcmp(line, "SNAP_CLOSE ", 11) == 0) {
        size_t pos = 11;
        int64_t sid = 0;
        if (!parse_i64_tok(line, len, &pos, &sid) || sid < 0 || sid >= MAX_SNAPS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return;
        }
        if (snaps[sid]) {
            tree_drop(snaps[sid]);
            snaps[sid] = NULL;
            --active_snaps;
        }
        ++ops_count;
        queue_bytes(c, "+OK\r\n", 5);
        return;
    }
    if (len >= 10 && memcmp(line, "SUBSCRIBE ", 10) == 0) {
        size_t pos = 10;
        int64_t topic = 0;
        if (!parse_i64_tok(line, len, &pos, &topic) || topic < 0 || topic >= MAX_TOPICS) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
        } else {
            c->subs |= (uint16_t)(1u << topic);
            queue_bytes(c, "+OK\r\n", 5);
        }
        return;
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
        return;
    }
    if (len >= 8 && memcmp(line, "PUBLISH ", 8) == 0) {
        size_t pos = 8;
        int64_t topic = 0, val = 0;
        if (!parse_i64_tok(line, len, &pos, &topic) || topic < 0 || topic >= MAX_TOPICS ||
            !parse_i64_tok(line, len, &pos, &val)) {
            queue_bytes(c, "-ERR bad_cmd\r\n", 14);
            return;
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
        int n = snprintf(resp, sizeof resp, ":%" PRId64 "\r\n", delivered);
        if (conns[c->fd]) queue_bytes(c, resp, (size_t)n);
        return;
    }
    if (len >= 4 && memcmp(line, "PING", 4) == 0) {
        queue_bytes(c, "+PONG\r\n", 7);
        return;
    }
    if (len >= 5 && memcmp(line, "STATS", 5) == 0) {
        int n = snprintf(resp, sizeof resp, "*%" PRId64 " %" PRId64 " %" PRId64 "\r\n",
                         key_count, ops_count, active_snaps);
        queue_bytes(c, resp, (size_t)n);
        return;
    }
    if (len >= 4 && memcmp(line, "QUIT", 4) == 0) {
        queue_bytes(c, "+BYE\r\n", 6);
        c->closing = 1;
        return;
    }
    queue_bytes(c, "-ERR bad_cmd\r\n", 14);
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
    live_tree = tree_init();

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
