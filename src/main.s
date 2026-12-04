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

    jsr musica_init         ; liga o chip de som, em silencio (musica.s)
    lda #MUS_TITULO         ; musica da tela inicial (comeca quando o NMI ligar)
    jsr musica_toca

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
    jsr chaves_tick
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
    jsr check_doors         ; encostou numa porta? troca de sala
    jsr fog_update          ; descobre os tiles em volta do personagem
    jsr draw_player         ; escreve os 4 sprites na copia da OAM
    jsr machado_update     ; atualiza o machado 
    jsr chaves_update
    jsr inimigos_update     ; zumbi persegue, mascarado fica parado
    jsr musica_escolhe      ; zumbi aparecendo: musica de perseguicao; senao, a do hospital
    jsr parados_update      ; inimigos parados (parados.s)
    jsr combate_update      ; dano, golpes nos inimigos e pontos (combate.s)
    jmp main_loop

; =============================================================================
; start_game: troca da tela inicial para a primeira sala (START_ROOM)
; =============================================================================
.proc start_game
    ; --- MODO DE TESTE: segurando SELECT ao apertar START, o personagem nao toma dano ---
    lda pad1
    and #BTN_SELECT
    beq :+                  ; SELECT solto: A = 0 (jogo normal)
    lda #1                  ; SELECT segurado: A = 1 (modo de teste)
:   sta modo_teste

    ; --- musica do hospital: comeca junto com a tela "O HOSPITAL" e segue no jogo ---
    lda #MUS_HOSPITAL
    jsr musica_toca
    lda #SFX_START          ; sino "dim-dom" de comecar a partida
    jsr sfx_toca

    ; --- tela de situacao "O HOSPITAL" antes de entrar na primeira sala ---
    jsr hospital_tela       ; mostra o texto (e "MODO TESTE", se ligado), espera e volta com a tela desligada

    ; personagem comeca parado, olhando pra baixo
    lda #PLAYER_START_X
    sta player_x
    lda #PLAYER_START_Y
    sta player_y
    lda #DIR_DOWN
    sta player_dir
    lda #0
    sta anim_timer
    sta attack_timer        ; machado_init desenha o machado e le attack_timer
    jsr machado_init        ; machado comeca no chao
    jsr hud_init            ; vida cheia, sem itens, 0 pontos
    jsr chaves_init
    jsr inimigos_init       ; zumbi volta pro comeco
    jsr combate_init        ; inimigos vivos, personagem sem piscar (combate.s)

    lda #1
    sta game_state

    ldx #START_ROOM
    jmp load_room           ; carrega tudo e religa a tela (termina com rts)
.endproc

; -----------------------------------------------------------------------------
; Rotinas em outros arquivos
; -----------------------------------------------------------------------------
.include "player.s"
.include "colisao.s"
.include "salas.s"
.include "fog-of-war.s"
.include "controle.s"
.include "ppu.s"
.include "machado.s"
.include "chaves.s"
.include "portas.s"
.include "inimigos.s"
.include "parados.s"
.include "hud.s"
.include "combate.s"
.include "morte.s"
.include "vitoria.s"
.include "intro.s"
.include "musica.s"


.segment "CODE"

; =============================================================================
; NMI: a cada quadro, envia os sprites pra PPU e avisa o loop principal
; =============================================================================
nmi:
    pha
    txa
    pha
    tya                     ; Y tambem: hud_flush e musica_update usam Y
    pha

    ; OAM DMA: copia a pagina $0200 inteira (64 sprites) para a PPU
    lda #$00
    sta $2003
    lda #>OAM               ; = $02
    sta $4014

    jsr fog_flush           ; tiles que a nevoa descobriu neste quadro

    lda hud_dirty           ; vida, itens ou pontos mudaram?
    beq @no_hud
    jsr hud_flush
    lda #PPUCTRL_GAME       ; $2006 mexe na nametable da rolagem: restaura
    sta $2000
@no_hud:

    lda #$00
    sta $2005
    sta $2005

    jsr sfx_update          ; efeitos sonoros: antes da musica, para o canal ser devolvido
                            ; no mesmo quadro em que o efeito acaba (musica.s)
    jsr musica_update       ; som: depois da PPU, porque nao precisa do vblank (musica.s)

    lda #1
    sta nmi_ready

    pla
    tay
    pla
    tax
    pla
    rti

; -----------------------------------------------------------------------------
; Dados das telas e salas
; -----------------------------------------------------------------------------
.include "titulo.s"
.include "mapas/quarto-2.s"
.include "mapas/spwan.s"
.include "mapas/enfermaria.s"
.include "mapas/maquinas.s"
.include "mapas/recepcao.s"
.include "musica_dados.s"     ; GERADO por tools/musica/compor.py

.segment "VECTORS"
.word nmi
.word reset
.word reset

; -----------------------------------------------------------------------------
; CHR-ROM (8KB = 2 pattern tables de 4KB)
; -----------------------------------------------------------------------------
.segment "CHARS"
.incbin "assets/Tiles/TitleSprites.chr"      ; $0000: tela inicial + sprites
; FALTA O ARQUIVO: assets/Tiles/TilesSprites_machado.chr nao foi commitado.
; Os tiles do machado ($C0-$EF) estao vazios no TitleSprites.chr, entao por
; enquanto o machado fica invisivel. Quando o arquivo existir, os desenhos
; precisam cair nos tiles $C0-$FF da pattern table 0 (bytes $0C00-$0FFF),
; e o total do segmento CHARS tem que continuar 8KB.
.incbin "assets/Tiles/Rooms.chr"   ; $1000: salas