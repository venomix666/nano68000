*****************************************************************
*                                                               *
*               CP/M-68K BIOS                                   *
*       Basic Input/Output Subsystem                            *
*            For nano68000                                      *
*                                                               *
*****************************************************************

        .globl  _init           * BIOS initialization entry point
        .globl  _ccp            * CCP entry point
        .globl  ansi_putc
        .globl  ansi_init

UA_TX       EQU     $800000   
UA_TX_R     EQU     $800002
UA_RX       EQU     $800004
UA_RX_A     EQU     $800006

ROM_OVL     EQU     $800010

KB_A        EQU     $800020
KB_D        EQU     $800022
KB_ARW      EQU     $800036
SD_A        EQU     $810000
SD_BUSY     EQU     $810004
SD_R        EQU     $810005
SD_W        EQU     $810006
SD_DATA     EQU     $810200

_init:  move.b  #0,ROM_OVL      * Disable ROM overlay
        move.b  #2,KB_ARW       * Configure arrow keys
        move.l  #traphndl,$8c   * Set up trap #3 handler
        move.l  #welcome,a0     * Display welcome message
weloop: move.b  (a0)+,d1
        cmpi.b  #$24,d1         * Compare against '$'
        beq     wedone
        jsr     conout
        bra     weloop
        jsr     ansi_init
wedone: clr.l   d0              * Log on disk A:, user 0
        rts

traphndl:
        cmpi    #nfuncs,d0
        bcc     trapng
        lsl     #2,d0           * Multiply bios function by 4
        movea.l 6(pc,d0),a0     * Get handler address
        jsr     (a0)            * Call handler
trapng:
        rte

biosbase:
        .dc.l  _init    *  0 - Initialization
        .dc.l  wboot    *  1 - Warm boot
        .dc.l  constat  *  2 - Console status
        .dc.l  conin    *  3 - Read console character
        .dc.l  conout   *  4 - Write console character
        .dc.l  lstout   *  5 - List character output
        .dc.l  pun      *  6 - Auxiliary output
        .dc.l  rdr      *  7 - Auxiliary input
        .dc.l  home     *  8 - Home
        .dc.l  seldsk   *  9 - Select disk drive
        .dc.l  settrk   * 10 - Select track number
        .dc.l  setsec   * 11 - Select sector number
        .dc.l  setdma   * 12 - Set DMA address
        .dc.l  read     * 13 - Read sector
        .dc.l  write    * 14 - Write sector
        .dc.l  listst   * 15 - Return list status
        .dc.l  sectran  * 16 - Sector translate
        .dc.l  home     * 17 - N/A
        .dc.l  getseg   * 18 - Get address of memory region table
        .dc.l  getiob   * 19 - Get I/O byte
        .dc.l  setiob   * 20 - Set I/O byte
        .dc.l  flush    * 21 - Flush buffers
        .dc.l  setexc   * 22 - Set exception handle address

        nfuncs=(*-biosbase)/4

wboot:  jmp     _ccp

constat: 
        move.b  UA_RX_A,d0      * Check UART
        tst.b   d0
        beq.s   .check_kb
.k_avail:
        move.b #$ff,d0
        rts
.check_kb:
        move.b  KB_A,d0      * Check keyboard       
        tst.b   d0
        bne.s   .k_avail
        rts

conin:  bsr     constat         * See if key pressed
        tst     d0
        beq.s   conin           * Wait until key pressed
        move.b  UA_RX_A,d0      * Check UART
        tst.b   d0
        beq.s   .read_kb
        move.b  UA_RX,d0        * Read UART
        bra.s   .check_bs
.read_kb:
        move.b  KB_D,d0         * Read keyboard
.check_bs 
        cmpi.b  #$7f,d0         * Change del to bs if needed
        bne.s   .done
        moveq   #$08,d0
.done: 
        rts



conout:
* Output to UART 
        move.b  UA_TX_R,d0
        tst.b   d0
        beq.s   conout
        move.b  d1,UA_TX
* Output to display
        jsr     ansi_putc
        rts

lstout: rts

pun:    rts

rdr:    rts

listst: move.b  #$ff,d0 * Device not ready
        rts

home:   rts

* Selects a drive, drive no in d1
* Returns address of the DPH in d0
seldsk: cmp.b  #MAX_DRIVE, d1           * Disk 0-3
        bhi.s  nodisk           * Return if invalid disk
        move.w d1, bdisk        * Set bdisk
        move.l #dph0,d0         * Point d0 at dph0 if OK
        mulu   #26,d1           * Calculate dph offset (26 = dph size)
        add.l  d1,d0            * Add dph offset, in case other disk
nodisk: rts

* Set track, track no in d1
settrk: move.w d1, btrack 
        rts

* Set sector, sector no in d1
setsec: move.w d1, bsector
        rts

* Set DMA, dma address in d1
setdma: move.l d1, bdma
        rts

sectran: move.w d1,d0           * No sector translation, just 1-to-1 mapping
        rts

* Calculate the drive base LBA and place it in d2
get_drive_base_lba:
        move.l  #drv_lba_tab, a0
        move.w  bdisk, d2
        ext.l   d2
        lsl.l   #2, d2
        move.l  (a0,d2.l), d2
        rts 

* Set SD-card LBA based on sector and track
sdaddr: 
        jsr get_drive_base_lba
        moveq   #0, d0
        move.w  btrack, d0
        lsl.l   #8, d0          * 256 sectors per track
        moveq   #0, d1
        move.w  bsector, d1
        add.l   d1, d0          * d0 now contains the 128 byte sector
        lsr.l   #2, d0          * div by 4 to get SD-card 512 byte sector
        add.l   d2, d0          * Add disk base address
        jsr     sdwait 
        move.l  d0, SD_A        * Set SD-card address    
    
        rts 
    
