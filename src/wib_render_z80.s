; ============================================================================
; wib_render_z80.s — Renderizador 6x8 em SCREEN 7 (512x212, 16 cores)
; Target: MSX2 (V9938) | Assembler: sdasz80 (SDCC / MSXgl __sdcccall(1))
;
; Layout da fonte: 2048 bytes (8 tabelas de 256 bytes, alinhada em 256 bytes)
;   font_planar[scanline * 256 + char_code]
;   Bits 7..2 = 6 pixels da esquerda para a direita; bits 1..0 ignorados.
;
; Layout do buffer virtual de tela (RAM):
;   2 bytes por célula: [char_code, attr] onde attr = (bg << 4) | (fg & 0x0F)
; ============================================================================

    .module wib_render_z80

    .globl _WIB_RenderSetFont
    .globl _WIB_RenderSpanAsm

; --- Constantes de hardware e grade 80x25 centralizada em 512x212 ---
VDP_DATA           = 0x98
VDP_ADDR           = 0x99
WIB_X_OFFSET_BYTES = 8      ; 16 px margem esquerda / 2 px por byte
WIB_Y_OFFSET_LINES = 6      ; (212 - 25*8) / 2 = 6 scanlines margem superior

; ============================================================================
    .area _DATA
; ============================================================================

_g_wib_font_hi: .ds 1       ; Byte alto da tabela planar de fonte (256-aligned)
_r_buf_ptr:     .ds 2       ; Ponteiro para a 1a célula [char, attr] do span
_r_vram_x:      .ds 1       ; Byte X inicial na VRAM (0..255)
_r_vram_y:      .ds 1       ; Scanline Y atual na VRAM (0..211)
_r_vram_page:   .ds 1       ; Bit A16 para R#14 (0x00 = Pág 0, 0x04 = Pág 1)
_r_col_count:   .ds 1       ; Quantidade de colunas do span (1..80)
_r_font_hi:     .ds 1       ; Página alta da fonte na scanline atual
_r_scan_left:   .ds 1       ; Contador de scanlines (8 -> 0)

; ============================================================================
    .area _CODE
; ============================================================================

; ----------------------------------------------------------------------------
; void WIB_RenderSetFont(const u8* font_planar_aligned)
; __sdcccall(1): HL = ponteiro alinhado em 256 bytes (L == 0x00)
; ----------------------------------------------------------------------------
_WIB_RenderSetFont:
    ld a, h
    ld (_g_wib_font_hi), a
    ret

; ----------------------------------------------------------------------------
; void WIB_RenderSpanAsm(const WIB_RenderSpan* span)
; __sdcccall(1): HL = ponteiro para struct WIB_RenderSpan
;   +0..+1: const u8* buf   (aponta para o 1o par [char, attr] do span)
;   +2:     u8 row          (0..24)
;   +3:     u8 col          (0..79)
;   +4:     u8 count        (1..80)
;   +5:     u8 page         (0 ou 1)
; ----------------------------------------------------------------------------
_WIB_RenderSpanAsm:
    ; +0..+1: buf
    ld e, (hl)
    inc hl
    ld d, (hl)
    inc hl
    ld (_r_buf_ptr), de

    ; +2: row -> vram_y = WIB_Y_OFFSET_LINES + (row * 8)
    ld a, (hl)
    inc hl
    add a, a
    add a, a
    add a, a
    add a, #WIB_Y_OFFSET_LINES
    ld (_r_vram_y), a

    ; +3: col -> vram_x = WIB_X_OFFSET_BYTES + (col * 3)
    ld a, (hl)
    inc hl
    ld b, a
    add a, a
    add a, b
    add a, #WIB_X_OFFSET_BYTES
    ld (_r_vram_x), a

    ; +4: count (sai imediatamente se 0)
    ld a, (hl)
    inc hl
    or a
    ret z
    ld (_r_col_count), a

    ; +5: page -> bit 2 de R#14 (A16)
    ld a, (hl)
    and #0x01
    add a, a
    add a, a
    ld (_r_vram_page), a

    ld a, (_g_wib_font_hi)
    ld (_r_font_hi), a

    ld a, #8
    ld (_r_scan_left), a

; ----------------------------------------------------------------------------
; Loop externo: 8 scanlines por linha de texto
; ----------------------------------------------------------------------------
_wib_scanline_loop:
    ; 1) Configura ponteiro de escrita VRAM no V9938 (A16..A0)
    di
    ld a, (_r_vram_y)
    ld b, a                 ; B = Y
    rlca
    rlca
    and #0x03               ; A = A15..A14 (Y >> 6)
    ld hl, #_r_vram_page
    or (hl)                 ; A = A16..A14
    out (VDP_ADDR), a
    nop
    ld a, #0x8E             ; R#14 = A16..A14
    out (VDP_ADDR), a

    ld a, (_r_vram_x)       ; A7..A0 = X_byte
    nop
    out (VDP_ADDR), a

    ld a, b                 ; A = Y
    and #0x3F               ; A13..A8
    or #0x40                ; Bit 6 = modo escrita
    out (VDP_ADDR), a

    ; 2) Prepara banco sombra com C' = 0x98 e paleta do 1o caractere
    ld hl, (_r_buf_ptr)     ; HL -> [char0, attr0]
    inc hl
    ld a, (hl)              ; A = attr0
    dec hl
    exx
    ld c, #VDP_DATA
    call _wib_build_attr    ; B'=bg|bg, H'=bg|fg, D'=fg|bg, E'=fg|fg
    exx

    ; 3) Prepara registradores do loop horizontal
    ld a, (_r_font_hi)
    ld d, a                 ; D = página alta da fonte nesta scanline
    ld a, (_r_col_count)
    ld b, a                 ; B = colunas restantes

