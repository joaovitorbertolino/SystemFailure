; =============================================================================
;  salas.s - carregar salas e atravessar portas
;
;  Cada sala tem um numero (ROOM_* em constantes.inc) e uma linha em cada
;  tabela no fim deste arquivo: paleta, nametable e lista de portas.
;
;  Lista de portas (no arquivo da sala em mapas/): DOOR_SIZE bytes por porta
;    botao        direcao que precisa estar apertada (BTN_UP, BTN_DOWN, ...)
;    x_min x_max  faixa de player_x em que a porta dispara
;    y_min y_max  faixa de player_y em que a porta dispara
;    destino      numero da sala de destino
;    x_novo       onde o personagem aparece na sala nova
;    y_novo
;  A lista termina com um byte 0.
;
;  A porta dispara quando o personagem esta encostado nela (dentro da faixa)
;  e o jogador aperta na direcao dela. Assim, passar ao lado da porta num
;  corredor nao troca de sala.
; =============================================================================
TRANCA_QUADROS = 30         ; intervalo entre dois "tum-tum" segurando o direcional (30 = 0,5 s)

.segment "ZEROPAGE"
tranca_espera: .res 1       ; quadros ate poder tocar o "tum-tum" de novo

.segment "CODE"

; =============================================================================
; check_doors: se o personagem esta entrando numa porta da sala atual,
;              carrega a sala de destino
; =============================================================================
.proc check_doors
    lda tranca_espera       ; intervalo entre dois "tum-tum" de porta trancada
    beq :+
    dec tranca_espera
:
    lda door_ptr
    sta door_cur
    lda door_ptr+1
    sta door_cur+1

@loop:
    ldy #DOOR_BTN
    lda (door_cur), y
    beq @none               ; 0 = fim da lista
    and pad1
    beq @next               ; nao esta apertando na direcao da porta

    ldy #DOOR_XMIN
    lda player_x
    cmp (door_cur), y
    bcc @next               ; x < x_min
    ldy #DOOR_XMAX
    lda (door_cur), y
    cmp player_x
    bcc @next               ; x > x_max
    ldy #DOOR_YMIN
    lda player_y
    cmp (door_cur), y
    bcc @next               ; y < y_min
    ldy #DOOR_YMAX
    lda (door_cur), y
    cmp player_y
    bcc @next               ; y > y_max

    ; --- destino especial: a porta vermelha da Recepcao leva a tela de vitoria ---
    ; Checa ANTES do room_need: ROOM_VITORIA nao e uma sala real e nao tem linha
    ; em room_need (indexar room_need com ele leria fora da tabela).
    ldy #DOOR_ROOM
    lda (door_cur), y       ; A <- sala de destino
    cmp #ROOM_VITORIA
    bne @sala_real          ; destino normal? segue o fluxo das salas
    ; --- so escapa quem tem a CHAVE VERMELHA (ITEM_KEY_BLUE: o nome "BLUE" e historico) ---
    lda items
    and #ITEM_KEY_BLUE
    beq @trancada           ; sem a chave vermelha? a porta vermelha continua trancada
    jmp vitoria_tela        ; tem a chave: monta a tela de vitoria e reinicia (nao volta)
@sala_real:

    ; --- a sala de destino esta trancada? (room_need = itens exigidos para entrar) ---
    tax                     ; X <- sala de destino
    lda room_need, x        ; A <- itens que o jogador precisa ter (0 = sala livre)
    and items               ; A <- os que ele tem
    eor room_need, x        ; A <- os que ainda faltam (0 = tem todos)
    bne @trancada           ; falta algum item? a porta continua trancada: nao entra

    ; --- a porta abre na tela (se tem desenho) e so depois a sala troca ---
    jsr porta_anima         ; porta com desenho: abre, espera e fecha. Sem desenho: volta na hora. Altera A, X, Y

    ; --- entrou: posiciona o personagem e carrega a sala nova ---
    ldy #DOOR_X
    lda (door_cur), y
    sta player_x
    ldy #DOOR_Y
    lda (door_cur), y
    sta player_y
    ldy #DOOR_ROOM
    lda (door_cur), y
    tax
    jmp load_room           ; load_room termina com rts

    ; --- porta trancada: "tum-tum" (no maximo 1 a cada TRANCA_QUADROS) e nao entra ---
