#pragma once
#include "core.h"

typedef struct {
    const u8* buf;    // Ponteiro para o 1o par [char, attr] do span
    u8        row;    // Linha (0..24)
    u8        col;    // Coluna inicial (0..79)
    u8        count;  // Quantidade de colunas (1..80)
    u8        page;   // Página VRAM (0 = visível, 1 = off-screen)
} WIB_RenderSpan;

// Funções implementadas em wib_render_z80.s
void WIB_RenderSetFont(const u8* font_planar_aligned);
void WIB_RenderSpanAsm(const WIB_RenderSpan* span);

// Macro para alinhar um buffer estático u8 raw[2048 + 255] em múltiplo de 256
#define WIB_ALIGN_256(ptr) ((u8*)(((u16)(ptr) + 255) & 0xFF00))

// Converte fonte linear [char * 8 + scanline] -> planar [scanline * 256 + char]
inline void WIB_FontTranspose(const u8* src_linear, u8* dst_planar_aligned)
{
    for (u16 c = 0; c < 256; ++c) {
        const u8* g = src_linear + (c << 3);
        for (u8 s = 0; s < 8; ++s) {
            dst_planar_aligned[((u16)s << 8) + c] = g[s];
        }
    }
}