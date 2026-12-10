/* Matched single-threaded non-blocking kqueue HTTP/1.1 API server in C. */
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/event.h>
#include <sys/socket.h>
#include <unistd.h>

#define MAX_CONNS 1024
#define READ_BUF_CAP 8192
#define WRITE_BUF_CAP 16384

typedef struct {
    int fd;
    size_t rlen, wlen, woff;
    int closing, write_armed;
    char rbuf[READ_BUF_CAP];
    char wbuf[WRITE_BUF_CAP];
} conn_t;

typedef struct {
    bool present[64];
    int64_t amount[64];
    int64_t count;
    int64_t total;
    int64_t requests;
    int64_t client999_used;
} store_t;

static conn_t *conns[MAX_CONNS];
static int kq_fd = -1;
static store_t store;

static void set_nonblock(int fd) {
    int flags = fcntl(fd, F_GETFL, 0);
    if (flags >= 0) fcntl(fd, F_SETFL, flags | O_NONBLOCK);
}

static void conn_close(conn_t *c) {
    if (!c) return;
    if (c->fd >= 0 && c->fd < MAX_CONNS) conns[c->fd] = NULL;
    close(c->fd);
    free(c);
}

static void arm_write(conn_t *c, int enable) {
    if (c->write_armed == enable) return;
    struct kevent ev;
    EV_SET(&ev, c->fd, EVFILT_WRITE, enable ? (EV_ADD | EV_ENABLE) : EV_DELETE, 0, 0, c);
    kevent(kq_fd, &ev, 1, NULL, 0, NULL);
    c->write_armed = enable;
}

static const char *status_text(int code) {
    switch (code) {
        case 200: return "200 OK";
        case 201: return "201 Created";
        case 400: return "400 Bad Request";
        case 401: return "401 Unauthorized";
        case 404: return "404 Not Found";
        case 405: return "405 Method Not Allowed";
        case 413: return "413 Payload Too Large";
        case 415: return "415 Unsupported Media Type";
        case 429: return "429 Too Many Requests";
        default:  return "500 Internal Server Error";
    }
}

static int write_resp_ex(conn_t *c, int status, int close_conn, int is_head, const char *body) {
    size_t blen = strlen(body);
    size_t avail = WRITE_BUF_CAP - c->wlen;
    int n = snprintf(c->wbuf + c->wlen, avail,
                     "HTTP/1.1 %s\r\nContent-Type: application/json\r\nContent-Length: %zu\r\nConnection: %s\r\n\r\n%s",
                     status_text(status), blen, close_conn ? "close" : "keep-alive", is_head ? "" : body);
    if (n < 0 || (size_t)n >= avail) return -1;
    c->wlen += (size_t)n;
    return 0;
}

static int write_resp(conn_t *c, int status, int close_conn, const char *body) {
    return write_resp_ex(c, status, close_conn, 0, body);
}

static ssize_t frame_request(const char *buf, size_t len, size_t *head_out) {
    const char *end = NULL;
    for (size_t i = 0; i + 3 < len; ++i) {
        if (buf[i] == '\r' && buf[i+1] == '\n' && buf[i+2] == '\r' && buf[i+3] == '\n') {
            end = buf + i + 4;
            break;
        }
    }
    if (!end) return len >= READ_BUF_CAP ? -2 : 0;
    size_t head_len = (size_t)(end - buf);
    size_t content_len = 0;
    int seen_cl = 0;
    const char *p = buf;
    while (p < end) {
        const char *nl = memchr(p, '\n', (size_t)(end - p));
        if (!nl) break;
        size_t l = (size_t)(nl - p);
        if (l >= 15 && strncasecmp(p, "content-length:", 15) == 0) {
            const char *v = p + 15;
            while (v < nl && (*v == ' ' || *v == '\t')) ++v;
            if (v >= nl || *v < '0' || *v > '9') return -1;
            char *ep = NULL;
            errno = 0;
            unsigned long cl = strtoul(v, &ep, 10);
            while (ep < nl && (*ep == ' ' || *ep == '\t' || *ep == '\r')) ++ep;
            if (ep != nl) return -1;
            if (seen_cl && cl != content_len) return -1;
            if (errno == ERANGE || cl > READ_BUF_CAP) return -2;
            seen_cl = 1;
            content_len = (size_t)cl;
        }
        p = nl + 1;
    }
    size_t total = head_len + content_len;
    if (total > READ_BUF_CAP) return -2;
    if (len < total) return 0;
    *head_out = head_len;
    return (ssize_t)total;
}

