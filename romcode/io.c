#include "io.h"

#define UART_TX_DATA (*(volatile uint8_t *)0x800000)
#define UART_TX_READY (*(volatile uint8_t *)0x800002)
#define UART_RX_DATA (*(volatile uint8_t *)0x800004)
#define UART_RX_AVAIL (*(volatile uint8_t *)0x800006)

#define KB_KEY_AVAIL (*(volatile uint8_t *)0x800020)
#define KB_KEY_DATA (*(volatile uint8_t *)0x800022)

#define VID_BUSY (*(volatile uint8_t *)0x90000e)
#define VID_OUT (*(volatile uint8_t *)0x90000c)

void uart_putc(char c)
{
    while(UART_TX_READY == 0U);
    UART_TX_DATA = (uint8_t)c;
}

void vid_putc(char c)
{
    while(VID_BUSY);
    VID_OUT = (uint8_t)c;
}

void io_putc(char c)
{
    uart_putc(c);
    vid_putc(c);
}

void io_puts(const char *s)
{
    while (*s) {
        io_putc(*s++);
    }
}

uint8_t uart_avail(void)
{
    return UART_RX_AVAIL;
}

uint8_t kb_avail(void)
{
    return KB_KEY_AVAIL;
}
// Blocking getc
uint8_t io_getc(void)
{
    while(1) {
        if(uart_avail()) return UART_RX_DATA;
        if(kb_avail()) return KB_KEY_DATA;
    }
}

void io_puthex_nibble(uint8_t nib)
{
    nib &= 0x0fU;
    if (nib < 10U) {
        io_putc((char)('0' + nib));
    } else {
        io_putc((char)('a' + (nib - 10U)));
    }
}

void io_puthex8(uint8_t val)
{
    io_puthex_nibble(val >> 4);
    io_puthex_nibble(val & 0x0f);
}

void io_puthex16(uint16_t val)
{
    for (int shift = 12; shift >= 0; shift -= 4) {
        io_puthex_nibble((uint8_t)(val >> shift));
    }
}

void io_puthex32(uint32_t val)
{
    io_puthex16((uint16_t)(val >> 16));
    io_puthex16((uint16_t)(val & 0xffffU));
}
