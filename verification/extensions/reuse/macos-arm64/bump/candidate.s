.text
.p2align 2
.globl _fenrir_entry
Lfn0:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x28, x0
mov x0, x28
ldrh w0, [x0, #4]
mov x2, #7
cmp x0, x2
b.eq Lmatch2x7
brk #0
Lmatch2x7:
mov x2, x28
ldr x0, [x2, #8]
mov x21, x0
mov x0, x28
mov x28, xzr
ldr w2, [x0, #0]
cmp w2, #1
b.ne 8f
strb wzr, [x0, #6]
b 9f
8:
cbz w2, 7f
mov x1, #0
bl _fen_split_reuse
b 9f
7:
mov x0, #0
9:
mov x27, x0
mov x1, x21
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport6
b Lunwind0
1:
mov x22, x0
mov x4, x27
mov x27, xzr
cbnz x4, Lreuse5
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #0]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #0]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #24
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport5
b Lunwind0
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #7
strh w4, [x0, #4]
mov w4, #1024
strh w4, [x0, #6]
b Lfill5
Lreuse5:
mov x0, x4
mov w1, #7
strh w1, [x0, #4]
mov w2, #0
strb w2, [x0, #6]
Lfill5:
str xzr, [x0, #16]
mov x2, x22
str x2, [x0, #8]
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn0
Lreturn0:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind0:
stp x0, x1, [sp, #-16]!
mov x0, x26
mov x26, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
mov x0, x27
mov x27, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
mov x0, x28
mov x28, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
ldp x0, x1, [sp], #16
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
_fenrir_entry:
Lfn9:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x27, xzr
mov x28, xzr
mov x21, x0
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #0]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #0]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #24
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport13
b Lunwind9
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #7
strh w4, [x0, #4]
mov w4, #1024
strh w4, [x0, #6]
str xzr, [x0, #16]
mov x2, x21
str x2, [x0, #8]
mov x28, x0
mov x0, x28
mov x28, xzr
bl Lfn0
cbnz x1, Lunwind9
mov x27, x0
mov x0, x27
mov x27, xzr
mov x28, x0
mov x0, x28
ldrh w0, [x0, #4]
mov x2, #7
cmp x0, x2
b.eq Lmatch11x7
brk #0
Lmatch11x7:
mov x2, x28
ldr x0, [x2, #8]
mov x22, x0
mov x0, x28
mov x28, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
mov x0, x22
mov x1, #0
b Lreturn9
Lreturn9:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind9:
stp x0, x1, [sp, #-16]!
mov x0, x27
mov x27, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
mov x0, x28
mov x28, xzr
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
subs w2, w2, #1
str w2, [x0, #0]
b.ne 9f
ldrb w2, [x0, #6]
cbnz w2, 8f
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x2, [x3, #56]
cbnz x2, 8f
ldr x2, [x3, #48]
sub x2, x2, #1
str x2, [x3, #48]
ldrb w4, [x0, #7]
and w4, w4, #3
add x3, x3, x4, lsl #3
ldr x2, [x3, #0]
str x2, [x0, #0]
str x0, [x3, #0]
b 9f
8:
bl _fen_drop_slow
9:
ldp x0, x1, [sp], #16
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
.p2align 2
Lreport5:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition5@PAGE
add x0, x0, Lposition5@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition5:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 101
.byte 120
.byte 97
.byte 109
.byte 112
.byte 108
.byte 101
.byte 115
.byte 47
.byte 111
.byte 112
.byte 116
.byte 105
.byte 109
.byte 105
.byte 122
.byte 97
.byte 116
.byte 105
.byte 111
.byte 110
.byte 47
.byte 114
.byte 101
.byte 98
.byte 117
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 52
.byte 58
.byte 52
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport6:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition6@PAGE
add x0, x0, Lposition6@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition6:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 101
.byte 120
.byte 97
.byte 109
.byte 112
.byte 108
.byte 101
.byte 115
.byte 47
.byte 111
.byte 112
.byte 116
.byte 105
.byte 109
.byte 105
.byte 122
.byte 97
.byte 116
.byte 105
.byte 111
.byte 110
.byte 47
.byte 114
.byte 101
.byte 98
.byte 117
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 52
.byte 58
.byte 53
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport13:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition13@PAGE
add x0, x0, Lposition13@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition13:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 101
.byte 120
.byte 97
.byte 109
.byte 112
.byte 108
.byte 101
.byte 115
.byte 47
.byte 111
.byte 112
.byte 116
.byte 105
.byte 109
.byte 105
.byte 122
.byte 97
.byte 116
.byte 105
.byte 111
.byte 110
.byte 47
.byte 114
.byte 101
.byte 98
.byte 117
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 55
.byte 58
.byte 50
.byte 53
.byte 10
.byte 0
.p2align 2
.globl _fen_print_result
_fen_print_result:
b Lprint0
.p2align 2
.globl _fen_drop_result
_fen_drop_result:
ret
Lprint0:
stp x19, x30, [sp, #-16]!
mov x19, x0
bl _fen_write_i64
5:
ldp x19, x30, [sp], #16
ret
