# Copilot instructions for wibdesk

Context: Personal-Personal
Repository identity: wilsonpilon
Intended Copilot identity: wilsonpilon
Microsoft 365 Copilot allowed: False

- Never store credentials or private keys.
- Confirm the GitHub Copilot account preference for this workspace.

# Regras do Projeto — WIB Desktop (MSX2 / MSXgl / SDCC)

## Fonte de Verdade
- `SPEC.md` é o contrato técnico imutável (mapa de memória, vídeo SCREEN 7, ABI e formato `.WBA`).
- `OUTLINE.md` define a arquitetura de pastas e a ordem exata dos marcos.
- `wib_render_z80.s` já implementa o renderizador 6x8 em Assembly Z80. NÃO reescreva este arquivo nem altere sua interface (`_WIB_RenderSetFont`, `_WIB_RenderSpanAsm`) ou a temporização de escrita no V9938 sem autorização explícita.

## Restrições Rígidas de Hardware e Compilador (Z80 / SDCC)
- Target obrigatório: MSX2 (V9938), MSX-DOS 2, 2 MB RAM mapeada, SDCC com `__sdcccall(1)` e assembler `sdasz80`.
- PROIBIDO usar `malloc`, `free`, `printf`, `sprintf`, `float`, `double`, bibliotecas POSIX/Win32 ou headers de C moderno que inflacionem o binário.
- Use exclusivamente os tipos do MSXgl (`u8`, `u16`, `i8`, `i16`, `c8`, `bool`).
- Respeite rigorosamente o mapa de memória do `SPEC.md`:
  - Página 0 (`0x0100–0x3FFF`): Host `WIBDESK.COM`.
  - Página 1 (`0x4000–0x7FFF`): Código de applets `.WBA` (`Target = "RAW"`).
  - Página 2 (`0x8000–0xBFFF`): RAM de applets `.WBA` / janela de segmentos mapeados.
  - Página 3 (`0xC000–0xC01F`): `WIB_SysInfo`; (`0xC020–0xC1FF`): Jump Table; (`0xC200+`): RAM do Host (sempre abaixo do limite do TPA lido em `0x0006`).
- Em applets `Target = "RAW"` (`.WBA`), NUNCA dependa de inicialização automática de variáveis globais com valor diferente de zero; inicialize tudo em `fn_init()`.
- Toda função pública da API (`WIB_*`) deve seguir assinatura *register-only* compatível com `__sdcccall(1)` (máximo 1 ponteiro ou 1 `u8` + 1 ponteiro/u8) conforme `SPEC.md`.

## Regras para MSXgl (Anti-Alucinação)
- NUNCA adivinhe nomes de funções ou macros do MSXgl. Antes de chamar qualquer função da engine (`VDP_*`, `DOS_*`, `DOSMapper_*`, `Mouse_*`, `RTC_*`), verifique a assinatura real nos headers em `engine/src/` da instalação local do MSXgl.
- Mantenha a compatibilidade de `wib_render_z80.s`: a fonte 6x8 deve ser planar (`scanline * 256 + char_code`), alinhada em 256 bytes e com os 6 pixels nos bits 7..2.

## Fluxo de Trabalho
- Trabalhe APENAS uma tarefa/marco do `OUTLINE.md` por vez.
- Antes de gerar código, liste os arquivos que serão criados ou alterados e aguarde confirmação se houver qualquer conflito com o `SPEC.md`.
- Ao terminar uma tarefa, forneça o comando de build do MSXgl e o critério exato para validar no openMSX. Não avance para o próximo marco sem minha confirmação.
