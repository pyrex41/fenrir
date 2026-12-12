#include "../../runtime/native/heap.h"
#ifdef __APPLE__
#include <stdio.h>
#else
#include <solo5.h>
#endif

typedef struct { int64_t value; uint64_t status; } outcome;
extern outcome fenrir_entry(int64_t);
extern const char *fen_trap_location;

void fen_write(const char *s, size_t n) {
#ifdef __APPLE__
    fwrite(s, 1, n, stdout);
#else
    solo5_console_write(s, n);
#endif
}
void fen_write_i64(int64_t n) { (void)n; }

#include "inputs.h"
static int run(void) {
    for (size_t i = 0; i < sizeof inputs / sizeof *inputs; i++) {
        fen_trap_location = NULL;
        outcome o = fenrir_entry(inputs[i]);
        if (!!o.status != !!fen_trap_location || o.status > 4) return 2;
        uint64_t value = o.status ? 0 : (uint64_t)o.value;
        char row[19] = {'0' + o.status,' '};
        for (int j = 0; j < 16; j++) row[17-j] = "0123456789abcdef"[(value >> (4*j)) & 15];
        row[18] = ' ';
        fen_write(row,sizeof row);
        if (fen_trap_location) {
            size_t n = 0;
            while (fen_trap_location[n]) n++;
            fen_write(fen_trap_location,n);
        }
        fen_write("\n",1);
#ifdef FEN_MEM_RC
        if (fen_live_objects()) return 3;
#endif
    }
    return 0;
}
#ifdef __APPLE__
int main(void) { return run(); }
#else
int solo5_app_main(const struct solo5_start_info *info) { (void)info; return run(); }
#endif
