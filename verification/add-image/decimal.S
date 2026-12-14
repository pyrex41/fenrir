// Solo5 request ABI. Exactly two 64-bit words as 128 ASCII bits, MSB first.
// x1 receives the left operand and x0 the right. No decimal host parsing.
.text
.p2align 2
.globl solo5_app_main
solo5_app_main:
    str x30, [sp, #-16]!
    ldr x2, [x0]
    mov x6, #2
    mov x0, #0
.Lword:
    mov x1, x0
    mov x0, #0
    mov x3, #64
.Lread:
    ldrb w4, [x2]
    sub w4, w4, #48
    cmp w4, #1
    b.hi .Linvalid
    orr x0, x4, x0, lsl #1
    add x2, x2, #1
    subs x3, x3, #1
    b.ne .Lread
    subs x6, x6, #1
    b.ne .Lword
    ldrb w4, [x2]
    cbnz w4, .Linvalid
    bl fenrir_entry
    cbnz x1, .Loverflow
    // Format backwards. Unsigned division also handles abs(INT64_MIN).
    sub sp, sp, #32
    add x5, sp, #32
    mov x4, #10
    mov x6, x0
    cmp x0, #0
    cneg x2, x0, lt
.Ldigit:
    udiv x3, x2, x4
    msub x1, x3, x4, x2
    add x1, x1, #48
    strb w1, [x5, #-1]!
    mov x2, x3
    cbnz x2, .Ldigit
    tbz x6, #63, .Lsend
    mov x1, #45
    strb w1, [x5, #-1]!
.Lsend:
    add x1, sp, #32
    sub x1, x1, x5
    mov x0, x5
    bl solo5_console_write
    add sp, sp, #32
    mov x0, #0
    b .Lexit
.Loverflow:
    adr x0, .Lmessage
    mov x1, #15
    bl solo5_console_write
    adrp x0, fen_trap_location
    ldr x0, [x0, :lo12:fen_trap_location]
    mov x1, #0
.Llength:
    ldrb w2, [x0, x1]
    add x1, x1, #1
    cbnz w2, .Llength
    sub x1, x1, #1
    bl solo5_console_write
.Linvalid:
    mov x0, #1
.Lexit:
    ldr x30, [sp], #16
    ret
.Lmessage:
    .ascii "trap: Overflow\n"

.p2align 2
.globl fen_write
fen_write:
    b solo5_console_write
