/* Woo-style non-blocking kqueue HTTP/1.1 server hosting compiled Fenrir Perceus-RC API. */
#include "heap.h"
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <inttypes.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/event.h>
#include <sys/socket.h>
#include <unistd.h>

typedef struct { uintptr_t value, status; } fen_outcome;
extern fen_outcome fen_api_init(int64_t);
extern fen_outcome fen_api_handle(fen_object *);

void fen_write(const char *s, size_t n) { fwrite(s, 1, n, stderr); }
void fen_write_i64(int64_t n) { fprintf(stderr, "%" PRId64, n); }

#define MAX_CONNS 1024
#define READ_BUF_CAP 8192
#define WRITE_BUF_CAP 16384

typedef struct {
    int fd;
    size_t rlen;
    size_t wlen;
    size_t woff;
    int closing;
    int write_armed;
    char rbuf[READ_BUF_CAP];
    char wbuf[WRITE_BUF_CAP];
} conn_t;

static conn_t *conns[MAX_CONNS];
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

static const char *status_text(int64_t code) {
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

static int format_response(conn_t *c, int64_t status, int close_conn, int64_t kind,
                           int64_t v1, int64_t v2, int64_t v3) {
    int is_head = kind >= 16;
    int64_t base_kind = is_head ? (kind - 16) : kind;
    char body[160];
    int blen = 0;
    switch (base_kind) {
        case 0: blen = snprintf(body, sizeof body, "{\"status\":\"ok\"}"); break;
        case 1: blen = snprintf(body, sizeof body, "{\"id\":%" PRId64 ",\"amount\":%" PRId64 "}", v1, v2); break;
        case 2: blen = snprintf(body, sizeof body, "{\"deleted\":%" PRId64 "}", v1); break;
        case 3: blen = snprintf(body, sizeof body, "{\"orders\":%" PRId64 ",\"total\":%" PRId64 ",\"requests\":%" PRId64 "}", v1, v2, v3); break;
        case 4: blen = snprintf(body, sizeof body, "{\"error\":\"unauthorized\"}"); break;
        case 5: blen = snprintf(body, sizeof body, "{\"error\":\"rate_limited\"}"); break;
        case 6: blen = snprintf(body, sizeof body, "{\"error\":\"not_found\"}"); break;
        case 8: blen = snprintf(body, sizeof body, "{\"error\":\"method_not_allowed\"}"); break;
        case 9: blen = snprintf(body, sizeof body, "{\"error\":\"unsupported_media_type\"}"); break;
        case 10: blen = snprintf(body, sizeof body, "{\"error\":\"payload_too_large\"}"); break;
        default: blen = snprintf(body, sizeof body, "{\"error\":\"bad_request\"}"); break;
    }
    size_t avail = WRITE_BUF_CAP - c->wlen;
    int n = snprintf(c->wbuf + c->wlen, avail,
                     "HTTP/1.1 %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: %s\r\n\r\n%s",
                     status_text(status), blen, close_conn ? "close" : "keep-alive", is_head ? "" : body);
    if (n < 0 || (size_t)n >= avail) return -1;
    c->wlen += (size_t)n;
    return 0;
}

/* Find end of one complete HTTP/1.1 request (head + optional Content-Length body).
 * Returns total request byte length, 0 if incomplete, -1 if malformed (400), -2 if too large (413). */
static ssize_t frame_request(const char *buf, size_t len) {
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
    return (ssize_t)total;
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
    arm_write(c, 0);
    if (c->closing) conn_close(c);
}

static void handle_read(conn_t *c) {
    int eof = 0;
    for (;;) {
        if (c->rlen == READ_BUF_CAP) break;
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
        ssize_t req_len = frame_request(c->rbuf + consumed, c->rlen - consumed);
        if (req_len == 0) break;
        if (req_len < 0) {
            if (req_len == -2) format_response(c, 413, 1, 10, 0, 0, 0);
            else format_response(c, 400, 1, 7, 0, 0, 0);
            c->closing = 1;
            consumed = c->rlen;
            break;
        }

        /* Static-header BYTE_LEAF view over the request bytes (rc == 0, zero copy into heap) */
        static struct { fen_object hdr; unsigned char data[READ_BUF_CAP]; } req_obj = {
            .hdr = {.tag = FEN_BYTE_LEAF_TAG, .live = FEN_IMAGE_OBJECT}
        };
        req_obj.hdr.fields[0] = (uintptr_t)req_len;
        memcpy(req_obj.data, c->rbuf + consumed, (size_t)req_len);

        fen_object args = {
            .fields = {(uintptr_t)app_state, (uintptr_t)&req_obj.hdr},
            .live = FEN_IMAGE_OBJECT
        };
        fen_outcome out = fen_api_handle(&args);
        if (out.status) {
            fprintf(stderr, "fenrir trap status %" PRIu64 "\n", (uint64_t)out.status);
            exit(1);
        }
        fen_object *reply = (fen_object *)out.value;
        fen_object *new_state = (fen_object *)reply->fields[0];
        int64_t status = (int64_t)reply->fields[1];
        int close_flag = (int)reply->fields[2];
        int64_t kind = (int64_t)reply->fields[3];
        int64_t v1 = (int64_t)reply->fields[4];
        int64_t v2 = (int64_t)reply->fields[5];
        int64_t v3 = (int64_t)reply->fields[6];
#ifdef FEN_MEM_RC
        fen_dup(new_state);
        fen_drop(reply);
#endif
        app_state = new_state;

        if (format_response(c, status, close_flag, kind, v1, v2, v3) < 0) {
            flush_writes(c);
            if (!conns[c->fd]) return;
            format_response(c, status, close_flag, kind, v1, v2, v3);
        }
        consumed += (size_t)req_len;
        if (close_flag) c->closing = 1;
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

    fen_outcome init = fen_api_init(0);
    if (init.status) {
        fprintf(stderr, "api_init trap %" PRIu64 "\n", (uint64_t)init.status);
        return 1;
    }
    app_state = (fen_object *)init.value;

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
    if (kq_fd < 0) { perror("kqueue"); return 1; }
    struct kevent kev;
    EV_SET(&kev, lfd, EVFILT_READ, EV_ADD | EV_ENABLE, 0, 0, NULL);
    if (kevent(kq_fd, &kev, 1, NULL, 0, NULL) < 0) { perror("kevent"); return 1; }

    struct kevent events[128];
    for (;;) {
        int nev = kevent(kq_fd, NULL, 0, events, 128, NULL);
        if (nev < 0) {
            if (errno == EINTR) continue;
            perror("kevent");
            break;
        }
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
