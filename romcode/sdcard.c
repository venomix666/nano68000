#include <stdint.h>

#define SD_BLOCK_ADDR  (*(volatile uint32_t *)0x00810000)
#define SD_BUSY        (*(volatile uint8_t *)0x00810004)
#define SD_READ_START  (*(volatile uint8_t *)0x00810005)

int sd_read_block(uint32_t block) {
    // Set block address
    SD_BLOCK_ADDR = block;

    // Wait until SD-card not busy
    while(SD_BUSY);

    // Perform read
    SD_READ_START = (uint8_t)1;

    // Wait until SD-card not busy
    while(SD_BUSY);

    return 0;
}
