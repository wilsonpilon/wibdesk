static u8 g_FontRaw[2048 + 255];
static u8 g_Screen[25 * 80 * 2];

void WIB_InitRender(const u8* font_6x8_linear)
{
    u8* font_planar = WIB_ALIGN_256(g_FontRaw);
    WIB_FontTranspose(font_6x8_linear, font_planar);
    WIB_RenderSetFont(font_planar);
}

void WIB_FlushSpan(u8 row, u8 col, u8 count)
{
    WIB_RenderSpan sp;
    sp.buf   = g_Screen + (((u16)row * 80 + col) << 1);
    sp.row   = row;
    sp.col   = col;
    sp.count = count;
    sp.page  = 0;
    WIB_RenderSpanAsm(&sp);
}