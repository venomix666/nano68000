        .globl ansi_putc
ansi_putc:
        move.b  $90000e,d0
        tst.b   d0
        bne.s   ansi_putc
        move.b  d1,$90000c
        rts
    
