        .globl ansi_putc
        .globl ansi_init
ANSI_NORMAL     EQU     0
ANSI_ESC        EQU     1
ANSI_CSI        EQU     2

ansi_init:
        clr.b   ansi_state
        clr.b   ansi_index
        clr.b   ansi_flags
        clr.b   ansi_have_digit
        clr.w   ansi_p1
        clr.w   ansi_p2
        clr.w   ansi_value
        rts

ansi_putc:
        movem.l d1-d4/a0,-(sp)
        move.b  d1,d4
        move.b  ansi_state,d1
        cmpi.b  #ANSI_NORMAL,d1
        beq     ansi_normal
        cmpi.b  #ANSI_ESC,d1
        beq     ansi_escape
        bra     ansi_csi
ansi_normal:
        cmpi.b  #$1b,d4
        beq     a_s_escape
        move.b  d4,d1
        jsr     term_putchar
        bra     ansi_done

a_s_escape:
        move.b  #ANSI_ESC,ansi_state
        bra     ansi_done
ansi_escape:
        cmpi.b  #'[',d4
        beq     a_s_csi
* Ignore unsupported stuff
        move.b  #ANSI_NORMAL,ansi_state
        bra     ansi_done

a_s_csi:
        move.b  #ANSI_CSI,ansi_state
        clr.b   ansi_flags
        clr.b   ansi_index
        clr.w   ansi_p1
        clr.w   ansi_p2
        clr.w   ansi_value
        bra     ansi_done

ansi_csi:
        cmpi.b  #'0',d4
        blo     a_c_ndigit
        cmpi.b  #'9',d4
        bhi     a_c_ndigit

* Value = value*10 + digit
        moveq   #0,d2
        move.b  d4,d2
        subi.w  #'0',d2

        move.w  ansi_value,d1
        mulu.w  #10,d1
        add.w   d2,d1

        cmpi.w  #999,d1
        bls     ansi_digit_ok
        move.w  #999,d1
ansi_digit_ok:
        move.w  d1,ansi_value
        move.b  #1,ansi_have_digit
        bra     ansi_done
a_c_ndigit:
* Separator?
        cmpi.b  #';',d4
        beq     ansi_separator
        
* Final command byte?
        cmpi.b  #$40,d4
        blo     ansi_abort
        cmpi.b  #$7e,d4
        bhi     ansi_abort

* Save parameter?
        move.b  d4,d3
        tst.b   ansi_have_digit
        beq     ansi_execute
        bsr     a_s_par

ansi_execute:
        bsr     ansi_dispatch
        move.b  #ANSI_NORMAL,ansi_state
        bra     ansi_done

ansi_separator:
        tst.b   ansi_index
        bne     ansi_abort
        
        bsr     a_s_par
        move.b  #1, ansi_index
        bra     ansi_done

ansi_abort:
        move.b  #ANSI_NORMAL,ansi_state
        bra     ansi_done

a_s_par:
        tst.b   ansi_index
        bne     a_s_p2
        
        move.w  ansi_value,ansi_p1
        bset    #0,ansi_flags
        bra     a_s_done
a_s_p2:
        move.w  ansi_value,ansi_p2
        bset    #1,ansi_flags

a_s_done:
        clr.w   ansi_value
        clr.b   ansi_have_digit
        rts

ansi_dispatch:
        cmpi.b  #'H',d3
        beq     ansi_cursor_position

        cmpi.b  #'f',d3
        beq     ansi_cursor_position

        cmpi.b  #'A',d3
        beq     ac_up     

        cmpi.b  #'B',d3
        beq     ac_down

        cmpi.b  #'C',d3
        beq     ac_right     

        cmpi.b  #'D',d3
        beq     ac_left

        cmpi.b  #'J',d3
        beq     ae_disp

        rts    

ansi_cursor_position:
        moveq   #1,d0
        btst    #0,ansi_flags
        beq     ap_row_r
        move.w  ansi_p1,d0
        bne     ap_row_r
        moveq   #1,d0

ap_row_r:
        moveq   #1,d1
        btst    #1,ansi_flags
        beq     ap_col_r
        move.w  ansi_p2,d1
        bne     ap_col_r
        moveq   #1,d1

ap_col_r:
        jsr     term_goto
        rts

ac_up:
        bsr     ansi_get_count
        jsr     tc_up
        rts

ac_down:
        bsr     ansi_get_count
        jsr     tc_down
        rts

ac_right:
        bsr     ansi_get_count
        jsr     tc_right
        rts

ac_left:
        bsr     ansi_get_count
        jsr     tc_left
        rts


ansi_get_count:
        moveq   #1,D0
        btst    #0,ansi_flags
        beq     ansi_count_done
        move.w  ansi_p1,D0
        bne     ansi_count_done
        moveq   #1,D0
ansi_count_done:
        rts


ae_disp:
        moveq   #0,d0
        btst    #0,ansi_flags
        beq     ae_call

        move.w  ansi_p1,d0
        
ae_call:
        cmpi.w  #2,d0
        bhi     ae_done
        jsr     term_clear
ae_done:
        rts


ansi_done:
        movem.l (sp)+,d1-d4/a0
        rts

term_putchar:
        move.b  $90000e,d0
        tst.b   d0
        bne.s   term_putchar
        move.b  d1,$90000c
        rts

term_goto:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   term_goto
        subi.b  #1,d0
        subi.b  #1,d1
        move.b  #0,$90001c
        move.b  d0,$900004
        move.b  d1,$900002
        move.b  #1,$90001c
        rts

tc_up:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   tc_up
        move.b  $900004,d0
        tst.b   d0
        beq     .curup_done
        subi.b  #1,d0
        move.b  d0,$900004
.curup_done:
        rts
 
tc_down:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   tc_down
        move.b  $900004,d0
        cmpi.b  #29,d0
        beq     .curdown_done
        addi.b  #1,d0
        move.b  d0,$900004
.curdown_done:
        rts

tc_left:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   tc_left
        move.b  $900002,d0
        tst.b   d0
        beq     .curleft_done
        subi.b  #1,d0
        move.b  d0,$900002
.curleft_done:
        rts
 
tc_right:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   tc_right
        move.b  $900002,d0
        cmpi.b  #79,d0
        beq     .curright_done
        addi.b  #1,d0
        move.b  d0,$900002
.curright_done:
        rts

term_clear:
        move.b  $90000e,d3
        tst.b   d3
        bne.s   term_clear
        move.b  #1,$900012 
        rts 

        .bss
ansi_state: ds.b    1
ansi_index: ds.b    1
ansi_flags: ds.b    1
ansi_have_digit:
            ds.b    1
.even
ansi_value: ds.w    1
ansi_p1:    ds.w    1
ansi_p2:    ds.w    1
.even 
