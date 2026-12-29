# WIB Desktop — Especificação Técnica (`SPEC.md`)

Este documento define o contrato técnico do **WIB Desktop**, um ambiente TUI semi-gráfico no estilo *Norton Desktop for DOS* (anos 1990) para **MSX2 + MSX-DOS 2 + 2 MB de RAM Mapeada**, desenvolvido com **MSXgl** e **SDCC (Z80)**.

Qualquer agente de IA ou desenvolvedor trabalhando neste repositório **deve** respeitar rigorosamente as restrições de hardware, mapa de memória e ABI descritas abaixo.

---

## 1. Plataforma-Alvo e Restrições de Hardware

* **Máquina:** MSX2 (mínimo 128 KB de VRAM, V9938).
* **Sistema Operacional:** MSX-DOS 2 (com suporte a Memory Mapper via rotinas estendidas da BIOS: `ALL_SEG`, `FRE_SEG`, `PUT_P1`, `PUT_P2`, `GET_P1`, `GET_P2`).
* **Memória:** Até 2 MB de RAM mapeada (128 segmentos de 16 KB).
* **SDK / Compilador:** MSXgl + SDCC (`--sdcccall 1`).
* **Periféricos:** Teclado MSX, Mouse MSX (via módulo `input` do MSXgl) e RTC RP-5C01 (via módulo `clock`).

---

## 2. Subsistema de Vídeo (`SCREEN 7` / `VDP_MODE_GRAPHIC6`)

* **Resolução:** `512 × 212` pixels (modo progressivo), **16 cores simultâneas** de uma paleta de 512 cores (9 bits RGB).
* **Grade de Texto:** `80 × 25` células (usando `480 × 200` pixels úteis; margens de 16px nas laterais e 6px no topo/rodapé).
* **Fonte:** Bitmap monoespaçado **`6 × 8` pixels** (CP437 + glifos customizados de UI 3D e ícones `2 × 2` caracteres = `12 × 16` pixels).
* **Alinhamento de Hardware (Crítico para Performance):**
  * Cada pixel usa 4 bits (2 pixels por byte).
  * Largura de 1 caractere (`6` pixels) = **exatos 3 bytes** (sem *bit-shifting* entre colunas).
  * *Stride* horizontal da VRAM = **exatos 256 bytes** por scanline (`INC H` avança 1 linha vertical).
  * Todas as coordenadas X de coluna (`col * 6`) são pares, garantindo alinhamento nativo com comandos rápidos do VDP (`HMMV` e `HMMM`).
* **Uso da VRAM (128 KB):**
  * **Página 0 (`Y = 0..211`):** Tela visível.
  * **Página 0 (`Y = 240..255`):** Tabelas de Sprites Modo 2 (ponteiro do mouse a 60 FPS; passo horizontal de 2px em grade de 256px).
  * **Página 1 (`Y = 256..511`, 64 KB livres):** Área de rascunho de hardware para *save-under* de menus/diálogos via `HMMM`, *scrolling* acelerado e cache de widgets/ícones.

### 2.1. Buffer Virtual e Renderização
* **Buffer Virtual de Tela:** `80 × 25 × 2 = 4.000 bytes` (formato estilo VGA `0xB800`: byte 0 = código do glifo `0..255`, byte 1 = atributo `bg << 4 | fg`).
* **Dirty Tracking:** Vetor de *dirty flags* (por linha ou retângulo sujo). O código C nunca escreve direto na VRAM; toda escrita altera o buffer virtual e marca a região suja.
* **Renderizador Z80 ASM:** `WIB_Flush()` varre apenas regiões sujas, renderizando **scanline por scanline** (8 configurações de endereço VRAM por linha de texto) e despejando bytes via `OUTI` na porta `0x98`, usando tabela de 4 bytes por par de cores (`[bg|bg, bg|fg, fg|bg, fg|fg]`).

---

## 3. Arquitetura Dual-Mode (Host + SDK + Applets)

O projeto gera três tipos de artefatos a partir do mesmo contrato de API (`wib_api.h`):

1. **`WIBDESK.COM` (`Target = "DOS2"`):** Host residente (Kernel + compositor SCREEN 7 + desktop + gerenciador de janelas + loader `.WBA`).
2. **`wibtui.lib` (`Target = "LIB"`):** Biblioteca estática para compilar programas `.COM` **standalone** usando a mesma TUI.
3. **`*.WBA` (`Target = "RAW"`):** Applets enxutos que só rodam sob o `WIBDESK.COM`, linkados contra **`wibstub.lib`**.

---

## 4. Mapa de Memória Z80 (Modo Host `WIBDESK.COM`)

Para compatibilidade total com MSX-DOS 2 real, Nextor e interfaces de disco (onde o topo do TPA em `*(u16*)0x0006` fica tipicamente entre `0xD200` e `0xDE00`), o mapa fixo respeita os limites abaixo:

