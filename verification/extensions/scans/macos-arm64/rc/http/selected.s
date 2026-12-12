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
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
mov x21, x0
movz x0, #65
mov x22, x0
movz x0, #90
mov x23, x0
mov x8, x21
mov x9, x22
mov x10, x23
bl Ldirect0
cbnz x1, Lunwind22
mov x24, x0
mov x0, x24
mov x22, x0
mov x0, x22
cbz x0, Lelse24
mov x1, x21
adds x0, x1, #32
b.vc 1f
mov x1, #1
bl Lreport30
b Lunwind22
1:
mov x23, x0
mov x0, x23
mov x1, #0
b Lreturn22
Lelse24:
mov x0, x21
mov x1, #0
b Lreturn22
Lreturn22:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind22:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lfn34:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
ldr x11, [x0, #32]
ldr x12, [x0, #40]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #5
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
stp x14, x15, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x8, x9, [sp, #-16]!
bl Ldirect34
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
ldr x0, [sp, #32]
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
Ldirect34:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x3, #31
and x3, x3, #-16
sub sp, sp, x3
mov x19, sp
mov x2, #0
add x20, x19, x2
mov x21, x8
mov x22, x9
mov x23, x10
mov x24, x11
mov x25, x12
Lbody34:
mov x0, x23
ldr x0, [x0, #8]
mov x26, x0
mov x1, x24
mov x0, x26
cmp x1, x0
b.ne Lelse56
mov x0, #1
mov x27, x0
mov x0, x27
mov x1, #0
b Lreturn34
Lelse56:
mov x0, x21
ldr x0, [x0, #8]
mov x26, x0
mov x1, x22
mov x0, x26
cmp x1, x0
b.lt Lelse62
mov x0, #0
mov x27, x0
mov x0, x27
mov x1, #0
b Lreturn34
Lelse62:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport70
b Lunwind34
3:
mov x26, x0
mov x0, x25
cbz x0, Lelse75
mov x0, x26
bl Lfn22
cbnz x1, Lunwind34
mov x27, x0
mov x0, x27
mov x27, x0
b Lendif75
Lelse75:
mov x0, x26
mov x27, x0
Lendif75:
mov x0, x23
mov x1, x24
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport80
b Lunwind34
3:
mov x28, x0
mov x1, x27
mov x0, x28
cmp x1, x0
b.ne Lelse73
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport86
b Lunwind34
1:
str x0, [x20, #0]
mov x1, x24
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport90
b Lunwind34
1:
str x0, [x20, #8]
mov x8, x21
ldr x9, [x20, #0]
mov x10, x23
ldr x11, [x20, #8]
mov x12, x25
b Lrepeat34
Lelse73:
mov x0, #0
mov x27, x0
mov x0, x27
mov x1, #0
b Lreturn34
Lreturn34:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind34:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat34:
mov x21, x8
mov x22, x9
mov x23, x10
mov x24, x11
mov x25, x12
b Lbody34
Lfn95:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
ldr x11, [x0, #32]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #9
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
stp x14, x15, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x8, x9, [sp, #-16]!
bl Ldirect95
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
ldr x0, [sp, #40]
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
Ldirect95:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x21, x8
mov x22, x9
mov x23, x10
mov x24, x11
mov x1, x23
mov x0, x22
subs x0, x1, x0
b.vc 1f
mov x1, #1
bl Lreport115
b Lunwind95
1:
mov x25, x0
mov x0, x24
ldr x0, [x0, #8]
mov x26, x0
mov x1, x25
mov x0, x26
cmp x1, x0
b.ne Lelse113
movz x0, #0
mov x27, x0
mov x0, #1
mov x28, x0
mov x8, x21
mov x9, x22
mov x10, x24
mov x11, x27
mov x12, x28
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
b Ldirect34
Lelse113:
mov x0, #0
mov x25, x0
mov x0, x25
mov x1, #0
b Lreturn95
Lreturn95:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind95:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lfn128:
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
bl Ldirect128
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
Ldirect128:
ldrh w3, [x8, #4]
mov w4, #0xffff
cmp w3, w4
b.ne 9f
ldr x4, [x8, #8]
cmp x9, x4
b.hi 9f
add x2, x8, #72
adrp x0, LscanTable128@PAGE
add x0, x0, LscanTable128@PAGEOFF
movi v1.16b, #33
movi v2.16b, #126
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
Lbody128:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse138
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn128
Lelse138:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport146
b Lunwind128
3:
mov x23, x0
mov x1, x23
cmp x1, #32
b.ne Lelse149
mov x0, x22
mov x1, #0
b Lreturn128
Lelse149:
movz x0, #33
mov x24, x0
movz x0, #126
mov x25, x0
mov x8, x23
mov x9, x24
mov x10, x25
bl Ldirect0
cbnz x1, Lunwind128
mov x26, x0
mov x0, x26
mov x24, x0
mov x0, x24
cbz x0, Lelse154
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport163
b Lunwind128
1:
mov x25, x0
mov x8, x21
mov x9, x25
b Lrepeat128
Lelse154:
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn128
Lreturn128:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind128:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat128:
mov x21, x8
mov x22, x9
b Lbody128
Lfn167:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
ldp x29, x30, [sp], #16
Ldirect167:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x28, xzr
mov x28, x8
mov x21, x9
mov x22, x10
Lbody167:
mov x1, x21
mov x0, x22
cmp x1, x0
b.ne Lelse181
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
mov x0, #1
mov x23, x0
mov x0, x23
mov x1, #0
b Lreturn167
Lelse181:
mov x0, x28
mov x1, x21
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport189
b Lunwind167
3:
mov x23, x0
movz x0, #48
mov x24, x0
movz x0, #57
mov x25, x0
mov x8, x23
mov x9, x24
mov x10, x25
bl Ldirect0
cbnz x1, Lunwind167
mov x26, x0
mov x0, x26
mov x23, x0
mov x0, x23
cbz x0, Lelse186
mov x1, x21
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport197
b Lunwind167
1:
mov x24, x0
mov x8, x28
mov x28, xzr
mov x9, x24
mov x10, x22
b Lrepeat167
Lelse186:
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
mov x0, #0
mov x23, x0
mov x0, x23
mov x1, #0
b Lreturn167
Lreturn167:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind167:
stp x0, x1, [sp, #-16]!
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
Lrepeat167:
mov x28, x8
mov x21, x9
mov x22, x10
b Lbody167
Lfn202:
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
ldp x29, x30, [sp], #16
Ldirect202:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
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
mov x28, x8
mov x21, x9
mov x1, x21
cmp x1, #5
b.ne Lelse212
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
adrp x0, Lstatic0@PAGE
add x0, x0, Lstatic0@PAGEOFF
mov x27, x0
mov x0, x27
mov x27, xzr
mov x1, #0
b Lreturn202
Lelse212:
mov x1, x21
cmp x1, #11
b.ne Lelse218
movz x0, #4
mov x22, x0
adrp x0, Lbytes226@PAGE
add x0, x0, Lbytes226@PAGEOFF
mov x26, x0
movz x0, #0
mov x23, x0
mov x0, #0
mov x24, x0
mov x8, x28
mov x9, x22
mov x10, x26
mov x11, x23
mov x12, x24
bl Ldirect34
cbnz x1, Lunwind202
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
mov x25, x0
mov x0, x25
mov x22, x0
mov x0, x22
mov x22, x0
b Lendif218
Lelse218:
mov x0, #0
mov x23, x0
mov x0, x23
mov x22, x0
Lendif218:
mov x0, x22
cbz x0, Lelse217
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
adrp x0, Lstatic1@PAGE
add x0, x0, Lstatic1@PAGEOFF
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn202
Lelse217:
mov x1, x21
cmp x1, #11
b.le Lelse232
movz x0, #4
mov x22, x0
adrp x0, Lbytes240@PAGE
add x0, x0, Lbytes240@PAGEOFF
str x0, [x19, #0]
movz x0, #0
mov x23, x0
mov x0, #0
mov x24, x0
mov x8, x28
mov x9, x22
ldr x10, [x19, #0]
mov x11, x23
mov x12, x24
bl Ldirect34
cbnz x1, Lunwind202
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
mov x25, x0
mov x0, x25
mov x22, x0
mov x0, x22
mov x22, x0
b Lendif232
Lelse232:
mov x0, #0
mov x23, x0
mov x0, x23
mov x22, x0
Lendif232:
mov x0, x22
cbz x0, Lelse231
movz x0, #11
mov x23, x0
mov x8, x28
mov x28, xzr
mov x9, x23
mov x10, x21
bl Ldirect167
cbnz x1, Lunwind202
mov x24, x0
mov x0, x24
mov x23, x0
mov x0, x23
cbz x0, Lelse244
movz x0, #11
mov x24, x0
mov x1, x21
subs x0, x1, #11
b.vc 1f
mov x1, #1
bl Lreport252
b Lunwind202
1:
mov x25, x0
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
bl Lreport250
b Lunwind202
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #9
strh w4, [x0, #4]
mov w4, #1024
strh w4, [x0, #6]
mov x2, x24
str x2, [x0, #8]
mov x2, x25
str x2, [x0, #16]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn202
Lelse244:
adrp x0, Lstatic2@PAGE
add x0, x0, Lstatic2@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn202
Lelse231:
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
adrp x0, Lstatic2@PAGE
add x0, x0, Lstatic2@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn202
Lreturn202:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind202:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #1
bl _fen_drop_frame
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
Lfn257:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
bl Ldirect257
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
Ldirect257:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
mov x21, x8
mov x22, x9
mov x23, x10
Lbody257:
mov x0, x21
ldr x0, [x0, #8]
mov x24, x0
mov x1, x23
mov x0, x24
cmp x1, x0
b.ne Lelse271
mov x0, #0
mov x25, x0
mov x0, x25
mov x1, #0
b Lreturn257
Lelse271:
mov x0, x21
mov x1, x23
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport280
b Lunwind257
3:
mov x24, x0
mov x1, x22
mov x0, x24
cmp x1, x0
b.ne Lelse277
mov x0, #1
mov x25, x0
mov x0, x25
mov x1, #0
b Lreturn257
Lelse277:
mov x1, x23
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport288
b Lunwind257
1:
mov x24, x0
mov x8, x21
mov x9, x22
mov x10, x24
b Lrepeat257
Lreturn257:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind257:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat257:
mov x21, x8
mov x22, x9
mov x23, x10
b Lbody257
Lfn291:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x28, xzr
mov x21, x0
movz x0, #48
mov x22, x0
movz x0, #57
mov x23, x0
mov x8, x21
mov x9, x22
mov x10, x23
bl Ldirect0
cbnz x1, Lunwind291
mov x24, x0
mov x0, x24
mov x22, x0
mov x0, x22
cbz x0, Lelse293
mov x0, #1
mov x23, x0
mov x0, x23
mov x1, #0
b Lreturn291
Lelse293:
mov x0, x21
bl Lfn22
cbnz x1, Lunwind291
mov x22, x0
movz x0, #97
mov x23, x0
movz x0, #122
mov x24, x0
mov x8, x22
mov x9, x23
mov x10, x24
bl Ldirect0
cbnz x1, Lunwind291
mov x25, x0
mov x0, x25
mov x22, x0
mov x0, x22
cbz x0, Lelse300
mov x0, #1
mov x23, x0
mov x0, x23
mov x1, #0
b Lreturn291
Lelse300:
adrp x0, Lbytes310@PAGE
add x0, x0, Lbytes310@PAGEOFF
mov x28, x0
movz x0, #0
mov x22, x0
mov x8, x28
mov x9, x21
mov x10, x22
bl Ldirect257
cbnz x1, Lunwind291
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
b Lreturn291
Lreturn291:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind291:
stp x0, x1, [sp, #-16]!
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
Lfn313:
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
bl Ldirect313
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
Ldirect313:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
mov x21, x8
mov x22, x9
Lbody313:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse323
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn313
Lelse323:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport331
b Lunwind313
3:
mov x23, x0
mov x1, x23
cmp x1, #58
b.ne Lelse334
mov x0, x22
mov x1, #0
b Lreturn313
Lelse334:
mov x0, x23
bl Lfn291
cbnz x1, Lunwind313
mov x24, x0
mov x0, x24
cbz x0, Lelse339
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport345
b Lunwind313
1:
mov x25, x0
mov x8, x21
mov x9, x25
b Lrepeat313
Lelse339:
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn313
Lreturn313:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind313:
sub sp, x29, #48
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat313:
mov x21, x8
mov x22, x9
b Lbody313
Lfn349:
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
bl Ldirect349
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
Ldirect349:
ldrh w3, [x8, #4]
mov w4, #0xffff
cmp w3, w4
b.ne 9f
ldr x4, [x8, #8]
cmp x9, x4
b.hi 9f
add x2, x8, #72
adrp x0, LscanTable349@PAGE
add x0, x0, LscanTable349@PAGEOFF
movi v1.16b, #32
movi v2.16b, #126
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
stp x27, x28, [sp, #-16]!
mov x21, x8
mov x22, x9
Lbody349:
mov x0, x21
ldr x0, [x0, #8]
mov x23, x0
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse359
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn349
Lelse359:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport367
b Lunwind349
3:
mov x23, x0
mov x1, x23
cmp x1, #13
b.ne Lelse370
mov x0, x22
mov x1, #0
b Lreturn349
Lelse370:
mov x1, x23
cmp x1, #9
b.ne Lelse376
mov x0, #1
mov x24, x0
mov x0, x24
mov x24, x0
b Lendif376
Lelse376:
movz x0, #32
mov x25, x0
movz x0, #126
mov x26, x0
mov x8, x23
mov x9, x25
mov x10, x26
bl Ldirect0
cbnz x1, Lunwind349
mov x27, x0
mov x0, x27
mov x25, x0
mov x0, x25
mov x24, x0
Lendif376:
mov x0, x24
cbz x0, Lelse375
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport389
b Lunwind349
1:
mov x25, x0
mov x8, x21
mov x9, x25
b Lrepeat349
Lelse375:
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
mov x0, x24
mov x1, #0
b Lreturn349
Lreturn349:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind349:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat349:
mov x21, x8
mov x22, x9
b Lbody349
Lfn393:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
mov x21, x0
mov x1, x21
cmp x1, #32
b.ne Lelse395
mov x0, #1
mov x22, x0
mov x0, x22
mov x1, #0
b Lreturn393
Lelse395:
movz x0, #9
mov x22, x0
mov x1, x21
mov x0, x22
cmp x1, x0
cset x0, eq
mov x23, x0
mov x0, x23
mov x22, x0
mov x0, x22
mov x1, #0
b Lreturn393
Lreturn393:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind393:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lfn403:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
ldp x29, x30, [sp], #16
Ldirect403:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x28, xzr
mov x28, x8
mov x21, x9
mov x22, x10
Lbody403:
mov x1, x21
mov x0, x22
cmp x1, x0
b.ne Lelse417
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
b Lreturn403
Lelse417:
mov x0, x28
mov x1, x21
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport424
b Lunwind403
3:
mov x23, x0
mov x0, x23
bl Lfn393
cbnz x1, Lunwind403
mov x24, x0
mov x0, x24
mov x23, x0
mov x0, x23
cbz x0, Lelse422
mov x1, x21
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport430
b Lunwind403
1:
mov x24, x0
mov x8, x28
mov x28, xzr
mov x9, x24
mov x10, x22
b Lrepeat403
Lelse422:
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
mov x0, x21
mov x1, #0
b Lreturn403
Lreturn403:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind403:
stp x0, x1, [sp, #-16]!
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
Lrepeat403:
mov x28, x8
mov x21, x9
mov x22, x10
b Lbody403
Lfn435:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
ldp x29, x30, [sp], #16
Ldirect435:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x28, xzr
mov x28, x8
mov x21, x9
mov x22, x10
Lbody435:
mov x1, x21
mov x0, x22
cmp x1, x0
b.ne Lelse449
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
b Lreturn435
Lelse449:
mov x1, x22
subs x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport458
b Lunwind435
1:
mov x23, x0
mov x0, x28
mov x1, x23
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport456
b Lunwind435
3:
mov x24, x0
mov x0, x24
mov x23, x0
mov x0, x23
bl Lfn393
cbnz x1, Lunwind435
mov x24, x0
mov x0, x24
mov x23, x0
mov x0, x23
cbz x0, Lelse454
mov x1, x22
subs x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport465
b Lunwind435
1:
mov x24, x0
mov x8, x28
mov x28, xzr
mov x9, x21
mov x10, x24
b Lrepeat435
Lelse454:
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
b Lreturn435
Lreturn435:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind435:
stp x0, x1, [sp, #-16]!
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
Lrepeat435:
mov x28, x8
mov x21, x9
mov x22, x10
b Lbody435
Lfn469:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
bl Ldirect469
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
Ldirect469:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
mov x21, x8
mov x22, x9
mov x23, x10
Lbody469:
mov x1, x22
mov x0, x23
cmp x1, x0
b.ne Lelse483
mov x0, x23
mov x1, #0
b Lreturn469
Lelse483:
mov x0, x21
mov x1, x22
bl _fen_bytes_index
tbz x0, #63, 3f
mov x1, #4
bl Lreport490
b Lunwind469
3:
mov x24, x0
mov x1, x24
cmp x1, #44
b.ne Lelse488
mov x0, x22
mov x1, #0
b Lreturn469
Lelse488:
mov x1, x22
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport498
b Lunwind469
1:
mov x24, x0
mov x8, x21
mov x9, x24
mov x10, x23
b Lrepeat469
Lreturn469:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind469:
sub sp, x29, #32
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lrepeat469:
mov x21, x8
mov x22, x9
mov x23, x10
b Lbody469
Lfn502:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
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
ldp x29, x30, [sp], #16
Ldirect502:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x27, xzr
mov x28, xzr
mov x28, x8
mov x21, x9
mov x22, x10
Lbody502:
mov x8, x28
mov x9, x21
mov x10, x22
bl Ldirect469
cbnz x1, Lunwind502
mov x23, x0
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
mov x27, x0
mov x8, x27
mov x27, xzr
mov x9, x21
mov x10, x23
bl Ldirect403
cbnz x1, Lunwind502
mov x24, x0
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
mov x27, x0
mov x8, x27
mov x27, xzr
mov x9, x24
mov x10, x23
bl Ldirect435
cbnz x1, Lunwind502
mov x25, x0
adrp x0, Lbytes540@PAGE
add x0, x0, Lbytes540@PAGEOFF
mov x27, x0
mov x8, x28
mov x9, x24
mov x10, x25
mov x11, x27
bl Ldirect95
cbnz x1, Lunwind502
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
mov x26, x0
mov x0, x26
mov x25, x0
mov x0, x25
cbz x0, Lelse530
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
mov x0, #1
mov x26, x0
mov x0, x26
mov x1, #0
b Lreturn502
Lelse530:
mov x1, x23
mov x0, x22
cmp x1, x0
b.ne Lelse542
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
mov x0, #0
mov x25, x0
mov x0, x25
mov x1, #0
b Lreturn502
Lelse542:
mov x1, x23
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport550
b Lunwind502
1:
mov x25, x0
mov x8, x28
mov x28, xzr
mov x9, x25
mov x10, x22
b Lrepeat502
Lreturn502:
sub sp, x29, #64
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind502:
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
Lrepeat502:
mov x28, x8
mov x21, x9
mov x22, x10
b Lbody502
Lfn554:
ldr x8, [x0, #8]
ldr x9, [x0, #16]
ldr x10, [x0, #24]
ldr x11, [x0, #32]
ldr x12, [x0, #40]
stp x29, x30, [sp, #-16]!
stp x8, x9, [sp, #-16]!
stp x10, x11, [sp, #-16]!
stp x12, x13, [sp, #-16]!
stp x14, x15, [sp, #-16]!
mov x1, #5
bl _fen_split_drop
ldp x14, x15, [sp], #16
ldp x12, x13, [sp], #16
ldp x10, x11, [sp], #16
ldp x8, x9, [sp], #16
ldp x29, x30, [sp], #16
Ldirect554:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x3, #79
and x3, x3, #-16
sub sp, sp, x3
mov x19, sp
mov x2, #16
add x20, x19, x2
stp xzr, xzr, [x19, #0]
mov x28, x8
mov x21, x9
mov x27, x10
mov x22, x11
mov x23, x12
Lbody554:
adrp x0, Lbytes581@PAGE
add x0, x0, Lbytes581@PAGEOFF
mov x26, x0
movz x0, #0
mov x24, x0
mov x0, #0
mov x25, x0
mov x8, x28
mov x9, x21
mov x10, x26
mov x11, x24
mov x12, x25
bl Ldirect34
cbnz x1, Lunwind554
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
str x0, [x20, #0]
ldr x0, [x20, #0]
mov x24, x0
mov x0, x24
cbz x0, Lelse576
mov x0, x22
cbz x0, Lelse585
mov x1, x21
adds x0, x1, #2
b.vc 1f
mov x1, #1
bl Lreport588
b Lunwind554
1:
mov x25, x0
mov x0, x28
ldr x0, [x0, #8]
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
str x0, [x20, #0]
mov x1, x25
ldr x0, [x20, #0]
cmp x1, x0
cset x0, eq
str x0, [x20, #8]
ldr x0, [x20, #8]
mov x25, x0
mov x0, x25
mov x25, x0
b Lendif585
Lelse585:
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
mov x0, #0
str x0, [x20, #0]
ldr x0, [x20, #0]
mov x25, x0
Lendif585:
mov x0, x25
cbz x0, Lelse584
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
bl Lreport594
b Lunwind554
4:
str x5, [x3, #32]
2:
ldr x4, [x3, #48]
add x4, x4, #1
str x4, [x3, #48]
mov w4, #1
str w4, [x0, #0]
mov w4, #13
strh w4, [x0, #4]
mov w4, #1025
strh w4, [x0, #6]
mov x2, x27
mov x27, xzr
str x2, [x0, #8]
mov x2, x23
str x2, [x0, #16]
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn554
Lelse584:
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lelse576:
mov x8, x28
mov x9, x21
bl Ldirect313
cbnz x1, Lunwind554
mov x24, x0
mov x1, x24
mov x0, x21
cmp x1, x0
b.gt Lelse604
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lelse604:
mov x1, x24
adds x0, x1, #1
b.vc 1f
mov x1, #1
bl Lreport611
b Lunwind554
1:
mov x25, x0
mov x8, x28
mov x9, x25
bl Ldirect349
cbnz x1, Lunwind554
str x0, [x20, #0]
ldr x1, [x20, #0]
cmp x1, #0
b.ge Lelse620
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lelse620:
adrp x0, Lbytes630@PAGE
add x0, x0, Lbytes630@PAGEOFF
str x0, [x19, #0]
movz x0, #0
str x0, [x20, #8]
mov x0, #0
str x0, [x20, #16]
mov x8, x28
ldr x9, [x20, #0]
ldr x10, [x19, #0]
ldr x11, [x20, #8]
ldr x12, [x20, #16]
bl Ldirect34
cbnz x1, Lunwind554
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
str x0, [x20, #24]
ldr x0, [x20, #24]
str x0, [x20, #8]
ldr x0, [x20, #8]
cbz x0, Lelse625
adrp x0, Lbytes639@PAGE
add x0, x0, Lbytes639@PAGEOFF
str x0, [x19, #0]
mov x8, x28
mov x9, x21
mov x10, x24
ldr x11, [x19, #0]
bl Ldirect95
cbnz x1, Lunwind554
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
str x0, [x20, #16]
ldr x0, [x20, #16]
cbz x0, Lelse633
mov x0, x22
cbz x0, Lelse641
mov x0, #1
str x0, [x20, #24]
ldr x0, [x20, #24]
str x0, [x20, #24]
b Lendif641
Lelse641:
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
str x0, [x19, #0]
ldr x8, [x19, #0]
str xzr, [x19, #0]
mov x9, x25
ldr x10, [x20, #0]
bl Ldirect403
cbnz x1, Lunwind554
str x0, [x20, #32]
ldr x1, [x20, #32]
ldr x0, [x20, #0]
cmp x1, x0
cset x0, eq
str x0, [x20, #40]
ldr x0, [x20, #40]
str x0, [x20, #32]
ldr x0, [x20, #32]
str x0, [x20, #24]
Lendif641:
ldr x0, [x20, #24]
cbz x0, Lelse640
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lelse640:
ldr x1, [x20, #0]
adds x0, x1, #2
b.vc 1f
mov x1, #1
bl Lreport655
b Lunwind554
1:
str x0, [x20, #24]
mov x0, #1
str x0, [x20, #32]
mov x8, x28
mov x28, xzr
ldr x9, [x20, #24]
mov x10, x27
mov x27, xzr
ldr x11, [x20, #32]
mov x12, x23
b Lrepeat554
Lelse633:
adrp x0, Lbytes668@PAGE
add x0, x0, Lbytes668@PAGEOFF
str x0, [x19, #0]
mov x8, x28
mov x9, x21
mov x10, x24
ldr x11, [x19, #0]
bl Ldirect95
cbnz x1, Lunwind554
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
str x0, [x20, #16]
ldr x0, [x20, #16]
cbz x0, Lelse662
mov x0, #1
str x0, [x20, #24]
ldr x0, [x20, #24]
str x0, [x20, #16]
b Lendif662
Lelse662:
adrp x0, Lbytes675@PAGE
add x0, x0, Lbytes675@PAGEOFF
str x0, [x19, #0]
mov x8, x28
mov x9, x21
mov x10, x24
ldr x11, [x19, #0]
bl Ldirect95
cbnz x1, Lunwind554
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
str x0, [x20, #24]
ldr x0, [x20, #24]
str x0, [x20, #16]
Lendif662:
ldr x0, [x20, #16]
cbz x0, Lelse661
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lelse661:
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
str x0, [x19, #0]
ldr x1, [x20, #0]
adds x0, x1, #2
b.vc 1f
mov x1, #1
bl Lreport680
b Lunwind554
1:
str x0, [x20, #16]
mov x0, x23
cbz x0, Lelse685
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
mov x0, #1
str x0, [x20, #24]
ldr x0, [x20, #24]
str x0, [x20, #24]
b Lendif685
Lelse685:
adrp x0, Lbytes694@PAGE
add x0, x0, Lbytes694@PAGEOFF
str x0, [x19, #8]
mov x8, x28
mov x9, x21
mov x10, x24
ldr x11, [x19, #8]
bl Ldirect95
cbnz x1, Lunwind554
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
ldr x0, [sp], #16
str x0, [x20, #32]
ldr x0, [x20, #32]
cbz x0, Lelse688
mov x8, x28
mov x28, xzr
mov x9, x25
ldr x10, [x20, #0]
bl Ldirect502
cbnz x1, Lunwind554
str x0, [x20, #40]
ldr x0, [x20, #40]
str x0, [x20, #32]
b Lendif688
Lelse688:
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
mov x0, #0
str x0, [x20, #40]
ldr x0, [x20, #40]
str x0, [x20, #32]
Lendif688:
ldr x0, [x20, #32]
str x0, [x20, #24]
Lendif685:
ldr x8, [x19, #0]
str xzr, [x19, #0]
ldr x9, [x20, #16]
mov x10, x27
mov x27, xzr
mov x11, x22
ldr x12, [x20, #24]
b Lrepeat554
Lelse625:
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn554
Lreturn554:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind554:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #2
bl _fen_drop_frame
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
Lrepeat554:
mov x28, x8
mov x21, x9
mov x27, x10
mov x22, x11
mov x23, x12
b Lbody554
Lfn702:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
mov x25, xzr
mov x26, xzr
mov x27, xzr
mov x28, xzr
mov x3, #39
and x3, x3, #-16
sub sp, sp, x3
mov x19, sp
mov x2, #8
add x20, x19, x2
str xzr, [x19, #0]
mov x28, x0
mov x0, x28
ldr x0, [x0, #8]
mov x21, x0
movz x0, #8192
mov x22, x0
mov x1, x21
mov x0, x22
cmp x1, x0
b.le Lelse704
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
adrp x0, Lstatic4@PAGE
add x0, x0, Lstatic4@PAGEOFF
mov x27, x0
mov x0, x27
mov x27, xzr
mov x1, #0
b Lreturn702
Lelse704:
movz x0, #0
mov x21, x0
adrp x0, Lbytes715@PAGE
add x0, x0, Lbytes715@PAGEOFF
mov x26, x0
movz x0, #0
mov x22, x0
mov x0, #0
mov x23, x0
mov x8, x28
mov x9, x21
mov x10, x26
mov x11, x22
mov x12, x23
bl Ldirect34
cbnz x1, Lunwind702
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
mov x24, x0
mov x0, x24
mov x21, x0
mov x0, x21
cbz x0, Lelse710
movz x0, #4
mov x22, x0
mov x8, x28
mov x9, x22
bl Ldirect128
cbnz x1, Lunwind702
mov x23, x0
mov x0, x23
mov x22, x0
mov x1, x22
cmp x1, #0
b.ge Lelse724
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn702
Lelse724:
adrp x0, Lbytes734@PAGE
add x0, x0, Lbytes734@PAGEOFF
mov x25, x0
movz x0, #0
mov x23, x0
mov x0, #0
mov x24, x0
mov x8, x28
mov x9, x22
mov x10, x25
mov x11, x23
mov x12, x24
bl Ldirect34
cbnz x1, Lunwind702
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
str x0, [x20, #0]
ldr x0, [x20, #0]
mov x23, x0
mov x0, x23
cbz x0, Lelse729
mov x0, x28
cbz x0, 9f
ldr w2, [x0, #0]
cbz w2, 9f
add w2, w2, #1
str w2, [x0, #0]
9:
mov x25, x0
mov x1, x22
adds x0, x1, #11
b.vc 1f
mov x1, #1
bl Lreport740
b Lunwind702
1:
mov x24, x0
mov x8, x28
mov x28, xzr
mov x9, x22
bl Ldirect202
cbnz x1, Lunwind702
str x0, [x19, #0]
mov x0, #0
str x0, [x20, #0]
mov x0, #0
str x0, [x20, #8]
mov x8, x25
mov x25, xzr
mov x9, x24
ldr x10, [x19, #0]
str xzr, [x19, #0]
ldr x11, [x20, #0]
ldr x12, [x20, #8]
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
b Ldirect554
Lelse729:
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn702
Lelse710:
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
adrp x0, Lstatic3@PAGE
add x0, x0, Lstatic3@PAGEOFF
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn702
Lreturn702:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind702:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #1
bl _fen_drop_frame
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
.globl _http_response
_http_response:
Lfn751:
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
ldp x29, x30, [sp], #16
Ldirect751:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x19, x20, [sp, #-16]!
stp x21, x22, [sp, #-16]!
stp x23, x24, [sp, #-16]!
stp x25, x26, [sp, #-16]!
stp x27, x28, [sp, #-16]!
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
mov x28, x8
mov x21, x9
mov x0, x21
cbz x0, Lelse761
mov x0, x28
mov x28, xzr
bl Lfn702
cbnz x1, Lunwind751
mov x27, x0
mov x0, x27
ldrh w0, [x0, #4]
mov x2, #11
cmp x0, x2
b.eq Lmatch763x11
mov x2, #12
cmp x0, x2
b.eq Lmatch763x12
mov x2, #13
cmp x0, x2
b.eq Lmatch763x13
brk #0
Lmatch763x11:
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
adrp x0, Lstatic5@PAGE
add x0, x0, Lstatic5@PAGEOFF
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn751
Lmatch763x12:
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
adrp x0, Lstatic6@PAGE
add x0, x0, Lstatic6@PAGEOFF
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn751
Lmatch763x13:
mov x2, x27
ldr x0, [x2, #8]
mov x26, x0
ldr x0, [x2, #16]
mov x22, x0
mov x0, x27
mov x27, xzr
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
mov x0, x26
ldrh w0, [x0, #4]
mov x2, #7
cmp x0, x2
b.eq Lmatch778x7
mov x2, #8
cmp x0, x2
b.eq Lmatch778x8
mov x2, #9
cmp x0, x2
b.eq Lmatch778x9
mov x2, #10
cmp x0, x2
b.eq Lmatch778x10
brk #0
Lmatch778x7:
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
movz x0, #200
mov x23, x0
movz x0, #0
mov x24, x0
movz x0, #0
mov x25, x0
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #8]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #8]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #40
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport780
b Lunwind751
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
mov w4, #1280
strh w4, [x0, #6]
mov x2, x23
str x2, [x0, #8]
mov x2, x22
str x2, [x0, #16]
mov x2, x24
str x2, [x0, #24]
mov x2, x25
str x2, [x0, #32]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn751
Lmatch778x8:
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
movz x0, #200
mov x23, x0
movz x0, #65535
movk x0, #65535, lsl #16
movk x0, #65535, lsl #32
movk x0, #65535, lsl #48
mov x24, x0
movz x0, #0
mov x25, x0
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #8]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #8]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #40
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport785
b Lunwind751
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
mov w4, #1280
strh w4, [x0, #6]
mov x2, x23
str x2, [x0, #8]
mov x2, x22
str x2, [x0, #16]
mov x2, x24
str x2, [x0, #24]
mov x2, x25
str x2, [x0, #32]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn751
Lmatch778x9:
mov x2, x26
ldr x0, [x2, #8]
mov x23, x0
ldr x0, [x2, #16]
mov x24, x0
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
movz x0, #200
mov x25, x0
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #8]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #8]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #40
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport792
b Lunwind751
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
mov w4, #1280
strh w4, [x0, #6]
mov x2, x25
str x2, [x0, #8]
mov x2, x22
str x2, [x0, #16]
mov x2, x23
str x2, [x0, #24]
mov x2, x24
str x2, [x0, #32]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn751
Lmatch778x10:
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
movz x0, #404
mov x23, x0
movz x0, #0
mov x24, x0
movz x0, #0
mov x25, x0
adrp x3, _fen_managed_heap@PAGE
add x3, x3, _fen_managed_heap@PAGEOFF
ldr x0, [x3, #8]
cbz x0, 1f
ldr x4, [x0, #0]
str x4, [x3, #8]
b 2f
1:
ldr x0, [x3, #32]
ldr x4, [x3, #40]
add x5, x0, #40
cmp x5, x4
b.ls 4f
mov x1, #3
bl Lreport797
b Lunwind751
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
mov w4, #1280
strh w4, [x0, #6]
mov x2, x23
str x2, [x0, #8]
mov x2, x22
str x2, [x0, #16]
mov x2, x24
str x2, [x0, #24]
mov x2, x25
str x2, [x0, #32]
str x0, [x19, #0]
ldr x0, [x19, #0]
str xzr, [x19, #0]
mov x1, #0
b Lreturn751
Lelse761:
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
adrp x0, Lstatic6@PAGE
add x0, x0, Lstatic6@PAGEOFF
mov x26, x0
mov x0, x26
mov x26, xzr
mov x1, #0
b Lreturn751
Lreturn751:
sub sp, x29, #80
ldp x27, x28, [sp], #16
ldp x25, x26, [sp], #16
ldp x23, x24, [sp], #16
ldp x21, x22, [sp], #16
ldp x19, x20, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind751:
stp x0, x1, [sp, #-16]!
mov x0, x19
mov x1, #1
bl _fen_drop_frame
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
_fenrir_entry:
Lfn807:
stp x29, x30, [sp, #-16]!
mov x29, sp
stp x21, x22, [sp, #-16]!
mov x21, x0
mov x0, x21
mov x1, #0
b Lreturn807
Lreturn807:
sub sp, x29, #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
Lunwind807:
sub sp, x29, #16
ldp x21, x22, [sp], #16
ldp x29, x30, [sp], #16
ret
.p2align 2
Lreport30:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition30@PAGE
add x0, x0, Lposition30@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition30:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 56
.byte 58
.byte 51
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport70:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition70@PAGE
add x0, x0, Lposition70@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition70:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 52
.byte 58
.byte 49
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport80:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition80@PAGE
add x0, x0, Lposition80@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition80:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 53
.byte 58
.byte 52
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport86:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition86@PAGE
add x0, x0, Lposition86@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition86:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 54
.byte 58
.byte 50
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport90:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition90@PAGE
add x0, x0, Lposition90@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition90:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 54
.byte 58
.byte 52
.byte 49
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
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 57
.byte 58
.byte 51
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport146:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition146@PAGE
add x0, x0, Lposition146@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition146:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 50
.byte 52
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport163:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition163@PAGE
add x0, x0, Lposition163@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition163:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 50
.byte 53
.byte 58
.byte 53
.byte 57
.byte 10
.byte 0
.p2align 2
Lreport189:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition189@PAGE
add x0, x0, Lposition189@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition189:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 50
.byte 57
.byte 58
.byte 49
.byte 56
.byte 10
.byte 0
.p2align 2
Lreport197:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition197@PAGE
add x0, x0, Lposition197@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition197:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 50
.byte 57
.byte 58
.byte 53
.byte 55
.byte 10
.byte 0
.p2align 2
Lreport250:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition250@PAGE
add x0, x0, Lposition250@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition250:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 51
.byte 53
.byte 58
.byte 51
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport252:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition252@PAGE
add x0, x0, Lposition252@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition252:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 51
.byte 53
.byte 58
.byte 52
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport280:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition280@PAGE
add x0, x0, Lposition280@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition280:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 51
.byte 57
.byte 58
.byte 49
.byte 52
.byte 10
.byte 0
.p2align 2
Lreport288:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition288@PAGE
add x0, x0, Lposition288@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition288:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 51
.byte 57
.byte 58
.byte 54
.byte 49
.byte 10
.byte 0
.p2align 2
Lreport331:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition331@PAGE
add x0, x0, Lposition331@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition331:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 52
.byte 55
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport345:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition345@PAGE
add x0, x0, Lposition345@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition345:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 52
.byte 56
.byte 58
.byte 52
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport367:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition367@PAGE
add x0, x0, Lposition367@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition367:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 53
.byte 50
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport389:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition389@PAGE
add x0, x0, Lposition389@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition389:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 53
.byte 51
.byte 58
.byte 54
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport424:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition424@PAGE
add x0, x0, Lposition424@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition424:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 53
.byte 57
.byte 58
.byte 49
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport430:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition430@PAGE
add x0, x0, Lposition430@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition430:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 53
.byte 57
.byte 58
.byte 53
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport456:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition456@PAGE
add x0, x0, Lposition456@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition456:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 51
.byte 58
.byte 49
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport458:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition458@PAGE
add x0, x0, Lposition458@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition458:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 51
.byte 58
.byte 51
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport465:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition465@PAGE
add x0, x0, Lposition465@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition465:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 51
.byte 58
.byte 54
.byte 53
.byte 10
.byte 0
.p2align 2
Lreport490:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition490@PAGE
add x0, x0, Lposition490@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition490:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 55
.byte 58
.byte 49
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport498:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition498@PAGE
add x0, x0, Lposition498@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition498:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 54
.byte 55
.byte 58
.byte 53
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport550:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition550@PAGE
add x0, x0, Lposition550@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition550:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 55
.byte 51
.byte 58
.byte 53
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport588:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition588@PAGE
add x0, x0, Lposition588@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition588:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 55
.byte 56
.byte 58
.byte 50
.byte 51
.byte 10
.byte 0
.p2align 2
Lreport594:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition594@PAGE
add x0, x0, Lposition594@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition594:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 55
.byte 56
.byte 58
.byte 53
.byte 56
.byte 10
.byte 0
.p2align 2
Lreport611:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition611@PAGE
add x0, x0, Lposition611@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition611:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 56
.byte 49
.byte 58
.byte 50
.byte 50
.byte 10
.byte 0
.p2align 2
Lreport655:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition655@PAGE
add x0, x0, Lposition655@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition655:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 56
.byte 55
.byte 58
.byte 51
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport680:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition680@PAGE
add x0, x0, Lposition680@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition680:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 57
.byte 48
.byte 58
.byte 51
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport740:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition740@PAGE
add x0, x0, Lposition740@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition740:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 114
.byte 111
.byte 117
.byte 116
.byte 101
.byte 114
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 48
.byte 48
.byte 58
.byte 50
.byte 54
.byte 10
.byte 0
.p2align 2
Lreport780:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition780@PAGE
add x0, x0, Lposition780@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition780:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 115
.byte 101
.byte 114
.byte 118
.byte 105
.byte 99
.byte 101
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 57
.byte 58
.byte 49
.byte 56
.byte 10
.byte 0
.p2align 2
Lreport785:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition785@PAGE
add x0, x0, Lposition785@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition785:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 115
.byte 101
.byte 114
.byte 118
.byte 105
.byte 99
.byte 101
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 48
.byte 58
.byte 50
.byte 48
.byte 10
.byte 0
.p2align 2
Lreport792:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition792@PAGE
add x0, x0, Lposition792@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition792:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 115
.byte 101
.byte 114
.byte 118
.byte 105
.byte 99
.byte 101
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 49
.byte 58
.byte 50
.byte 56
.byte 10
.byte 0
.p2align 2
Lreport797:
stp x1, x30, [sp, #-16]!
adrp x0, Lposition797@PAGE
add x0, x0, Lposition797@PAGEOFF
bl _fen_set_location
ldp x1, x30, [sp], #16
ret
Lposition797:
.byte 116
.byte 114
.byte 97
.byte 112
.byte 32
.byte 97
.byte 116
.byte 58
.byte 32
.byte 115
.byte 101
.byte 114
.byte 118
.byte 105
.byte 99
.byte 101
.byte 46
.byte 102
.byte 101
.byte 110
.byte 58
.byte 49
.byte 50
.byte 58
.byte 50
.byte 49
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
.p2align 3
Lbytes734:
.long 0
.short 0xffff
.byte 0,11
.quad 11
.zero 56
.byte 0x20
.byte 0x48
.byte 0x54
.byte 0x54
.byte 0x50
.byte 0x2f
.byte 0x31
.byte 0x2e
.byte 0x31
.byte 0x0d
.byte 0x0a
.p2align 3
Lbytes715:
.long 0
.short 0xffff
.byte 0,11
.quad 5
.zero 56
.byte 0x47
.byte 0x45
.byte 0x54
.byte 0x20
.byte 0x2f
.p2align 3
Lbytes694:
.long 0
.short 0xffff
.byte 0,11
.quad 10
.zero 56
.byte 0x63
.byte 0x6f
.byte 0x6e
.byte 0x6e
.byte 0x65
.byte 0x63
.byte 0x74
.byte 0x69
.byte 0x6f
.byte 0x6e
.p2align 3
Lbytes675:
.long 0
.short 0xffff
.byte 0,11
.quad 17
.zero 56
.byte 0x74
.byte 0x72
.byte 0x61
.byte 0x6e
.byte 0x73
.byte 0x66
.byte 0x65
.byte 0x72
.byte 0x2d
.byte 0x65
.byte 0x6e
.byte 0x63
.byte 0x6f
.byte 0x64
.byte 0x69
.byte 0x6e
.byte 0x67
.p2align 3
Lbytes668:
.long 0
.short 0xffff
.byte 0,11
.quad 14
.zero 56
.byte 0x63
.byte 0x6f
.byte 0x6e
.byte 0x74
.byte 0x65
.byte 0x6e
.byte 0x74
.byte 0x2d
.byte 0x6c
.byte 0x65
.byte 0x6e
.byte 0x67
.byte 0x74
.byte 0x68
.p2align 3
Lbytes639:
.long 0
.short 0xffff
.byte 0,11
.quad 4
.zero 56
.byte 0x68
.byte 0x6f
.byte 0x73
.byte 0x74
.p2align 3
Lbytes630:
.long 0
.short 0xffff
.byte 0,11
.quad 2
.zero 56
.byte 0x0d
.byte 0x0a
.p2align 3
Lbytes581:
.long 0
.short 0xffff
.byte 0,11
.quad 2
.zero 56
.byte 0x0d
.byte 0x0a
.p2align 3
Lbytes540:
.long 0
.short 0xffff
.byte 0,11
.quad 5
.zero 56
.byte 0x63
.byte 0x6c
.byte 0x6f
.byte 0x73
.byte 0x65
.p2align 3
Lbytes310:
.long 0
.short 0xffff
.byte 0,11
.quad 15
.zero 56
.byte 0x21
.byte 0x23
.byte 0x24
.byte 0x25
.byte 0x26
.byte 0x27
.byte 0x2a
.byte 0x2b
.byte 0x2d
.byte 0x2e
.byte 0x5e
.byte 0x5f
.byte 0x60
.byte 0x7c
.byte 0x7e
.p2align 3
Lbytes240:
.long 0
.short 0xffff
.byte 0,11
.quad 7
.zero 56
.byte 0x2f
.byte 0x69
.byte 0x74
.byte 0x65
.byte 0x6d
.byte 0x73
.byte 0x2f
.p2align 3
Lbytes226:
.long 0
.short 0xffff
.byte 0,11
.quad 7
.zero 56
.byte 0x2f
.byte 0x73
.byte 0x74
.byte 0x61
.byte 0x74
.byte 0x75
.byte 0x73
.p2align 3
Lstatic6:
.long 0
.short 0
.byte 0,9
.quad 431
.quad 1
.quad 0
.quad 0
.text
.p2align 3
Lstatic5:
.long 0
.short 0
.byte 0,9
.quad 400
.quad 1
.quad 0
.quad 0
.text
.p2align 3
Lstatic4:
.long 0
.short 12
.byte 0,8
.zero 16
.text
.p2align 3
Lstatic3:
.long 0
.short 11
.byte 0,8
.zero 16
.text
.p2align 3
Lstatic2:
.long 0
.short 10
.byte 0,8
.zero 16
.text
.p2align 3
Lstatic1:
.long 0
.short 8
.byte 0,8
.zero 16
.text
.p2align 3
Lstatic0:
.long 0
.short 7
.byte 0,8
.zero 16
.text
LscanTable128:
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
LscanTable349:
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 0
.byte 2
.byte 0
.byte 0
.byte 0
.byte 1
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
