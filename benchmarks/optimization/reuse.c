/* Same timing boundary on both targets. Check result and status every call. */
#ifdef __APPLE__
#include <stdio.h>
#include <stdint.h>
#include <stdlib.h>
#include <time.h>
static uint64_t now(void) { return clock_gettime_nsec_np(CLOCK_MONOTONIC); }
void fen_write(const char *p, size_t n) { fwrite(p,1,n,stdout); }
#else
#include <solo5.h>
static uint64_t now(void) { return solo5_clock_monotonic(); }
void fen_write(const char *p, size_t n) { solo5_console_write(p,n); }
#endif
void fen_write_i64(int64_t n) {
    char digits[20];
    unsigned start = sizeof digits;
    if (n < 0) return;
    do { digits[--start] = '0' + n % 10; n /= 10; } while (n);
    fen_write(digits + start,sizeof digits - start);
}
struct outcome { int64_t value; uint64_t status; };
extern struct outcome fenrir_entry(int64_t);
extern size_t fen_live_objects(void);

#ifdef __APPLE__
int main(int argc,char **argv) {
    if (argc != 2) return 1;
    const char *arg = argv[1];
#else
int solo5_app_main(const struct solo5_start_info *info) {
    const char *arg = info->cmdline;
#endif
    int64_t rounds = 0;
    for (; *arg; ++arg) {
        if (*arg < '0' || *arg > '9' || rounds > 1000000) return 1;
        rounds = rounds * 10 + *arg - '0';
    }
    uint64_t start = now();
    for (int64_t i = 0; i < rounds; i++) {
        struct outcome r = fenrir_entry(i);
        if (r.status || r.value != i+1) return 1;
    }
    uint64_t duration = now() - start;
    if (fen_live_objects()) return 1;
    fen_write_i64(rounds);
    fen_write(" ",1);
    fen_write_i64(duration);
    fen_write("\n",1);
    return 0;
}
