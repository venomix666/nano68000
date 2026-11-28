#include <stdint.h>

extern int sd_read_block(uint32_t block); /* Returns 0 on success, non-zero on error */
//extern void mon_printf(const char *fmt, ...); /* Or your existing monitor print function */

#define CPM_SD_START_BLOCK   0x00200000u
#define SD_BUF_BASE          0x00810200u
#define SD_BUF_WORDS         256u          /* 512 bytes = 256 16-bit words */
#define CPM_HDR_MAGIC        0x601Au
#define CPM_HDR_BYTES        28u           /* Header ends at byte offset 28 (0x1C) */
#define CPM_LOAD_BASE        0x007F0000u

static uint16_t rd16_be(const uint8_t *p)
{
    return (uint16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

static uint32_t rd32_be(const uint8_t *p)
{
    return ((uint32_t)p[0] << 24) |
           ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8)  |
           (uint32_t)p[3];
}

/* Copy 512 bytes from the 16-bit dual-port SD buffer into byte-addressable RAM.
 * Using volatile 16-bit reads avoids unaligned byte-lane issues on the 68000 bus. */
static void copy_sd_sector_to_ram(uint8_t *dst)
{
    const volatile uint16_t *src = (const volatile uint16_t *)SD_BUF_BASE;
    uint32_t i;

    for (i = 0; i < SD_BUF_WORDS; i++) {
        uint16_t w = src[i];
        dst[0] = (uint8_t)(w >> 8);
        dst[1] = (uint8_t)(w & 0xFFu);
        dst += 2;
    }
}
/*
static void jump_to_entry(uint32_t entry_addr)
{
    typedef void (*entry_fn_t)(void);
    entry_fn_t entry = (entry_fn_t)entry_addr;
    entry();
}
*/
int boot_cpm68k(void)
{
    uint8_t sector_buf[512];
    uint32_t cur_block = CPM_SD_START_BLOCK;
    uint32_t file_pos = 0;
    uint32_t text_len;
    uint32_t data_len;
    uint32_t bss_len;
    uint32_t payload_total;
    uint8_t *ram_ptr;
    uint32_t i;

    if (sd_read_block(cur_block++) != 0) {
        //imon_printf("CPM boot: failed reading header block\r\n");
        return -1;
    }
    copy_sd_sector_to_ram(sector_buf);

    if (rd16_be(&sector_buf[0]) != CPM_HDR_MAGIC) {
        //mon_printf("CPM boot: bad magic 0x%04x\r\n", rd16_be(&sector_buf[0]));
        return -2;
    }

    text_len = rd32_be(&sector_buf[2]);
    data_len = rd32_be(&sector_buf[6]);
    bss_len  = rd32_be(&sector_buf[10]);

    /* Payload in file starts at offset 28: text followed immediately by data */
    payload_total = text_len + data_len;
    ram_ptr = (uint8_t *)CPM_LOAD_BASE;

    /* Consume the remaining (512 - 28) = 484 bytes already in sector_buf */
    {
        uint32_t avail = 512u - CPM_HDR_BYTES;
        uint32_t take = (payload_total < avail) ? payload_total : avail;

        for (i = 0; i < take; i++) {
            *ram_ptr++ = sector_buf[CPM_HDR_BYTES + i];
        }
        file_pos = take;
    }

    /* Stream subsequent 512-byte SD blocks until all text + data bytes are copied */
    while (file_pos < payload_total) {
        uint32_t rem = payload_total - file_pos;
        uint32_t take = (rem < 512u) ? rem : 512u;

        if (sd_read_block(cur_block++) != 0) {
            /*mon_printf("CPM boot: SD read error at block 0x%08lx\r\n",
                       (unsigned long)(cur_block - 1u));*/
            return -3;
        }
        copy_sd_sector_to_ram(sector_buf);

        for (i = 0; i < take; i++) {
            *ram_ptr++ = sector_buf[i];
        }
        file_pos += take;
    }

    /* Zero BSS starting right after text + data */
    for (i = 0; i < bss_len; i++) {
        *ram_ptr++ = 0u;
    }

    /*mon_printf("CPM boot: text=0x%lx data=0x%lx bss=0x%lx -> 0x%08lx\r\n",
               (unsigned long)text_len,
               (unsigned long)data_len,
               (unsigned long)bss_len,
               (unsigned long)CPM_LOAD_BASE);
    */
    //Skip boot for now, just read image
    //jump_to_entry(CPM_LOAD_BASE);
    return 0;
}