| Faixa Z80 | Página | Alocação | Função |
| :--- | :---: | :--- | :--- |
| `0x0000–0x00FF` | 0 | Fixa (DOS 2) | Página Zero do MSX-DOS 2 (`BDOS` em `0x0005`, TPA top em `0x0006`). |
| `0x0100–0x3FFF` | 0 | Fixa (Host) | Código residente do `WIBDESK.COM`, renderizador Z80, driver de mouse, *trampoline* do Mapper. |
| `0x4000–0x7FFF` | 1 | Mapeada (16 KB) | **Código do Applet `.WBA`** (`ForceCodeAddr = 0x4000`). Cada applet aberto possui seu próprio segmento. |
| `0x8000–0xBFFF` | 2 | Mapeada (16 KB) | **RAM/Dados do Applet `.WBA`** (`ForceRamAddr = 0x8000`). Alternada internamente pelo Kernel para o segmento `g_SegScreen` (buffer virtual + fonte `6×8`) durante operações de desenho. |
| `0xC000–0xC01F` | 3 | Fixa (Host) | `WIB_SysInfo`: assinatura `"WIBD"`, versão ABI (`0x0100`), ponteiros de status. |
| `0xC020–0xC1FF` | 3 | Fixa (Host) | **Jump Table da API** (até 160 slots × 3 bytes `JP addr`), preenchida no boot pelo Host. |
| `0xC200–0xCFFF` | 3 | Fixa (Host) | Variáveis globais do Kernel (`ForceRamAddr = 0xC200`), tabela de janelas, fila de eventos e pilha do sistema. |

> **Verificação obrigatória no boot:** `WIBDESK.COM` deve checar se `*(u16*)0x0006 >= 0xD000` antes de inicializar; caso contrário, exibir mensagem de erro no DOS e sair com segurança.

---

## 5. Formato Binário `.WBA` e ABI (`__sdcccall(1)`)

### 5.1. Cabeçalho Obrigatório em `0x4000`
Todo arquivo `.WBA` deve iniciar exatamente em `0x4000` com a estrutura `WIB_AppHeader`:

```c
typedef struct {
    c8   magic[4];       // "WBA1"
    u16  abi_min;        // Versão mínima exigida (ex: 0x0100)
    u16  ram_size;       // Bytes de BSS a zerar em 0x8000 antes de fn_init()
    void (*fn_init)(void);
    void (*fn_event)(const WIB_Event* ev);
    void (*fn_exit)(void);
    c8   name[16];       // Nome amigável (terminado em '\0')
    u8   icon_glyphs[4]; // 4 índices de glifo 6x8 formando ícone 2x2
} WIB_AppHeader;
```

### 5.2. Regras da ABI e Jump Table
* Todas as funções expostas na Jump Table (`0xC020`, passo de 3 bytes) devem usar **apenas argumentos em registradores** sob `__sdcccall(1)`:
  * `u8` (`A`), ponteiro/`u16` (`HL`), ou pares `(u8, ptr)` (`A`, `DE`) e `(ptr, ptr)` (`HL`, `DE`).
  * Retorno em `A` (`u8`) ou `DE` (`u16`/ponteiro).
  * **Proibido** passar múltiplos argumentos que forcem uso de pilha na API pública; agrupe parâmetros em `const struct*`.
* **`wibstub.lib`:** Contém apenas símbolos absolutos (`.globl _WIB_...` apontando para `0xC020 + N*3`), com overhead de 0 bytes no binário `.WBA`.
* **Modelo Cooperativo:** Applets **não** possuem `while(1)` bloqueante. O Host executa o loop principal (mouse, relógio, arraste de janelas, menus) e despacha eventos para `fn_event(const WIB_Event* ev)`.

---

## 6. Regras Rígidas de Código (SDCC / Z80 / MSXgl)

1. **Zero `float` / `double`** e **zero `malloc` / `free`** (alocação apenas estática, pools fixos ou segmentos de 16 KB via `WIB_MemAllocSeg`).
2. **Globais no target `RAW` (`.WBA`):** O target `RAW` do MSXgl não inicializa variáveis globais com valor diferente de zero automaticamente. Declare globais sem inicializador e atribua valores dentro de `fn_init()`.
3. **Tipos do MSXgl:** Use sempre `u8`, `u16`, `i8`, `i16`, `c8`, `bool` de `core.h`. Prefira `u8` para contadores de loop e coordenadas de tela (`0..79`, `0..24`).
4. **Segurança de Segmentos:** Qualquer função do Kernel na Página 0 que precise acessar `g_SegScreen` na Página 2 **deve** salvar o segmento atual da Página 2 (`GET_P2`), chavear para `g_SegScreen`, copiar/desenhar, e restaurar o segmento original da Página 2 antes de retornar ao Applet.
5. **Execução de `.COM` Externos:** Como o MSX-DOS 2 não possui `fork/exec`, o lançamento de `.COM` externos a partir do `WIBDESK.COM` deve salvar o estado da sessão em arquivo temporário/RAMDISK, gravar o comando em um `.BAT` wrapper e encerrar para que o `.BAT` execute o `.COM` e relance o `WIBDESK.COM`.