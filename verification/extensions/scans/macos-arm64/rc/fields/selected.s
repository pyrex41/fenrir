.text
.p2align 2
.globl _fenrir_entry
Lfn0:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #0
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
ldp x29, x30, [sp], #16
Ldirect0:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
mov x21, x8
mov x22, x9
mov x23, x10
mov x1, x21
mov x0, x22
cmp x1, x0
b.ge Lelse14
mov x0, #0
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn0
Lelse14:
mov x1, x21
mov x0, x23
cmp x1, x0
cset x0, le
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn0
Lreturn0:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind0:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lfn22:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #1
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
stp x14, x15, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x8, x9, [sp, #-16]!
bl Ldirect22
stp x0, x1, [sp, #-16]!
ldr x0, [sp, #16]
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
add sp, sp, #64
ldp x29, x30, [sp], #16
ret
Ldirect22:
ldrh w3, [x8, #4]
mov w4, #0xffff
cmp w3, w4
b.ne 9f
ldr x4, [x8, #8]
cmp x9, x4
b.hi 9f
add x2, x8, #72
adrp x0, LscanTable22@PAGE
add x0, x0, LscanTable22@PAGEOFF
movi v1.16b, #48
movi v2.16b, #57
6:
sub x6, x4, x9
cmp x6, #16
b.lo 7f
ldr q0, [x2, x9]
cmhs v3.16b, v0.16b, v1.16b
cmhs v4.16b, v2.16b, v0.16b
and v3.16b, v3.16b, v4.16b
uminv b3, v3.16b
umov w5, v3.b[0]
cbz w5, 7f
add x9, x9, #16
b 6b
7:
cmp x9, x4
b.eq 8f
ldrb w5, [x2, x9]
ldrb w5, [x0, x5]
cbz w5, 8f
cmp w5, #1
b.eq 7f
add x9, x9, #1
b 6b
8:
mov x9, #-1
7:
mov x0, x9
mov x1, #0
ret
9:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
mov x21, x8
mov x22, x9
Lbody22:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse32
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn22
Lelse32:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport40
b Lunwind22
3:
mov x23, x0
mov x1, x23
cmp x1, #44
b.ne Lelse43
mov x0, x22
mov x1, #0
b Lreturn22
Lelse43:
movz x0, #48
mov x24, x0
movz x0, #57
mov x25, x0
mov x8, x23
mov x9, x24
mov x10, x25
bl Ldirect0
cbnz x1, Lunwind22
mov x26, x0
mov x0, x26
mov x24, x0
mov x0, x24
cbz x0, Lelse48
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport57
b Lunwind22
1:
mov x25, x0
mov x8, x21
mov x9, x25
b Lrepeat22
Lelse48:
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn22
Lreturn22:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind22:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat22:
mov x21, x8
mov x22, x9
b Lbody22
Lfn61:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #1
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
stp x14, x15, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x8, x9, [sp, #-16]!
bl Ldirect61
stp x0, x1, [sp, #-16]!
ldr x0, [sp, #16]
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
add sp, sp, #64
ldp x29, x30, [sp], #16
ret
Ldirect61:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
mov x21, x8
mov x22, x9
Lbody61:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse71
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn61
Lelse71:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport79
b Lunwind61
3:
mov x23, x0
adrp x0, Ltext0@PAGE
add x0, x0, Ltext0@PAGEOFF
mov x1, #13
bl _fen_write
mov x0, x23
bl Lprint0
adrp x0, Ltext1@PAGE
add x0, x0, Ltext1@PAGEOFF
mov x1, #1
bl _fen_write
mov x0, #0
mov x24, x0
movz x0, #44
mov x25, x0
mov x1, x23
mov x0, x25
cmp x1, x0
cset x0, eq
mov x26, x0
mov x0, x26
mov x25, x0
mov x0, x25
mov x24, x0
mov x0, x24
cbz x0, Lelse82
mov x0, x22
mov x1, #0
b Lreturn61
Lelse82:
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport94
b Lunwind61
1:
mov x24, x0
mov x8, x21
mov x9, x24
b Lrepeat61
Lreturn61:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind61:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat61:
mov x21, x8
mov x22, x9
b Lbody61
Lfn97:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #1
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
stp x14, x15, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x8, x9, [sp, #-16]!
bl Ldirect97
stp x0, x1, [sp, #-16]!
ldr x0, [sp, #16]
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
add sp, sp, #64
ldp x29, x30, [sp], #16
ret
Ldirect97:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
mov x21, x8
mov x22, x9
Lbody97:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse107
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn97
Lelse107:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport115
b Lunwind97
3:
mov x23, x0
mov x1, x23
cmp x1, #44
b.ne Lelse118
mov x0, x22
mov x1, #0
b Lreturn97
Lelse118:
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #32767, lsl #48
mov x24, x0
mov x1, x22
mov x0, x24
adds x0, x1, x0
b.vc 1f
mov x1, #1
bl Lreport126
b Lunwind97
1:
mov x25, x0
mov x0, x25
mov x24, x0
mov x8, x21
mov x9, x24
b Lrepeat97
Lreturn97:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind97:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat97:
mov x21, x8
mov x22, x9
b Lbody97
_fenrir_entry:
Lfn129:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x23, xzr
mov x24, xzr
mov x25, xzr
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x3, #47
and x3, x3, #-16
sub sp, sp, x3
mov x19, sp
mov x2, #24
add x20, x19, x2
stp xzr, xzr, [x19, #0]
str xzr, [x19, #16]
mov x21, x0
mov x1, x21
cmp x1, #0
b.ne Lelse131
adrp x0, Lbytes137@PAGE
add x0, x0, Lbytes137@PAGEOFF
mov x28, x0
movz x0, #0
mov x22, x0
mov x8, x28
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse131:
mov x1, x21
cmp x1, #1
b.ne Lelse139
adrp x0, Lbytes145@PAGE
add x0, x0, Lbytes145@PAGEOFF
mov x27, x0
movz x0, #0
mov x22, x0
mov x8, x27
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse139:
mov x1, x21
cmp x1, #2
b.ne Lelse147
adrp x0, Lbytes153@PAGE
add x0, x0, Lbytes153@PAGEOFF
mov x26, x0
movz x0, #0
mov x22, x0
mov x8, x26
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse147:
mov x1, x21
cmp x1, #3
b.ne Lelse155
adrp x0, Lbytes161@PAGE
add x0, x0, Lbytes161@PAGEOFF
mov x25, x0
movz x0, #0
mov x22, x0
mov x8, x25
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
mov x0, x25
mov x25, xzr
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse155:
mov x1, x21
cmp x1, #4
b.ne Lelse163
adrp x0, Lbytes169@PAGE
add x0, x0, Lbytes169@PAGEOFF
mov x24, x0
movz x0, #0
mov x22, x0
mov x8, x24
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
mov x0, x24
mov x24, xzr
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse163:
mov x1, x21
cmp x1, #5
b.ne Lelse171
adrp x0, Lbytes177@PAGE
add x0, x0, Lbytes177@PAGEOFF
mov x23, x0
movz x0, #0
mov x22, x0
mov x8, x23
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
mov x0, x23
mov x23, xzr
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse171:
mov x1, x21
cmp x1, #6
b.ne Lelse179
adrp x0, Lbytes185@PAGE
add x0, x0, Lbytes185@PAGEOFF
str x0, [x19, #0]
movz x0, #0
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse179:
mov x1, x21
cmp x1, #7
b.ne Lelse187
adrp x0, Lbytes193@PAGE
add x0, x0, Lbytes193@PAGEOFF
str x0, [x19, #0]
movz x0, #17
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse187:
mov x1, x21
cmp x1, #8
b.ne Lelse195
adrp x0, Lbytes201@PAGE
add x0, x0, Lbytes201@PAGEOFF
str x0, [x19, #0]
movz x0, #18
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse195:
mov x1, x21
cmp x1, #9
b.ne Lelse203
adrp x0, Lbytes209@PAGE
add x0, x0, Lbytes209@PAGEOFF
str x0, [x19, #0]
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse203:
mov x1, x21
cmp x1, #10
b.ne Lelse211
adrp x0, Lbytes217@PAGE
add x0, x0, Lbytes217@PAGEOFF
str x0, [x19, #0]
movz x0, #0
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse211:
mov x1, x21
cmp x1, #11
b.ne Lelse219
adrp x0, Lbytes225@PAGE
add x0, x0, Lbytes225@PAGEOFF
str x0, [x19, #0]
movz x0, #1
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse219:
mov x1, x21
cmp x1, #12
b.ne Lelse227
adrp x0, Lbytes234@PAGE
add x0, x0, Lbytes234@PAGEOFF
str x0, [x19, #0]
adrp x0, Lbytes235@PAGE
add x0, x0, Lbytes235@PAGEOFF
str x0, [x19, #8]
ldr x0, [x19, #0]
ldr x1, [x19, #8]
bl _fen_bytes_concat
str x0, [sp, #-16]!
ldr x0, [x19, #8]
str xzr, [x19, #8]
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
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
cbnz x0, 3f
mov x1, #3
bl Lreport233
b Lunwind129
3:
str x0, [x19, #16]
ldr x0, [x19, #16]
str xzr, [x19, #16]
str x0, [x19, #0]
movz x0, #0
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse227:
mov x1, x21
cmp x1, #13
b.ne Lelse237
adrp x0, Lbytes243@PAGE
add x0, x0, Lbytes243@PAGEOFF
str x0, [x19, #0]
movz x0, #0
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect61
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse237:
mov x1, x21
cmp x1, #14
b.ne Lelse245
adrp x0, Lbytes251@PAGE
add x0, x0, Lbytes251@PAGEOFF
str x0, [x19, #0]
movz x0, #1
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect97
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse245:
mov x1, x21
cmp x1, #15
b.ne Lelse253
adrp x0, Ltext2@PAGE
add x0, x0, Ltext2@PAGEOFF
mov x1, #15
bl _fen_write
mov x0, x21
bl Lprint0
adrp x0, Ltext3@PAGE
add x0, x0, Ltext3@PAGEOFF
mov x1, #1
bl _fen_write
mov x0, #0
mov x22, x0
adrp x0, Lbytes263@PAGE
add x0, x0, Lbytes263@PAGEOFF
str x0, [x19, #0]
adrp x0, Ltext4@PAGE
add x0, x0, Ltext4@PAGEOFF
mov x1, #14
bl _fen_write
mov x0, x21
bl Lprint0
adrp x0, Ltext5@PAGE
add x0, x0, Ltext5@PAGEOFF
mov x1, #1
bl _fen_write
mov x0, #0
mov x22, x0
movz x0, #0
str x0, [x20, #0]
ldr x0, [x20, #0]
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse253:
mov x1, x21
cmp x1, #16
b.ne Lelse269
adrp x0, Lbytes275@PAGE
add x0, x0, Lbytes275@PAGEOFF
str x0, [x19, #0]
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #32767, lsl #48
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lelse269:
adrp x0, Lbytes279@PAGE
add x0, x0, Lbytes279@PAGEOFF
str x0, [x19, #0]
movz x0, #0
movk x0, #32768, lsl #48
mov x22, x0
ldr x8, [x19, #0]
mov x9, x22
bl Ldirect22
cbnz x1, Lunwind129
str x0, [sp, #-16]!
ldr x0, [x19, #0]
str xzr, [x19, #0]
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
ldr x0, [sp], #16
mov x1, #0
b Lreturn129
Lreturn129:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind129:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #3
bl _fen_drop_frame
mov x0, x23
mov x23, xzr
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
mov x0, x24
mov x24, xzr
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
mov x0, x25
mov x25, xzr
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
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
.p2align 2
Lreport40:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition40@PAGE
add x0, x0, Lposition40@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition40:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport57:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition57@PAGE
add x0, x0, Lposition57@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition57:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 56
.byte 58
.byte 52
.byte 52
.byte 10
.byte 0
.p2align 2
Lreport79:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition79@PAGE
add x0, x0, Lposition79@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition79:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 50
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport94:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition94@PAGE
add x0, x0, Lposition94@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition94:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 51
.byte 58
.byte 53
.byte 53
.byte 10
.byte 0
.p2align 2
Lreport115:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition115@PAGE
add x0, x0, Lposition115@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition115:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 55
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport126:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition126@PAGE
add x0, x0, Lposition126@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition126:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 56
.byte 58
.byte 51
.byte 53
.byte 10
.byte 0
.p2align 2
Lreport233:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition233@PAGE
add x0, x0, Lposition233@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition233:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 98
.byte 111
.byte 117
.byte 110
.byte 100
.byte 97
.byte 114
.byte 121
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 51
.byte 51
.byte 58
.byte 50
.byte 57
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
Ltext5:
.byte 10
Ltext4:
.byte 101
.byte 109
.byte 105
.byte 116
.byte 32
.byte 34
.byte 115
.byte 116
.byte 97
.byte 114
.byte 116
.byte 34
.byte 58
.byte 32
Ltext3:
.byte 10
Ltext2:
.byte 101
.byte 109
.byte 105
.byte 116
.byte 32
.byte 34
.byte 98
.byte 117
.byte 102
.byte 102
.byte 101
.byte 114
.byte 34
.byte 58
.byte 32
Ltext1:
.byte 10
Ltext0:
.byte 101
.byte 109
.byte 105
.byte 116
.byte 32
.byte 34
.byte 114
.byte 101
.byte 97
.byte 100
.byte 34
.byte 58
.byte 32
.p2align 3
Lbytes279:
.long 0
.short 0xffff
.byte 0,11
.quad 3
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.p2align 3
Lbytes275:
.long 0
.short 0xffff
.byte 0,11
.quad 3
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.p2align 3
Lbytes263:
.long 0
.short 0xffff
.byte 0,11
.quad 2
.zero 56
.byte 0x31
.byte 0x2c
.p2align 3
Lbytes251:
.long 0
.short 0xffff
.byte 0,11
.quad 4
.zero 56
.byte 0x31
.byte 0x32
.byte 0x2c
.byte 0x33
.p2align 3
Lbytes243:
.long 0
.short 0xffff
.byte 0,11
.quad 4
.zero 56
.byte 0x31
.byte 0x32
.byte 0x2c
.byte 0x33
.p2align 3
Lbytes235:
.long 0
.short 0xffff
.byte 0,11
.quad 9
.zero 56
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes234:
.long 0
.short 0xffff
.byte 0,11
.quad 8
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.p2align 3
Lbytes225:
.long 0
.short 0xffff
.byte 0,11
.quad 18
.zero 56
.byte 0x78
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x2c
.p2align 3
Lbytes217:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x78
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes209:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes201:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes193:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes185:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.p2align 3
Lbytes177:
.long 0
.short 0xffff
.byte 0,11
.quad 16
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.p2align 3
Lbytes169:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x2c
.p2align 3
Lbytes161:
.long 0
.short 0xffff
.byte 0,11
.quad 16
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x2c
.p2align 3
Lbytes153:
.long 0
.short 0xffff
.byte 0,11
.quad 15
.zero 56
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x35
.byte 0x36
.byte 0x37
.byte 0x38
.byte 0x39
.byte 0x30
.byte 0x31
.byte 0x32
.byte 0x33
.byte 0x34
.byte 0x2c
.p2align 3
Lbytes145:
.long 0
.short 0xffff
.byte 0,11
.quad 1
.zero 56
.byte 0x2c
.p2align 3
Lbytes137:
.long 0
.short 0xffff
.byte 0,11
.quad 0
.zero 56
LscanTable22:
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 1
.byte 0
.byte 0
.byte 0
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 2
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
