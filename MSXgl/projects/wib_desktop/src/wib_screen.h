#pragma once

#include "core.h"

void WIB_ScreenInit(void);
bool WIB_ScreenSetCell(u8 row, u8 col, u8 glyph, u8 attr);
void WIB_ScreenFlush(void);
