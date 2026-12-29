#include "bios.h"
#include "core.h"
#include "system.h"
#include "wib_screen.h"

#define WIB_COLUMNS 80
#define WIB_ROWS    25

static bool WIB_AnyKeyPressed(void)
{
	const volatile u8* keys = g_NEWKEY;

	for (u8 row = 0; row < 11; ++row)
	{
		if (keys[row] != 0xFF)
			return TRUE;
	}

	return FALSE;
}

static void WIB_DrawText(u8 row, u8 col, const c8* text, u8 attr)
{
	while (*text && (col < WIB_COLUMNS))
	{
		WIB_ScreenSetCell(row, col, *text, attr);
		++text;
		++col;
	}
}

void main(void)
{
	WIB_ScreenInit();

	for (u8 row = 0; row < WIB_ROWS; ++row)
	{
		for (u8 col = 0; col < WIB_COLUMNS; ++col)
		{
			u8 bg = (u8)((col / 5 + row / 3) & 0x0F);
			WIB_ScreenSetCell(row, col, ' ', (u8)((bg << 4) | 0x0F));
		}
	}

	for (u8 col = 1; col < WIB_COLUMNS - 1; ++col)
	{
		WIB_ScreenSetCell(0, col, 0xC4, 0x1E);
		WIB_ScreenSetCell(WIB_ROWS - 1, col, 0xC4, 0x1E);
	}

	for (u8 row = 1; row < WIB_ROWS - 1; ++row)
	{
		WIB_ScreenSetCell(row, 0, 0xB3, 0x1E);
		WIB_ScreenSetCell(row, WIB_COLUMNS - 1, 0xB3, 0x1E);
	}

	WIB_ScreenSetCell(0, 0, 0xDA, 0x1E);
	WIB_ScreenSetCell(0, WIB_COLUMNS - 1, 0xBF, 0x1E);
	WIB_ScreenSetCell(WIB_ROWS - 1, 0, 0xC0, 0x1E);
	WIB_ScreenSetCell(WIB_ROWS - 1, WIB_COLUMNS - 1, 0xD9, 0x1E);
	WIB_DrawText(2, 27, "WIB DESKTOP - VIDEO MILESTONE 1", 0x1F);

	WIB_ScreenFlush();

	while (WIB_AnyKeyPressed())
		Halt();
	while (!WIB_AnyKeyPressed())
		Halt();
	while (WIB_AnyKeyPressed())
		Halt();

	BIOS_InterSlotCall(g_MNROM, R_KILBUF);
	BIOS_Exit(0);
}