@trancada:
    lda tranca_espera
    bne @next               ; ainda no intervalo: nao repete o som
    lda #TRANCA_QUADROS
    sta tranca_espera
    lda #SFX_TRANCADA       ; musica.s. Altera A, X, Y (door_cur fica)
    jsr sfx_toca

@next:
    lda door_cur
    clc
    adc #DOOR_SIZE
    sta door_cur
    bcc @loop
    inc door_cur+1
    jmp @loop

@none:
    rts
.endproc

; =============================================================================
; load_room: carrega a sala X (paleta, nametable, colisao e portas)
;   player_x / player_y ja devem estar na posicao de chegada
; =============================================================================
.proc load_room
    stx room

    lda #$00
    sta $2000               ; desliga NMI (ele mexe na PPU)
    sta $2001               ; desliga renderizacao (so assim da pra copiar)

    ; --- paleta ---
    lda room_pal_lo, x
    sta ptr
    lda room_pal_hi, x
    sta ptr+1
    jsr load_palette
    jsr load_sprite_palettes    ; repoe as paletas dos sprites

    ; --- nametable (a mesma tabela serve pra colisao) ---
    ldx room
    lda room_nam_lo, x
    sta ptr
    sta map_ptr
    lda room_nam_hi, x
    sta ptr+1
    sta map_ptr+1
    jsr fog_room_setup      ; copia a nametable, escondendo o que nao foi visto
    jsr hud_room_setup      ; linha de cima: nome da sala + vida, itens e pontos

    ; --- portas ---
    ldx room
    lda room_doors_lo, x
    sta door_ptr
    lda room_doors_hi, x
    sta door_ptr+1

    ; --- personagem chega andando normal, sem ataque pela metade ---
    lda #0
    sta moving
    sta attack_timer
    jsr draw_player

    ; --- espera o vblank e religa a tela ja com os sprites novos ---
    bit $2002
@vblank:
    bit $2002
    bpl @vblank

    lda #$00
    sta $2003
    lda #>OAM
    sta $4014               ; OAM DMA agora, senao o 1o quadro mostra a posicao antiga

    lda #$00
    sta $2005
    sta $2005
    lda #PPUMASK_ON
    sta $2001
    lda #PPUCTRL_GAME
    sta $2000
    rts
.endproc

.segment "RODATA"

; tabelas das salas, na ordem dos numeros ROOM_* (0, 1, ...)
;                    ROOM_SPAWN          ROOM_QUARTO2         ROOM_ENFERMARIA        ROOM_MAQUINAS         ROOM_RECEPCAO
room_pal_lo:   .byte <spawn_palette,   <quarto2_palette,   <enfermaria_palette,   <maquinas_palette,   <recepcao_palette
room_pal_hi:   .byte >spawn_palette,   >quarto2_palette,   >enfermaria_palette,   >maquinas_palette,   >recepcao_palette
room_nam_lo:   .byte <spawn_nametable, <quarto2_nametable, <enfermaria_nametable, <maquinas_nametable, <recepcao_nametable
room_nam_hi:   .byte >spawn_nametable, >quarto2_nametable, >enfermaria_nametable, >maquinas_nametable, >recepcao_nametable
room_doors_lo: .byte <spawn_doors,     <quarto2_doors,     <enfermaria_doors,     <maquinas_doors,     <recepcao_doors
room_doors_hi: .byte >spawn_doors,     >quarto2_doors,     >enfermaria_doors,     >maquinas_doors,     >recepcao_doors
room_fog:      .byte 1,                1,                  1,                     1,                   1   ; 1 = sala com nevoa
; (room_need, a tabela dos itens exigidos para entrar em cada sala, fica em portas.s)
