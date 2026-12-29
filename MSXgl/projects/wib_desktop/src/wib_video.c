#include "vdp.h"
#include "wib_colors.h"
#include "wib_video.h"

void WIB_VideoInit(void)
{
	VDP_SetMode(VDP_MODE_GRAPHIC6);
	VDP_FillVRAM(0, 0, 0, 256U * 212U);

	for (u8 index = 0; index < 16; ++index)
		VDP_SetPaletteEntry(index, g_WIB_DesktopPalette[index]);
}
