.text
.p2align 2
.globl _fenrir_entry
Lfn0:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x24, xzr
mov x25, xzr
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x3, #23
and x3, x3, #-16
sub sp, sp, x3
mov x19, sp
mov x2, #8
add x20, x19, x2
str xzr, [x19, #0]
mov x28, x0
mov x0, x28
ldrh w0, [x0, #4]
mov x2, #8
cmp x0, x2
b.eq Lmatch2x8
brk #0
Lmatch2x8:
mov x2, x28
ldr x0, [x2, #8]
mov x27, x0
ldr x0, [x2, #16]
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
mov x1, #1
bl _fen_split_reuse
b 9f
7:
mov x0, #0
9:
mov x26, x0
mov x0, x27
ldrh w0, [x0, #4]
mov x2, #7
cmp x0, x2
b.eq Lmatch6x7
brk #0
Lmatch6x7:
mov x2, x27
ldr x0, [x2, #8]
mov x22, x0
mov x0, x27
mov x27, xzr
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
mov x25, x0
mov x0, x22
cmp x0, #0
cset x0, eq
mov x23, x0
mov x4, x26
mov x26, xzr
cbnz x4, Lreuse10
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
bl Lreport10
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
b Lfill10
Lreuse10:
mov x0, x4
mov w1, #7
strh w1, [x0, #4]
mov w2, #0
strb w2, [x0, #6]
Lfill10:
str xzr, [x0, #16]
mov x2, x23
str x2, [x0, #8]
mov x24, x0
mov x4, x25
mov x25, xzr
cbnz x4, Lreuse9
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
bl Lreport9
b Lunwind0
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #8
strh w4, [x0, #4]
mov w4, #1025
strh w4, [x0, #6]
b Lfill9
Lreuse9:
mov x0, x4
mov w1, #8
strh w1, [x0, #4]
mov w2, #1
strb w2, [x0, #6]
Lfill9:
mov x2, x24
mov x24, xzr
str x2, [x0, #8]
mov x2, x21
str x2, [x0, #16]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x24, x0
mov x0, x24
mov x24, xzr
mov x1, #0
b Lreturn0
Lreturn0:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind0:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #1
bl _fen_drop_frame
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
Lfn14:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x27, xzr
mov x28, xzr
mov x28, x0
mov x0, x28
ldrh w0, [x0, #4]
mov x2, #8
cmp x0, x2
b.eq Lmatch16x8
brk #0
Lmatch16x8:
mov x2, x28
ldr x0, [x2, #8]
mov x27, x0
mov x0, x28
mov x28, xzr
ldr w2, [x0, #0]
cbz w2, 9f
cmp w2, #1
b.ne 8f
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
mov x1, #1
bl _fen_split_drop
9:
mov x0, x27
ldrh w0, [x0, #4]
mov x2, #7
cmp x0, x2
b.eq Lmatch20x7
brk #0
Lmatch20x7:
mov x2, x27
ldr x0, [x2, #8]
mov x21, x0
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
mov x0, x21
mov x1, #0
b Lreturn14
Lreturn14:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind14:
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
_fenrir_entry:
Lfn24:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x24, xzr
mov x25, xzr
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x21, x0
movz x0, #0
mov x22, x0
mov x1, x21
mov x0, x22
cmp x1, x0
cset x0, lt
mov x23, x0
mov x0, x23
mov x22, x0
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
bl Lreport28
b Lunwind24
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
mov x2, x22
str x2, [x0, #8]
mov x28, x0
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
mov x27, x0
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
bl Lreport34
b Lunwind24
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #8
strh w4, [x0, #4]
mov w4, #1025
strh w4, [x0, #6]
mov x2, x27
mov x27, xzr
str x2, [x0, #8]
mov x2, x21
str x2, [x0, #16]
mov x26, x0
mov x0, x26
mov x26, xzr
mov x27, x0
mov x1, x21
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport41
b Lunwind24
1:
mov x22, x0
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
bl Lreport39
b Lunwind24
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #8
strh w4, [x0, #4]
mov w4, #1025
strh w4, [x0, #6]
mov x2, x28
mov x28, xzr
str x2, [x0, #8]
mov x2, x22
str x2, [x0, #16]
mov x26, x0
mov x0, x27
mov x27, xzr
bl Lfn0
cbnz x1, Lunwind24
mov x25, x0
mov x0, x25
mov x25, xzr
bl Lfn14
cbnz x1, Lunwind24
mov x22, x0
mov x0, x26
mov x26, xzr
bl Lfn14
cbnz x1, Lunwind24
mov x23, x0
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
bl Lreport48
b Lunwind24
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #0
strh w4, [x0, #4]
mov w4, #1024
strh w4, [x0, #6]
mov x2, x22
str x2, [x0, #8]
mov x2, x23
str x2, [x0, #16]
mov x24, x0
mov x0, x24
mov x24, xzr
mov x1, #0
b Lreturn24
Lreturn24:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind24:
stp x0, x1, [sp, #-16]!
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
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
.p2align 2
Lreport9:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition9@PAGE
add x0, x0, Lposition9@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition9:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 112
.byte 97
.byte 114
.byte 101
.byte 110
.byte 116
.byte 45
.byte 99
.byte 101
.byte 108
.byte 108
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 58
.byte 53
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport10:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition10@PAGE
add x0, x0, Lposition10@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition10:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 112
.byte 97
.byte 114
.byte 101
.byte 110
.byte 116
.byte 45
.byte 99
.byte 101
.byte 108
.byte 108
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 58
.byte 54
.byte 49
.byte 10
.byte 0
.p2align 2
Lreport28:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition28@PAGE
add x0, x0, Lposition28@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition28:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 115
.byte 104
.byte 97
.byte 114
.byte 101
.byte 100
.byte 45
.byte 99
.byte 104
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
.byte 50
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport34:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition34@PAGE
add x0, x0, Lposition34@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition34:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 115
.byte 104
.byte 97
.byte 114
.byte 101
.byte 100
.byte 45
.byte 99
.byte 104
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 53
.byte 58
.byte 50
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport39:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition39@PAGE
add x0, x0, Lposition39@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition39:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 115
.byte 104
.byte 97
.byte 114
.byte 101
.byte 100
.byte 45
.byte 99
.byte 104
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 58
.byte 50
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport41:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition41@PAGE
add x0, x0, Lposition41@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition41:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 115
.byte 104
.byte 97
.byte 114
.byte 101
.byte 100
.byte 45
.byte 99
.byte 104
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 58
.byte 51
.byte 55
.byte 10
.byte 0
.p2align 2
Lreport48:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition48@PAGE
add x0, x0, Lposition48@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition48:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 109
.byte 111
.byte 100
.byte 101
.byte 108
.byte 115
.byte 47
.byte 99
.byte 111
.byte 109
.byte 112
.byte 105
.byte 108
.byte 101
.byte 114
.byte 47
.byte 115
.byte 104
.byte 97
.byte 114
.byte 101
.byte 100
.byte 45
.byte 99
.byte 104
.byte 105
.byte 108
.byte 100
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 56
.byte 58
.byte 49
.byte 52
.byte 10
.byte 0
.p2align 2
.globl _fen_print_result
_fen_print_result:
b Lprint0
.p2align 2
.globl _fen_drop_result
_fen_drop_result:
b _fen_drop
Lprint0:
stp x19, x30, [sp, #-16]!
mov x19, x0
adrp x0, Ltext0@PAGE
add x0, x0, Ltext0@PAGEOFF
mov x1, #6
bl _fen_write
adrp x0, Ltext1@PAGE
add x0, x0, Ltext1@PAGEOFF
mov x1, #1
bl _fen_write
ldr x0, [x19, #8]
bl Lprint1
adrp x0, Ltext2@PAGE
add x0, x0, Ltext2@PAGEOFF
mov x1, #1
bl _fen_write
ldr x0, [x19, #16]
bl Lprint1
adrp x0, Ltext3@PAGE
add x0, x0, Ltext3@PAGEOFF
mov x1, #1
bl _fen_write
5:
ldp x19, x30, [sp], #16
ret
Lprint1:
stp x19, x30, [sp, #-16]!
mov x19, x0
cbz x0, 4f
adrp x0, Ltext4@PAGE
add x0, x0, Ltext4@PAGEOFF
mov x1, #4
bl _fen_write
b 5f
4:
adrp x0, Ltext5@PAGE
add x0, x0, Ltext5@PAGEOFF
mov x1, #5
bl _fen_write
5:
ldp x19, x30, [sp], #16
ret
Ltext5:
.byte 102
.byte 97
.byte 108
.byte 115
.byte 101
Ltext4:
.byte 116
.byte 114
.byte 117
.byte 101
Ltext3:
.byte 41
Ltext2:
.byte 32
Ltext1:
.byte 32
Ltext0:
.byte 40
.byte 116
.byte 117
.byte 112
.byte 108
.byte 101
