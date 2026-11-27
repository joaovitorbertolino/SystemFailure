; =============================================================================
;  main.s - SystemFailure (AOC / NES)
;  Tela inicial -> START -> Spawn com o personagem andando.
; =============================================================================

.segment "HEADER"
.byte "NES", $1A
.byte 2                 ; 2 x 16KB PRG
.byte 1                 ; 1 x 8KB CHR
.byte $00
.byte $00
.res 8, $00

.include "constantes.inc"
.include "variaveis.s"

.segment "CODE"

; =============================================================================
; RESET
; =============================================================================
reset:
    sei
    cld
    ldx #$40
    stx $4017
    ldx #$FF
    txs
    inx                 ; x = 0
    stx $2000
    stx $2001
    stx $4010

vblankwait:
    bit $2002
    bpl vblankwait

    ; --- zera a RAM (menos a pagina da OAM) ---
    lda #$00
clear_ram:
    sta $0000, x
    sta $0100, x
    sta $0300, x
    sta $0400, x
    sta $0500, x
    sta $0600, x
    sta $0700, x
    inx
    bne clear_ram

    ; --- esconde os 64 sprites (Y = $FF fica fora da tela) ---
    lda #$FF
clear_oam:
    sta OAM, x
    inx
    bne clear_oam

vblankwait2:
    bit $2002
    bpl vblankwait2

    ; estado inicial = tela inicial (0). A RAM ja foi zerada.
    ; comeca fingindo que TODOS os botoes ja estavam apertados, assim
    ; um botao segurado quando o jogo liga nao conta como "apertou agora".
    lda #$FF
    sta pad1
    sta pad1_old

    ; paleta da tela inicial
    lda #<titleScreen_palette
    sta ptr
    lda #>titleScreen_palette
    sta ptr+1
    jsr load_palette

    ; nametable da tela inicial
    lda #<titleScreen_nametable
    sta ptr
    lda #>titleScreen_nametable
    sta ptr+1
    jsr load_nametable

    lda #$00
    sta $2005
    sta $2005

    lda #PPUMASK_ON
    sta $2001
    lda #PPUCTRL_TITLE
    sta $2000

; =============================================================================
; LOOP PRINCIPAL (roda 1 vez por quadro)
; =============================================================================
main_loop:
wait_frame:
    lda nmi_ready
    beq wait_frame
    lda #0
    sta nmi_ready

    jsr read_controller

    lda game_state
    bne state_game

; ---- estado 0: tela inicial ----
state_title:
    lda pad1
    and #BTN_START
    beq main_loop           ; START nao esta apertado

    lda pad1_old
    and #BTN_START
    bne main_loop           ; ja estava apertado no quadro anterior

    jsr start_game
    jmp main_loop

; ---- estado 1: jogo ----
state_game:
    jsr update_player       ; le o controle e move o personagem
    jsr draw_player         ; escreve os 4 sprites na copia da OAM
    jsr machado_update     ; atualiza o machado 
    jmp main_loop

; =============================================================================
; start_game: troca da tela inicial para o Spawn
; =============================================================================
.proc start_game
    lda #$00
    sta $2000               ; desliga NMI
    sta $2001               ; desliga renderizacao

    ; paleta do Spawn (fundo)
    lda #<quarto2_palette
    sta ptr
    lda #>quarto2_palette
    sta ptr+1
    jsr load_palette

    ; paletas dos sprites (sobrescreve a parte de sprites da paleta do Spawn)
    jsr load_sprite_palettes

    ; nametable do Spawn
    lda #<quarto2_nametable
    sta ptr
    lda #>quarto2_nametable
    sta ptr+1
    jsr load_nametable

    ; personagem comeca parado, olhando pra baixo
    lda #PLAYER_START_X
    sta player_x
    lda #PLAYER_START_Y
    sta player_y
    lda #DIR_DOWN
    sta player_dir
    lda #0
    sta moving
    sta anim_timer
    sta attack_timer
    jsr draw_player
    jsr machado_init

    lda #1
    sta game_state

    lda #$00
    sta $2005
    sta $2005
    lda #PPUMASK_ON
    sta $2001
    lda #PPUCTRL_GAME
    sta $2000
    rts
.endproc

; -----------------------------------------------------------------------------
; Rotinas em outros arquivos
; -----------------------------------------------------------------------------
.include "player.s"
.include "controle.s"
.include "ppu.s"
.include "machado.s"

.segment "CODE"

; =============================================================================
; NMI: a cada quadro, envia os sprites pra PPU e avisa o loop principal
; =============================================================================
nmi:
    pha

    ; OAM DMA: copia a pagina $0200 inteira (64 sprites) para a PPU
    lda #$00
    sta $2003
    lda #>OAM               ; = $02
    sta $4014

    lda #$00
    sta $2005
    sta $2005

    lda #1
    sta nmi_ready

    pla
    rti

; -----------------------------------------------------------------------------
; Dados das telas e salas
; -----------------------------------------------------------------------------
.include "titulo.s"
.include "mapas/quarto-2.s"

.segment "VECTORS"
.word nmi
.word reset
.word reset

; -----------------------------------------------------------------------------
; CHR-ROM (8KB = 2 pattern tables de 4KB)
; -----------------------------------------------------------------------------
.segment "CHARS"
.incbin "assets/Tiles/TitleSprites.chr"      ; $0000: tela inicial + sprites
.incbin "assets/Tiles/TilesSprites_machado.chr" ; $0800: sprites do machado
.incbin "assets/Tiles/Rooms.chr"   ; $1000: salas