# WIB Desktop — Arquitetura e Plano de Execução (`OUTLINE.md`)

Este documento define a organização de pastas compatível com o **MSXgl**, os templates de build (`project_config.js`) e os marcos incrementais para desenvolvimento assistido por IA.

---

## 1. Estrutura de Diretórios do Projeto

Coloque a pasta `wib_desktop/` dentro de `projects/` do seu repositório MSXgl (ou configure `ProjDir` / caminho do `build.bat` conforme sua instalação):

```text
wib_desktop/
├── SPEC.md                     # Contrato técnico (referência obrigatória)
├── OUTLINE.md                  # Este plano de execução
├── sdk/
│   ├── include/
│   │   ├── wib_api.h           # API pública (compartilhada por Host, Lib e Applets)
│   │   ├── wib_widgets.h       # Descritores de botões, listas, menus, caixas
│   │   └── wib_colors.h        # Paleta padrão Norton Desktop (16 cores 9-bit RGB)
│   ├── src/
│   │   ├── wib_video.c         # Setup SCREEN 7, paleta, VDP HMMV/HMMM
│   │   ├── wib_render_z80.s    # Renderizador rápido de linha 6x8 em Assembly Z80
│   │   ├── wib_font6x8.c       # Tabela de glifos CP437 + ícones 2x2 e UI 3D
│   │   ├── wib_screen.c        # Buffer virtual 80x25x2 + dirty rects + drop shadows
│   │   ├── wib_window.c        # Gerenciador de janelas (Z-order, foco, bordas)
│   │   ├── wib_input.c         # Mouse (Sprite Modo 2) + teclado + fila de eventos
│   │   └── wib_stub.s          # Símbolos absolutos na Jump Table (gera wibstub.lib)
│   ├── lib/                    # Saída compilada: wibtui.lib e wibstub.lib
│   ├── project_config.js       # Build da biblioteca standalone (Target = "LIB")
│   └── msxgl_config.h
├── host/                       # Projeto do WIBDESK.COM (Target = "DOS2")
│   ├── src/
│   │   ├── main.c              # Boot, checagem TPA, setup Jump Table em 0xC020
│   │   ├── wib_loader.c        # Carregador de .WBA via DOS2 + dos_mapper
│   │   ├── wib_desktop.c       # Barra superior, relógio RTC, ícones do desktop
│   │   └── wib_exec.c          # Bridge via .BAT para lançar .COM externos
│   ├── project_config.js
│   └── msxgl_config.h
└── applets/
    └── demo_hello/             # Primeiro Applet de teste (HELLO.WBA, Target = "RAW")
        ├── src/
        │   ├── wba_header.c    # Struct const WIB_AppHeader posicionada em 0x4000
        │   └── main.c          # fn_init, fn_event, fn_exit
        ├── project_config.js
        └── msxgl_config.h
```

---

## 2. Templates de `project_config.js` (MSXgl)

### 2.1. Biblioteca Standalone (`sdk/project_config.js`)
```js
ProjName = "wibtui";
Target = "LIB";
Machine = "2";
LibModules = [ "vdp", "dos", "dos_mapper", "input" ];
```

### 2.2. Host Residente (`host/project_config.js`)
```js
ProjName = "wibdesk";
Target = "DOS2";
Machine = "2";
LibModules = [ "vdp", "dos", "dos_mapper", "input", "clock" ];
ForceRamAddr = 0xC200; // Reserva 0xC000..0xC1FF para WIB_SysInfo + Jump Table
```

### 2.3. Applet WIB-Only (`applets/demo_hello/project_config.js`)
```js
ProjName = "hello";
Target = "RAW";
Machine = "2";
ForceCodeAddr = 0x4000; // Página 1 (carregado pelo wib_loader.c)
ForceRamAddr  = 0x8000; // Página 2 (segmento de dados exclusivo do Applet)
AddLibs = [ "../../sdk/lib/wibstub.lib" ];
```

---

## 3. Marcos de Implementação (Milestones)

Execute um marco por vez, validando no **openMSX** (perfil MSX2 com 2 MB Mapper + MSX-DOS 2) antes de avançar.