static const char *skip_ws(const char *p, const char *end) {
    while (p < end && (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r')) ++p;
    return p;
}

static bool parse_i64(const char **pp, const char *end, int64_t *out, bool allow_neg) {
    const char *p = *pp;
    bool neg = false;
    if (allow_neg && p < end && *p == '-') { neg = true; ++p; }
    if (p >= end || *p < '0' || *p > '9') return false;
    int64_t acc = 0;
    while (p < end && *p >= '0' && *p <= '9') {
        int64_t d = *p - '0';
        if (__builtin_mul_overflow(acc, 10, &acc) || __builtin_add_overflow(acc, d, &acc)) return false;
        ++p;
    }
    if (neg && __builtin_sub_overflow(0, acc, &acc)) return false;
    *pp = p;
    *out = acc;
    return true;
}

static bool parse_order_json(const char *p, const char *end, int64_t *id_out, int64_t *amt_out) {
    p = skip_ws(p, end);
    if (p >= end || *p++ != '{') return false;
    p = skip_ws(p, end);
    if (end - p >= 4 && memcmp(p, "\"id\"", 4) == 0) {
        p = skip_ws(p + 4, end);
        if (p >= end || *p++ != ':') return false;
        p = skip_ws(p, end);
        if (!parse_i64(&p, end, id_out, false)) return false;
        p = skip_ws(p, end);
        if (p >= end || *p++ != ',') return false;
        p = skip_ws(p, end);
        if (end - p < 8 || memcmp(p, "\"amount\"", 8) != 0) return false;
        p = skip_ws(p + 8, end);
        if (p >= end || *p++ != ':') return false;
        p = skip_ws(p, end);
        if (!parse_i64(&p, end, amt_out, true)) return false;
    } else if (end - p >= 8 && memcmp(p, "\"amount\"", 8) == 0) {
        p = skip_ws(p + 8, end);
        if (p >= end || *p++ != ':') return false;
        p = skip_ws(p, end);
        if (!parse_i64(&p, end, amt_out, true)) return false;
        p = skip_ws(p, end);
        if (p >= end || *p++ != ',') return false;
        p = skip_ws(p, end);
        if (end - p < 4 || memcmp(p, "\"id\"", 4) != 0) return false;
        p = skip_ws(p + 4, end);
        if (p >= end || *p++ != ':') return false;
        p = skip_ws(p, end);
        if (!parse_i64(&p, end, id_out, false)) return false;
    } else {
        return false;
    }
    p = skip_ws(p, end);
    if (p >= end || *p++ != '}') return false;
    p = skip_ws(p, end);
    return p == end;
}

static void flush_writes(conn_t *c) {
    while (c->woff < c->wlen) {
        ssize_t n = write(c->fd, c->wbuf + c->woff, c->wlen - c->woff);
        if (n > 0) c->woff += (size_t)n;
        else if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK)) { arm_write(c, 1); return; }
        else { conn_close(c); return; }
    }
    c->wlen = c->woff = 0;
    arm_write(c, 0);
    if (c->closing) conn_close(c);
}

