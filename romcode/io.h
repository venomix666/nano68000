#ifndef IO_H
#define IO_H

#include <stdint.h>

void io_putc(char c);
void io_puts(const char *s);
uint8_t uart_avail(void);
uint8_t kb_avail(void);
uint8_t io_getc(void);
void io_puthex_nibble(uint8_t nib);
void io_puthex8(uint8_t val);
void io_puthex16(uint16_t val);
void io_puthex32(uint32_t val);

#endif /* IO_H */
