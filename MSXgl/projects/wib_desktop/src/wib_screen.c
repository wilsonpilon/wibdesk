#include "core.h"
#include "../../../src/wib_render.h"
#include "wib_font6x8.h"
#include "wib_screen.h"
#include "wib_video.h"

#define WIB_SCREEN_COLUMNS 80
#define WIB_SCREEN_ROWS    25
#define WIB_SCREEN_CELLS   (WIB_SCREEN_COLUMNS * WIB_SCREEN_ROWS)

static u8 g_WIB_Screen[WIB_SCREEN_CELLS * 2];
static u8 g_WIB_DirtyRows[WIB_SCREEN_ROWS];
static u8 g_WIB_FontPlanarStorage[2048 + 255];

void WIB_ScreenInit(void)
{
	WIB_VideoInit();

	for (u16 i = 0; i < (WIB_SCREEN_CELLS * 2); ++i)
		g_WIB_Screen[i] = 0;

	for (u8 row = 0; row < WIB_SCREEN_ROWS; ++row)
		g_WIB_DirtyRows[row] = TRUE;

	WIB_Font6x8Init();

	u8* fontPlanar = WIB_ALIGN_256(g_WIB_FontPlanarStorage);
	WIB_FontTranspose(WIB_Font6x8GetData(), fontPlanar);
	WIB_RenderSetFont(fontPlanar);
}

bool WIB_ScreenSetCell(u8 row, u8 col, u8 glyph, u8 attr)
{
	if ((row >= WIB_SCREEN_ROWS) || (col >= WIB_SCREEN_COLUMNS))
		return FALSE;

	u16 offset = (((u16)row * WIB_SCREEN_COLUMNS) + col) * 2;
	if ((g_WIB_Screen[offset] == glyph) && (g_WIB_Screen[offset + 1] == attr))
		return TRUE;

	g_WIB_Screen[offset] = glyph;
	g_WIB_Screen[offset + 1] = attr;
	g_WIB_DirtyRows[row] = TRUE;
	return TRUE;
}

void WIB_ScreenFlush(void)
{
	for (u8 row = 0; row < WIB_SCREEN_ROWS; ++row)
	{
		if (!g_WIB_DirtyRows[row])
			continue;

		WIB_RenderSpan span;
		span.buf = &g_WIB_Screen[(u16)row * WIB_SCREEN_COLUMNS * 2];
		span.row = row;
		span.col = 0;
		span.count = WIB_SCREEN_COLUMNS;
		span.page = 0;
		WIB_RenderSpanAsm(&span);
		g_WIB_DirtyRows[row] = FALSE;
	}
}