* Wait until SD-card is not busy    
sdwait:
        move.b SD_BUSY, d1
        tst.b d1
        bne sdwait
        rts
        
* Read 128 bytes from SD-card to DMA
* Returns 0 in d0.w on success or 1 on failure
read:
        movem.l d1-d2/a0-a1, -(sp) * Save registers
        jsr     sdaddr          * Set LBA
        jsr     sdwait          * Wait until SD-card is not busy
        move.b  #1,SD_R         * Initiate read
        jsr     sdwait          * Wait until the read is finished
        move.l  bdma, a0        * dma in a0
        move.l  #SD_DATA, a1    * SD card buffer base address
        moveq   #0, d0
        move.w  bsector, d0 
        and.w   #$03, d0        * Get lowest two bits of sector
        lsl.l   #7, d0          * Multiply by 128 for offset
        add.l   d0, a1          * Buffer start pos in a1
        moveq   #64-1, d0
.loop:
        move.w  (a1)+,(a0)+
        dbf     d0, .loop

        moveq   #0, d0 
        movem.l (sp)+, d1-d2/a0-a1
        rts

* Write 128 bytes from DMA to SD-card
write:
        movem.l d1-d2/a0-a1, -(sp) * Save registers
        jsr     sdaddr
        jsr     sdwait
        move.b  #1,SD_R
        jsr sdwait
        move.l  bdma, a0
        move.l  #SD_DATA, a1
        moveq   #0, d0
        move.w  bsector, d0
        and.w   #$03, d0
        lsl.l   #7, d0
        add.l   d0, a1
        moveq   #64-1, d0
.loopw:
        move.w  (a0)+,(a1)+
        dbf     d0, .loopw

        jsr sdwait
        move.b  #1, SD_W
        jsr sdwait
        
        moveq   #0, d0
        movem.l (sp)+, d1-d2/a0-a1 
        rts

flush:  clr.l   d0              * Return successful
        rts

getseg: move.l  #memrgn,d0
        rts

getiob: rts

setiob: rts

setexc: andi.l  #$ff,d1         * Do only for exceptions 0 - 255
        lsl     #2,d1           * Multiply exception number by 4
        movea.l d1,a0
        move.l  (a0),d0         * Return old vector value
        move.l  d2,(a0)         * Insert new vector
noset:  rts



        .data
.even
* Welcome text

welcome: .dc.b  13,10,'CP/M-68K for the nano68000',13,10,'$'

* Memory region definition
.even
memrgn: .dc.w   1       * 1 memory region
        .dc.l   $000400 * Start
        .dc.l   $700000 * Length/size

* Disk parameter header

dph0:   .dc.l   0       * No translation table used
        .dc.w   0       * Three scratchpad words
        .dc.w   0
        .dc.w   0
        .dc.l   dirbuf  * Pointer to directory buffer
        .dc.l   dpb     * Pointer to disk parameter block
        .dc.l   0       * Check vector not used
        .dc.l   alv0    * Pointer to allocation vector

dph1:   .dc.l   0       * No translation table used
        .dc.w   0       * Three scratchpad words
        .dc.w   0
        .dc.w   0
        .dc.l   dirbuf  * Pointer to directory buffer
        .dc.l   dpb     * Pointer to disk parameter block
        .dc.l   0       * Check vector not used
        .dc.l   alv1    * Pointer to allocation vector

dph2:   .dc.l   0       * No translation table used
        .dc.w   0       * Three scratchpad words
        .dc.w   0
        .dc.w   0
        .dc.l   dirbuf  * Pointer to directory buffer
        .dc.l   dpb     * Pointer to disk parameter block
        .dc.l   0       * Check vector not used
        .dc.l   alv2    * Pointer to allocation vector

dph3:   .dc.l   0       * No translation table used
        .dc.w   0       * Three scratchpad words
        .dc.w   0
        .dc.w   0
        .dc.l   dirbuf  * Pointer to directory buffer
        .dc.l   dpb     * Pointer to disk parameter block
        .dc.l   0       * Check vector not used
        .dc.l   alv3    * Pointer to allocation vector

* Disk parameter block

dpb:    .dc.w   256     * Sectors per track
        .dc.b   4       * Block shift (in relation to block size)
        .dc.b   15      * Block mask (in relation to block size)
        .dc.b   0       * Extent mask
        .dc.b   0       * Dummy fill
        .dc.w   8191    * Disk size
        .dc.w   4095    * Directory entries
        .dc.w   0       * Reserved
        .dc.w   0       * Check vector not used for unremovable RAM disk
        .dc.w   1       * Track offset
.even
* SD card drive offsets
drv_lba_tab:
        .dc.l   $00210000
        .dc.l   $00218000
        .dc.l   $00220000
        .dc.l   $00228000
MAX_DRIVE EQU 3

* Current drive poisition

btrack: .dc.w   0       * Current track
bsector: .dc.w  0       * Current sector
bdma:   .dc.l   0       * Current DMA address
bdisk:  .dc.w   0     * Current active disk

        .bss
.even
dirbuf: .ds.b   128     * Directory buffer
alv0:   .ds.b   1024    * Allocation vector = (disk size / 8) + 1
alv1:   .ds.b   1024    * Allocation vector = (disk size / 8) + 1
alv2:   .ds.b   1024    * Allocation vector = (disk size / 8) + 1
alv3:   .ds.b   1024    * Allocation vector = (disk size / 8) + 1

        .end
