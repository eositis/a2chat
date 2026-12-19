#include "a2chat.h"
#include "nic.h"
#include <apple2.h>
#include <stdint.h>

unsigned char mf_present(void);

/* A Disk II controller's slot ROM. Its $C0nX switches move the head,
 * so neither the CoGS ID read nor the W5100 probe may touch that slot. */
int slot_is_disk2(uint8_t s)
{
    const volatile uint8_t *rom;

    if (s < 1 || s > 7) {
        return 1;
    }
    rom = (const uint8_t *)(0xC000 | (s << 8));
    return rom[1] == 0x20 && rom[3] == 0x00 && rom[5] == 0x03 &&
           rom[0xFF] == 0x00;
}

/* Read-only CoGS ID: $C0n5 = $A2, version nonzero, status not $FF.
 * Same test as cogs_probe, without loading the overlay. */
static int cogs_id(uint8_t s)
{
    const volatile uint8_t *reg = (const uint8_t *)(0xC080 | (s << 4));

    return reg[5] == 0xA2 && reg[6] != 0 && reg[1] != 0xFF;
}

uint8_t slot_megaflash(void)
{
    unsigned char rom;

    /* Same machine test as clock_init. $FBC0 == $E0 is a IIe, where
     * $C0C0 belongs to whatever card is in slot 4, not MegaFlash. */
    if (*(volatile unsigned char *)0xFBB3 != 6 ||
        *(volatile unsigned char *)0xFBC0 == 0xE0) {
        return 0;
    }
    rom = *(volatile unsigned char *)0xFBBF;
    if (rom != 4 && rom != 5) {
        return 0;
    }
    if (!mf_present()) {
        return 0;
    }
    return 4;
}

#ifndef A2CHAT_HOST
/* Runs once, from nic_bringup before it loads the driver overlay, so it
   can sit in CFGINIT (the NIC hole) like the config parser. It has no
   string literals. */
#pragma code-name (push, "CFGINIT")
#endif
uint8_t slot_find_cogs(uint8_t configured)
{
    uint8_t s;
    uint8_t mf;

    /* MegaFlash owns $C0C0 in slot 4. Do not ID-read that slot. */
    mf = slot_megaflash();
    if (configured >= 1 && configured <= 7) {
        if (configured != mf && !slot_is_disk2(configured) &&
            cogs_id(configured)) {
            return configured;
        }
        return 0;
    }
    for (s = 7; s >= 1; s--) {
        if (s == mf || slot_is_disk2(s)) {
            continue;
        }
        if (cogs_id(s)) {
            return s;
        }
    }
    return 0;
}
#ifndef A2CHAT_HOST
#pragma code-name (pop)
#endif

uint8_t slot_prefer_uther(void)
{
    unsigned ost = get_ostype();

    /* IIc MegaFlash and a IIgs Uthernet II are both usually slot 4.
     * An enhanced IIe still tries slot 3 first. */
    if (ost == APPLE_IIGS || (ost >= APPLE_IIC && ost < APPLE_IIGS)) {
        return 4;
    }
    return 3;
}