; ----------------------------------------------------------------------------
; Loop interno: 1 caractere (6 pixels = 3 bytes VRAM) por iteração
; ----------------------------------------------------------------------------
_wib_col_loop:
    ld e, (hl)              ; E = código CP437
    inc hl
    ld a, (de)              ; A = byte do glifo para esta scanline
    ex af, af'              ; Salva glifo em A'
    ld a, (hl)              ; A = atributo (bg << 4 | fg)
    inc hl                  ; HL -> próximo [char, attr]

    exx                     ; Banco sombra: B=00, H=01(attr), D=10, E=11, C=0x98
    cp h                    ; Mesmo atributo do caractere anterior?
    call nz, _wib_build_attr
    ex af, af'              ; Restaura glifo em A

    ; Atalho rápido para scanline vazia (espaços e respiros verticais)
    or a
    jr z, _wib_blank_glyph

    ; --- Par 1: bits 7 e 6 ---
    add a, a                ; Bit 7 -> Carry
    jr c, _wib_pair1_bit7
    add a, a                ; Bit 6 -> Carry
    jr c, _wib_pair1_01
    out (c), b              ; 00: bg|bg
    jr _wib_pair1_done
_wib_pair1_01:
    out (c), h              ; 01: bg|fg
    jr _wib_pair1_done
_wib_pair1_bit7:
    add a, a                ; Bit 6 -> Carry
    jr c, _wib_pair1_11
    out (c), d              ; 10: fg|bg
    jr _wib_pair1_done
_wib_pair1_11:
    out (c), e              ; 11: fg|fg

    ; --- Par 2: bits 5 e 4 ---
_wib_pair1_done:
    add a, a                ; Bit 5 -> Carry
    jr c, _wib_pair2_bit5
    add a, a                ; Bit 4 -> Carry
    jr c, _wib_pair2_01
    out (c), b              ; 00: bg|bg
    jr _wib_pair2_done
_wib_pair2_01:
    out (c), h              ; 01: bg|fg
    jr _wib_pair2_done
_wib_pair2_bit5:
    add a, a                ; Bit 4 -> Carry
    jr c, _wib_pair2_11
    out (c), d              ; 10: fg|bg
    jr _wib_pair2_done
_wib_pair2_11:
    out (c), e              ; 11: fg|fg

    ; --- Par 3: bits 3 e 2 ---
_wib_pair2_done:
    add a, a                ; Bit 3 -> Carry
    jr c, _wib_pair3_bit3
    add a, a                ; Bit 2 -> Carry
    jr c, _wib_pair3_01
    out (c), b              ; 00: bg|bg
    jr _wib_col_done
_wib_pair3_01:
    out (c), h              ; 01: bg|fg
    jr _wib_col_done
_wib_pair3_bit3:
    add a, a                ; Bit 2 -> Carry
    jr c, _wib_pair3_11
    out (c), d              ; 10: fg|bg
    jr _wib_col_done
_wib_pair3_11:
    out (c), e              ; 11: fg|fg
    jr _wib_col_done

    ; --- Fast-path: glifo 0x00 (32 T-states entre writes V9938) ---
_wib_blank_glyph:
    out (c), b
    jr _wib_blank_second
_wib_blank_second:
    nop
    nop
    out (c), b
    jr _wib_blank_third
_wib_blank_third:
    nop
    nop
    out (c), b

_wib_col_done:
    exx                     ; Volta ao banco principal (HL, DE, B)
    djnz _wib_col_loop

    ei                      ; Libera IRQs entre scanlines (~4.2ms max em 80 cols)

    ; 4) Próxima scanline
    ld hl, #_r_vram_y
    inc (hl)
    ld hl, #_r_font_hi
    inc (hl)
    ld hl, #_r_scan_left
    dec (hl)
    jp nz, _wib_scanline_loop
    ret

; ----------------------------------------------------------------------------
; _wib_build_attr (executada no banco sombra)
; Entrada: A = attr = (bg << 4) | (fg & 0x0F)
; Saída:   B = bg|bg (00), H = bg|fg (01), D = fg|bg (10), E = fg|fg (11)
; Preserva: C (0x98)
; ----------------------------------------------------------------------------
_wib_build_attr:
    ld h, a                 ; H = bg|fg
    rlca
    rlca
    rlca
    rlca
    ld d, a                 ; D = fg|bg
    and #0xF0               ; A = fg << 4
    ld l, a
    ld a, h
    and #0x0F               ; A = fg
    or l
    ld e, a                 ; E = fg|fg
    ld a, h
    and #0xF0               ; A = bg << 4
    ld l, a
    ld a, d
    and #0x0F               ; A = bg
    or l
    ld b, a                 ; B = bg|bg
    ret