### Marco 1 — Prova de Conceito de Vídeo (`SCREEN 7` + `6×8` Z80)
- [ ] Configurar `VDP_MODE_GRAPHIC6` (`512×212`, 16 cores) e carregar paleta inspirada no Norton Desktop (`wib_colors.h`).
- [ ] Criar tabela de fonte `6×8` básica (`wib_font6x8.c`) com ASCII + caracteres de caixa CP437.
- [ ] Implementar buffer virtual `80×25×2` em RAM (`wib_screen.c`) com marcação de linhas sujas.
- [ ] Implementar `wib_render_z80.s` para desenhar 1 linha de texto (`80` células × `8` scanlines) usando `OUTI`.
- [ ] **Critério de aceite:** Tela cheia `80×25` colorida redesenhada de forma fluida no openMSX, com bordas CP437 alinhadas sem artefatos.

### Marco 2 — Compositor de Janelas, Sombras e Mouse
- [ ] Implementar `WIB_WinCreate`, `WIB_WinClose`, `WIB_WinClear` e `WIB_DrawText`.
- [ ] Adicionar sombras projetadas (*drop shadows*) alterando atributos no buffer virtual (2 colunas à direita, 1 linha abaixo).
- [ ] Integrar ponteiro de mouse via Sprites Modo 2 (`wib_input.c`), convertendo posição `(px, py)` para célula `(col, row)`.
- [ ] Implementar arraste de janela pela barra de título e clique no botão `[■]` para fechar.
- [ ] **Critério de aceite:** Duas janelas sobrepostas com sombra, foco alternável por clique e ponteiro de mouse suave a 60 FPS.

### Marco 3 — Aceleração VDP (`HMMV` / `HMMM`) e Memória Mapeada
- [ ] Mover o buffer virtual (`4 KB`) e a tabela de fonte (`2 KB`) para um segmento dedicado (`g_SegScreen`) alocado via `dos_mapper`.
- [ ] Implementar chaveamento seguro da Página 2 (`GET_P2` → `PUT_P2(g_SegScreen)` → operação → restaurar).
- [ ] Usar `HMMV` para limpezas/barras sólidas e `HMMM` na Página 1 da VRAM para *save-under* de menus suspensos.
- [ ] **Critério de aceite:** Menus suspensos abrem e fecham instantaneamente restaurando o fundo sem redesenho completo pelo Z80.

### Marco 4 — Jump Table, `wibstub.lib` e Primeiro Applet `.WBA`
- [ ] Implementar inicialização da `WIB_SysInfo` (`0xC000`) e da Jump Table (`0xC020`) no boot do `WIBDESK.COM`.
- [ ] Montar `wib_stub.s` e gerar `wibstub.lib`.
- [ ] Implementar `wib_loader.c`: ler arquivo `HELLO.WBA` do disco via DOS 2, alocar 1 segmento para Código (Página 1) e 1 segmento para Dados (Página 2), validar `"WBA1"` e `abi_min`, zerar `ram_size` bytes em `0x8000` e chamar `fn_init()`.
- [ ] Criar `applets/demo_hello` (`HELLO.WBA`) abrindo uma janela e respondendo a cliques/teclas via `fn_event()`.
- [ ] **Critério de aceite:** `WIBDESK.COM` carrega `HELLO.WBA` do disco, o applet chama `WIB_WinCreate`/`WIB_DrawText` pela Jump Table e encerra liberando seus segmentos sem vazar RAM.

### Marco 5 — Desktop Completo e Biblioteca Standalone (`wibtui.lib`)
- [ ] Adicionar barra de menu superior, relógio via RTC (`clock`) e ícones `2×2` no desktop.
- [ ] Implementar empacotamento de `wibtui.lib` (`Target = "LIB"`) e compilar o mesmo código do `demo_hello` como `.COM` standalone.
- [ ] Implementar `wib_exec.c` (bridge `.BAT`) para lançar `.COM` externos e retornar ao WIB Desktop.
- [ ] **Critério de aceite:** Dual-mode validado (mesmo app compila como `.WBA` e como `.COM` standalone) e retorno limpo após rodar um utilitário externo do MSX-DOS 2.