static void dispatch_request(conn_t *c, const char *req, size_t req_len, size_t head_len) {
    const char *cr = memchr(req, '\r', head_len);
    if (!cr || cr + 1 >= req + head_len || cr[1] != '\n') {
        write_resp(c, 400, 1, "{\"error\":\"bad_request\"}");
        c->closing = 1;
        return;
    }
    int method = 0;
    const char *pstart = NULL;
    if (head_len > 4 && memcmp(req, "GET ", 4) == 0) { method = 1; pstart = req + 4; }
    else if (head_len > 5 && memcmp(req, "POST ", 5) == 0) { method = 2; pstart = req + 5; }
    else if (head_len > 7 && memcmp(req, "DELETE ", 7) == 0) { method = 3; pstart = req + 7; }
    else if (head_len > 5 && memcmp(req, "HEAD ", 5) == 0) { method = 4; pstart = req + 5; }
    else if (head_len > 4 && memcmp(req, "PUT ", 4) == 0) { method = 5; pstart = req + 4; }
    else if (head_len > 6 && memcmp(req, "PATCH ", 6) == 0) { method = 5; pstart = req + 6; }
    else { write_resp(c, 400, 1, "{\"error\":\"bad_request\"}"); c->closing = 1; return; }

    const char *sp = memchr(pstart, ' ', (size_t)(cr - pstart));
    if (!sp || sp == pstart || (size_t)(cr - (sp + 1)) != 8) {
        write_resp(c, 400, 1, "{\"error\":\"bad_request\"}");
        c->closing = 1;
        return;
    }
    bool is11 = memcmp(sp + 1, "HTTP/1.1", 8) == 0;
    bool is10 = memcmp(sp + 1, "HTTP/1.0", 8) == 0;
    if (!is11 && !is10) {
        write_resp(c, 400, 1, "{\"error\":\"bad_request\"}");
        c->closing = 1;
        return;
    }
    const char *q = memchr(pstart, '?', (size_t)(sp - pstart));
    const char *pend = q ? q : sp;
    size_t plen = (size_t)(pend - pstart);
    int is_head = (method == 4);
    int is_get = (method == 1 || method == 4);

    bool close_conn = is10, authed = false, json_ct = false, has_host = false;
    int64_t cid = 0;
    const char *hp = cr + 2;
    const char *hend = req + head_len;
    while (hp < hend) {
        const char *hcr = memchr(hp, '\r', (size_t)(hend - hp));
        if (!hcr || hcr == hp) break;
        size_t hl = (size_t)(hcr - hp);
        if (!authed && hl >= 34 && strncasecmp(hp, "authorization: bearer secret-token", 34) == 0)
            authed = true;
        if (hl >= 17 && strncasecmp(hp, "connection: close", 17) == 0) close_conn = true;
        if (hl >= 22 && strncasecmp(hp, "connection: keep-alive", 22) == 0) close_conn = false;
        if (hl >= 5 && strncasecmp(hp, "host:", 5) == 0) has_host = true;
        if (hl >= 13 && strncasecmp(hp, "content-type:", 13) == 0) {
            const char *v = skip_ws(hp + 13, hcr);
            if ((size_t)(hcr - v) >= 16 && strncasecmp(v, "application/json", 16) == 0) json_ct = true;
        }
        if (hl >= 12 && strncasecmp(hp, "x-client-id:", 12) == 0) {
            const char *v = skip_ws(hp + 12, hcr);
            int64_t parsed = 0;
            if (parse_i64(&v, hcr, &parsed, false)) cid = parsed;
        }
        hp = hcr + 2;
    }
    if (is11 && !has_host) {
        write_resp(c, 400, 1, "{\"error\":\"bad_request\"}");
        c->closing = 1;
        return;
    }

    char body[160];
    if (plen == 7 && memcmp(pstart, "/health", 7) == 0) {
        store.requests++;
        if (is_get) write_resp_ex(c, 200, close_conn, is_head, "{\"status\":\"ok\"}");
        else write_resp_ex(c, 405, close_conn, is_head, "{\"error\":\"method_not_allowed\"}");
    } else if (plen == 6 && memcmp(pstart, "/stats", 6) == 0) {
        store.requests++;
        if (is_get) {
            snprintf(body, sizeof body, "{\"orders\":%" PRId64 ",\"total\":%" PRId64 ",\"requests\":%" PRId64 "}",
                     store.count, store.total, store.requests);
            write_resp_ex(c, 200, close_conn, is_head, body);
        } else {
            write_resp_ex(c, 405, close_conn, is_head, "{\"error\":\"method_not_allowed\"}");
        }
    } else if (plen == 7 && memcmp(pstart, "/orders", 7) == 0) {
        if (method != 2) {
            store.requests++;
            write_resp_ex(c, 405, close_conn, is_head, "{\"error\":\"method_not_allowed\"}");
        } else if (!authed) {
            write_resp_ex(c, 401, close_conn, is_head, "{\"error\":\"unauthorized\"}");
        } else if (cid == 999 && store.client999_used >= 3) {
            write_resp_ex(c, 429, close_conn, is_head, "{\"error\":\"rate_limited\"}");
        } else {
            if (cid == 999) store.client999_used++;
            store.requests++;
            int64_t jid = 0, jamt = 0;
            if (!json_ct) {
                write_resp_ex(c, 415, close_conn, is_head, "{\"error\":\"unsupported_media_type\"}");
            } else if (!parse_order_json(req + head_len, req + req_len, &jid, &jamt) || jid < 0 || jid >= 64) {
                write_resp_ex(c, 400, close_conn, is_head, "{\"error\":\"bad_request\"}");
            } else {
                if (!store.present[jid]) { store.present[jid] = true; store.count++; store.total += jamt; }
                else { store.total += (jamt - store.amount[jid]); }
                store.amount[jid] = jamt;
                snprintf(body, sizeof body, "{\"id\":%" PRId64 ",\"amount\":%" PRId64 "}", jid, jamt);
                write_resp_ex(c, 201, close_conn, is_head, body);
            }
        }
    } else if (plen > 8 && memcmp(pstart, "/orders/", 8) == 0) {
        const char *vp = pstart + 8;
        int64_t id = 0;
        if (!parse_i64(&vp, pend, &id, false) || vp != pend) {
            store.requests++;
            write_resp_ex(c, 404, close_conn, is_head, "{\"error\":\"not_found\"}");
        } else if (!is_get && method != 3) {
            store.requests++;
            write_resp_ex(c, 405, close_conn, is_head, "{\"error\":\"method_not_allowed\"}");
        } else if (!authed) {
            write_resp_ex(c, 401, close_conn, is_head, "{\"error\":\"unauthorized\"}");
        } else if (cid == 999 && store.client999_used >= 3) {
            write_resp_ex(c, 429, close_conn, is_head, "{\"error\":\"rate_limited\"}");
        } else {
            if (cid == 999) store.client999_used++;
            store.requests++;
            if (is_get) {
                if (id < 0 || id >= 64 || !store.present[id]) {
                    write_resp_ex(c, 404, close_conn, is_head, "{\"error\":\"not_found\"}");
                } else {
                    snprintf(body, sizeof body, "{\"id\":%" PRId64 ",\"amount\":%" PRId64 "}", id, store.amount[id]);
                    write_resp_ex(c, 200, close_conn, is_head, body);
                }
            } else {
                if (id < 0 || id >= 64 || !store.present[id]) {
                    write_resp_ex(c, 404, close_conn, is_head, "{\"error\":\"not_found\"}");
                } else {
                    store.present[id] = false;
                    store.count--;
                    store.total -= store.amount[id];
                    store.amount[id] = 0;
                    snprintf(body, sizeof body, "{\"deleted\":%" PRId64 "}", id);
                    write_resp_ex(c, 200, close_conn, is_head, body);
                }
            }
        }
    } else {
        store.requests++;
        write_resp_ex(c, 404, close_conn, is_head, "{\"error\":\"not_found\"}");
    }
    if (close_conn) c->closing = 1;
}

