        .globl ansi_putc
        .globl ansi_init
ANSI_NORMAL     EQU     0
ANSI_ESC        EQU     1
ANSI_CSI        EQU     2

TTY_OUT         EQU     $90000c
TTY_BUSY        EQU     $90000e    
TTY_CURX        EQU     $900002
TTY_CURY        EQU     $900004
TTY_CURVIS      EQU     $900006
TTY_SCUP        EQU     $900008
TTY_SCDN        EQU     $90000a
TTY_CEOL        EQU     $900010
TTY_CLS         EQU     $900012
TTY_CEOS        EQU     $900014
TTY_DL          EQU     $900016
TTY_IL          EQU     $900018
TTY_EN          EQU     $90001a
TTY_SEN         EQU     $90001c

UB_TX           EQU     $800008
UB_TX_R         EQU     $80000a
UB_RX           EQU     $80000c
UB_RX_A         EQU     $80000e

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
        cmpi.b  #$5b,d4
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
        cmpi.b  #$30,d4
        blo     a_c_ndigit
        cmpi.b  #$39,d4
        bhi     a_c_ndigit

* Value = value*10 + digit
        moveq   #0,d2
        move.b  d4,d2
        subi.w  #$30,d2

        move.w  ansi_value,d1
        mulu.w  #10,d1
        add.w   d2,d1

        cmpi.w  #999,d1
        bls     ansi_digit_ok
        move.w  #999,d1
ansi_digit_ok:
        move.w  d1,ansi_value
        move.w  d1,dbg_val
        move.b  #1,ansi_have_digit
        bra     ansi_done
a_c_ndigit:
* Separator?
        cmpi.b  #$3b,d4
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
        move.w  ansi_value,dbg_p1
        move.b  ansi_index,dbg_index
        bset    #0,ansi_flags
        bra     a_s_done
a_s_p2:
        move.w  ansi_value,ansi_p2
        move.w  ansi_value,dbg_p2
        move.b  ansi_index,dbg_index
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

        cmpi.b  #'K',d3
        beq     ae_line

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
        jsr     dbg_print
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


ae_line:
        moveq   #0,d0
        btst    #0,ansi_flags
        beq     ae_eol
        move.w  ansi_p1,d0
ae_eol:
        cmpi.w  #2,d0
        bhi     ael_done
        jsr     term_ceol
ael_done:
        rts 

ansi_done:
        movem.l (sp)+,d1-d4/a0
        rts

term_putchar:
        move.b  TTY_BUSY,d0
        tst.b   d0
        bne.s   term_putchar
        move.b  d1,TTY_OUT
        rts

term_goto:
        move.w  d0,debug_row
        move.w  d1,debug_col
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   term_goto
        subi.b  #1,d0
        subi.b  #1,d1
        move.b  #0,TTY_SEN
        jsr     twait
        move.b  d0,TTY_CURY
        jsr     twait
        move.b  d1,TTY_CURX
        jsr     twait
        move.b  #1,TTY_SEN
        rts

twait:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   twait
        rts
tc_up:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   tc_up
        move.b  TTY_CURY,d0
        tst.b   d0
        beq     .curup_done
        subi.b  #1,d0
        move.b  d0,TTY_CURY
.curup_done:
        rts
 
tc_down:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   tc_down
        move.b  TTY_CURY,d0
        cmpi.b  #29,d0
        beq     .curdown_done
        addi.b  #1,d0
        move.b  d0,TTY_CURY
.curdown_done:
        rts

tc_left:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   tc_left
        move.b  TTY_CURX,d0
        tst.b   d0
        beq     .curleft_done
        subi.b  #1,d0
        move.b  d0,TTY_CURX
.curleft_done:
        rts
 
tc_right:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   tc_right
        move.b  TTY_CURX,d0
        cmpi.b  #79,d0
        beq     .curright_done
        addi.b  #1,d0
        move.b  d0,TTY_CURX
.curright_done:
        rts

term_clear:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   term_clear
        move.b  #1,TTY_CLS 
        rts 

term_ceol:
        move.b  TTY_BUSY,d3
        tst.b   d3
        bne.s   term_clear
        move.b  #1,TTY_CEOL
        rts

dbg_print:
        movem.l  d0-d1,-(SP)
        
        move.b  dbg_p1+1,d1
        jsr ub_out
        
        move.b  dbg_p2+1,d1
        jsr ub_out
       
        move.b  dbg_index,d1
        jsr ub_out
        
        move.b  dbg_val+1,d1
        jsr ub_out
 
        move.b  #$ff,d1
        jsr ub_out

        movem.l (SP)+,d0-d1
        rts

ub_out:
        move.b  UB_TX_R,d0
        tst.b   d0
        beq.s   ub_out
        move.b  d1,UB_TX
        rts

        .bss
ansi_state: ds.b    1
ansi_index: ds.b    1
ansi_flags: ds.b    1
ansi_have_digit:
            ds.b    1
dbg_index:  ds.b    1
.even
ansi_value: ds.w    1
ansi_p1:    ds.w    1
ansi_p2:    ds.w    1
debug_row:  ds.w    1
debug_col:  ds.w    1
dbg_p1:     ds.w    1
dbg_p2:     ds.w    1
dbg_val:    ds.w    1
.even 
