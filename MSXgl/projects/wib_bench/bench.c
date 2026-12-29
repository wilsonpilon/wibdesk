#include "core.h"
#include "..\wib_desktop\src\wib_screen.h"

volatile u16 g_BenchFrames;

void main(void)
{
	u8 frame = 0;
	g_BenchFrames = 0;
	WIB_ScreenInit();

	for (;;)
	{
		for (u8 row = 0; row < 25; ++row)
		{
			for (u8 col = 0; col < 80; ++col)
			{
				u8 bg = (u8)((col / 5 + row / 3 + frame) & 0x0F);
				WIB_ScreenSetCell(row, col, ' ', (u8)((bg << 4) | 0x0F));
			}
		}

		WIB_ScreenFlush();
		++g_BenchFrames;
		++frame;
	}
}
