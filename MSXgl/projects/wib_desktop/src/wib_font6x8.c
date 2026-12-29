#include "core.h"
#include "font/font_ibm.h"
#include "wib_font6x8.h"

static u8 g_WIB_Font6x8[256 * 8];

void WIB_Font6x8Init(void)
{
	for (u16 code = 0; code < 256; ++code)
	{
		for (u8 scanline = 0; scanline < 8; ++scanline)
		{
			u8 row = 0;
			if ((code >= 1) && (code <= 254))
			{
				u16 sourceOffset = (u16)(4 + ((code - 1) << 3) + scanline);
				row = (u8)((g_Font_IBM[sourceOffset] << 1) & 0xFC);
			}

			g_WIB_Font6x8[(code << 3) + scanline] = row;
		}
	}
}

const u8* WIB_Font6x8GetData(void)
{
	return g_WIB_Font6x8;
}
