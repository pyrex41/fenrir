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
    sub sp, sp, #64
    mov x2, #64
.Lprint:
    and x3, x0, #1
    add x3, x3, #48
    sub x2, x2, #1
    strb w3, [sp, x2]
    lsr x0, x0, #1
    cbnz x2, .Lprint
    mov x0, sp
    mov x1, #64
    bl solo5_console_write
    add sp, sp, #64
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