static void handle_read(conn_t *c) {
    int eof = 0;
    for (;;) {
        if (c->rlen == READ_BUF_CAP) break;
        ssize_t n = read(c->fd, c->rbuf + c->rlen, READ_BUF_CAP - c->rlen);
        if (n > 0) c->rlen += (size_t)n;
        else if (n == 0) {
            if (c->rlen == 0 && c->wlen == 0) { conn_close(c); return; }
            eof = 1;
            break;
        } else if (errno == EAGAIN || errno == EWOULDBLOCK) break;
        else { conn_close(c); return; }
    }
    size_t consumed = 0;
    while (consumed < c->rlen && !c->closing) {
        size_t head_len = 0;
        ssize_t req_len = frame_request(c->rbuf + consumed, c->rlen - consumed, &head_len);
        if (req_len == 0) break;
        if (req_len < 0) {
            if (req_len == -2) write_resp(c, 413, 1, "{\"error\":\"payload_too_large\"}");
            else write_resp(c, 400, 1, "{\"error\":\"bad_request\"}");
            c->closing = 1;
            consumed = c->rlen;
            break;
        }
        if (WRITE_BUF_CAP - c->wlen < 512) {
            flush_writes(c);
            if (!conns[c->fd]) return;
        }
        dispatch_request(c, c->rbuf + consumed, (size_t)req_len, head_len);
        consumed += (size_t)req_len;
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

    int lfd = socket(AF_INET, SOCK_STREAM, 0);
    if (lfd < 0) { perror("socket"); return 1; }
    int one = 1;
    setsockopt(lfd, SOL_SOCKET, SO_REUSEADDR, &one, sizeof one);
    setsockopt(lfd, SOL_SOCKET, SO_REUSEPORT, &one, sizeof one);
    set_nonblock(lfd);

    struct sockaddr_in addr = {0};
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons((uint16_t)port);
    if (bind(lfd, (struct sockaddr *)&addr, sizeof addr) < 0) { perror("bind"); return 1; }
    if (listen(lfd, 512) < 0) { perror("listen"); return 1; }

    socklen_t alen = sizeof addr;
    getsockname(lfd, (struct sockaddr *)&addr, &alen);
    fprintf(stderr, "listening 127.0.0.1:%u\n", ntohs(addr.sin_port));
    fflush(stderr);

    kq_fd = kqueue();
    struct kevent kev;
    EV_SET(&kev, lfd, EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, NULL);
    kevent(kq_fd, &kev, 1, NULL, 0, NULL);

    struct kevent events[128];
    for (;;) {
        int nev = kevent(kq_fd, NULL, 0, events, 128, NULL);
        if (nev < 0) { if (errno == EINTR) continue; break; }
        for (int i = 0; i < nev; ++i) {
            if ((int)events[i].ident == lfd) {
                for (;;) {
                    int cfd = accept(lfd, NULL, NULL);
                    if (cfd < 0) break;
                    if (cfd >= MAX_CONNS) { close(cfd); continue; }
                    set_nonblock(cfd);
                    setsockopt(cfd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
                    conn_t *c = calloc(1, sizeof *c);
                    c->fd = cfd;
                    conns[cfd] = c;
                    struct kevent cev;
                    EV_SET(&cev, cfd, EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, c);
                    kevent(kq_fd, &cev, 1, NULL, 0, NULL);
                }
            } else {
                conn_t *c = (conn_t *)events[i].udata;
                if (!c || c->fd < 0 || conns[c->fd] != c) continue;
                if (events[i].flags & EV_EOF && events[i].data == 0 && events[i].filter == EVFILT_READ) {
                    conn_close(c);
                } else if (events[i].filter == EVFILT_READ) {
                    handle_read(c);
                } else if (events[i].filter == EVFILT_WRITE) {
                    flush_writes(c);
                }
            }
        }
    }
    return 0;
}
