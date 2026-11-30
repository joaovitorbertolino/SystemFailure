; =============================================================================
;  inimigos.s - os dois inimigos (por enquanto so no Spawn)
;
;  O QUE FAZ
;    - ZUMBI (16x24): persegue o personagem. Anda 1 pixel a cada 2 quadros (metade da
;      velocidade do personagem) e respeita as paredes. Primeiro tenta andar em X, depois em Y.
;      Ele e "burro": vai em linha reta na direcao do personagem, entao pode ficar preso
;      atras de uma parede.
;    - MASCARADO (16x16): fica parado no lugar dele. A furadeira gira (2 quadros).
;    - Por enquanto NENHUM dos dois machuca o personagem.
;    - Nas outras salas os dois ficam escondidos.
;
;  O QUE ALTERAR NO main.s (3 linhas):
;     .include "inimigos.s"        junto dos outros .include de rotinas
;     start_game:  jsr inimigos_init     (depois de jsr chaves_init)
;     state_game:  jsr inimigos_update   (depois de jsr chaves_update)
;
;  Desenho: TitleSprites.chr. Zumbi: $2A-$2F, $3A-$3F, $70-$7A. Mascarado: $26-$29, $36-$39.
;  Cores: paleta de sprite 2 do ppu.s ("inimigo que persegue") nos dois.
;  OAM: personagem $00-$0F | machado $10-$2F | chaves $30-$4F | ZUMBI $50-$67 | MASCARADO $68-$77
;
;  Colisao do zumbi: os pes dele (os 16x16 de baixo do desenho de 16x24) usam a mesma hitbox
;  do personagem (box_solid de colisao.s). A cabeca pode "entrar" na parede de cima, igual
;  a do personagem.
; =============================================================================

; -----------------------------------------------------------------------------
;  CONFIGURACAO
; -----------------------------------------------------------------------------
IN_SALA      = ROOM_SPAWN   ; sala onde os dois inimigos aparecem
IN_PALETA    = $02          ; paleta de sprite 2 (atributo da OAM)
IN_OAM_ZUMBI = $50          ; byte da OAM do 1o sprite do zumbi (6 sprites = 24 bytes)
IN_OAM_MASC  = $68          ; byte da OAM do 1o sprite do mascarado (4 sprites = 16 bytes)

ZB_START_X   = 128          ; onde o zumbi comeca (canto de cima/esquerda do desenho de 16x24).
ZB_START_Y   = 72           ; os pes dele ficam 8 pixels abaixo: (128, 80), no corredor do Spawn
ZB_PES       = 8            ; distancia do topo do desenho ate o topo dos pes (16x16 de baixo)

MS_X         = 112          ; onde o mascarado fica parado (canto de cima/esquerda), na sala do meio
MS_Y         = 112
MS_TILE_A    = $26          ; quadro A do mascarado (2x2: T, T+1, T+$10, T+$11)
MS_TILE_B    = $28          ; quadro B (a broca gira)

; -----------------------------------------------------------------------------
;  Variaveis na Zero Page (prefixo zb_ = zumbi, in_ = temporarias dos inimigos)
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
zb_x:       .res 1          ; X do canto de cima/esquerda do desenho do zumbi
zb_y:       .res 1          ; Y do canto de cima/esquerda (os pes estao em zb_y + ZB_PES)
zb_dir:     .res 1          ; para onde ele esta virado (DIR_DOWN / UP / RIGHT / LEFT)
zb_moveu:   .res 1          ; 1 se andou neste quadro (anima o passo), 0 se ficou parado
zb_idx:     .res 1          ; inicio do quadro atual na tabela zb_tab_tile (quadro * 6)
in_attr:    .res 1          ; atributo dos sprites (paleta + espelhamento)
in_xor:     .res 1          ; 1 = espelhado: troca a coluna da esquerda pela da direita
in_tmp:     .res 1

.segment "CODE"

; =============================================================================
; inimigos_init: chamado uma vez em start_game. Poe o zumbi no comeco.
; Altera A.
; =============================================================================
.proc inimigos_init
    lda #ZB_START_X
    sta zb_x
    lda #ZB_START_Y
    sta zb_y
    lda #DIR_DOWN
    sta zb_dir
    lda #$00
    sta zb_moveu
    rts
.endproc

; =============================================================================
; inimigos_update: chamado todo quadro, depois de draw_player.
; Na sala dos inimigos: move o zumbi e desenha os dois. Nas outras: esconde.
; Altera A, X, Y.
; =============================================================================
.proc inimigos_update
    lda room
    cmp #IN_SALA
    beq @nesta_sala

    ; --- outra sala: esconde os 10 sprites (zumbi + mascarado, um atras do outro na OAM) ---
    ldx #IN_OAM_ZUMBI
    lda #$FF                ; Y = $FF: fora da tela
@esconde:
    sta OAM, x
    inx
    inx
    inx
    inx
    cpx #(IN_OAM_MASC + 16)
    bne @esconde
    rts

@nesta_sala:
    jsr zumbi_move
    jsr zumbi_draw
    jmp mascarado_draw      ; tail call
.endproc

; =============================================================================
; zumbi_move: anda 1 pixel na direcao do personagem (em X e depois em Y), se nao
; bater na parede. So anda nos quadros pares (metade da velocidade).
; Os pes do zumbi (zb_y + ZB_PES) perseguem os pes do personagem (player_y).
; Altera A, X, Y.
; =============================================================================
.proc zumbi_move
    lda #$00
    sta zb_moveu

    lda anim_timer
    and #%00000001
    beq @x                  ; quadro par: anda
    rts                     ; quadro impar: fica parado (mas continua no passo da animacao)

    ; ---------- X ----------
@x:
    lda zb_x
    cmp player_x
    beq @y                  ; mesmo X: nao mexe em X
    bcs @esquerda           ; zb_x > player_x: vai pra esquerda

    ldx zb_x                ; --- direita: testa (x+1, y) ---
    inx
    stx test_x
    lda zb_y
    jsr zb_bate             ; C = 1 se bate
    bcs @y
    inc zb_x
    lda #DIR_RIGHT
    sta zb_dir
    lda #$01
    sta zb_moveu
    jmp @y

@esquerda:
    ldx zb_x                ; --- esquerda: testa (x-1, y) ---
    dex
    stx test_x
    lda zb_y
    jsr zb_bate
    bcs @y
    dec zb_x
    lda #DIR_LEFT
    sta zb_dir
    lda #$01
    sta zb_moveu

    ; ---------- Y ----------
@y:
    lda zb_y
    clc
    adc #ZB_PES             ; A <- Y dos pes do zumbi
    cmp player_y
    beq @fim                ; mesma altura: nao mexe em Y
    bcs @cima               ; pes mais abaixo que o personagem: sobe

    lda zb_x                ; --- desce: testa (x, y+1) ---
    sta test_x
    ldx zb_y
    inx
    txa
    jsr zb_bate
    bcs @fim
    inc zb_y
    lda #DIR_DOWN
    jmp @virou_y

@cima:
    lda zb_x                ; --- sobe: testa (x, y-1) ---
    sta test_x
    ldx zb_y
    dex
    txa
    jsr zb_bate
    bcs @fim
    dec zb_y
    lda #DIR_UP

@virou_y:
    ; so vira pra cima/baixo se nao andou em X neste quadro
    ; (andando na diagonal ele continua de lado, com os bracos esticados)
    ldx zb_moveu
    bne @ja_virou
    sta zb_dir
@ja_virou:
    lda #$01
    sta zb_moveu
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_bate: o zumbi bateria na parede se estivesse com o topo do desenho em Y = A
;  (e X = test_x)? Testa a hitbox dos pes.  Saida: C = 1 se bate.
;  Altera A, Y.   X intacto.
; -----------------------------------------------------------------------------
.proc zb_bate
    clc
    adc #ZB_PES             ; A <- Y dos pes
    sta test_y
    jmp box_solid           ; tail call: box_solid devolve o Carry
.endproc

; =============================================================================
; zumbi_draw: escreve os 6 sprites (2 colunas x 3 linhas) do zumbi na OAM.
;   parte:  0 1     tile = zb_tab_tile[quadro*6 + parte]
;           2 3     espelhado (esquerda): parte XOR 1 = troca as colunas
;           4 5
; Altera A, X, Y.
; =============================================================================
.proc zumbi_draw
    ; --- qual quadro: direcao + passo ---
    ldx zb_dir
    lda zb_tab_base, x      ; A <- inicio do quadro A desta direcao (quadro * 6)
    sta zb_idx
    lda zb_moveu
    beq @sem_passo          ; parado: fica no quadro A
    lda anim_timer
    and #%00010000          ; troca o passo a cada 16 quadros (ele anda devagar)
    beq @sem_passo
    lda zb_idx
    clc
    adc #$06                ; quadro B = o proximo da tabela
    sta zb_idx
@sem_passo:

    ; --- atributo e espelhamento ---
    lda zb_tab_attr, x
    sta in_attr
    and #$40
    beq @sem_espelho
    lda #$01
@sem_espelho:
    sta in_xor              ; 0 = normal, 1 = espelhado

    ; --- 6 sprites ---
    ldx #IN_OAM_ZUMBI
    ldy #$00                ; Y = parte (0 a 5)
@parte:
    tya                     ; Y do sprite = zb_y + (parte / 2) * 8
    lsr a                   ; A <- linha (0, 1 ou 2)
    asl a
    asl a
    asl a                   ; A <- linha * 8
    clc
    adc zb_y
    sta OAM+0, x

    tya                     ; X do sprite = zb_x + (parte AND 1) * 8
    and #$01
    asl a
    asl a
    asl a
    clc
    adc zb_x
    sta OAM+3, x

    lda in_attr
    sta OAM+2, x

    sty in_tmp              ; tile = zb_tab_tile[zb_idx + (parte XOR in_xor)]
    tya
    eor in_xor
    clc
    adc zb_idx
    tay
    lda zb_tab_tile, y
    sta OAM+1, x
    ldy in_tmp

    inx
    inx
    inx
    inx
    iny
    cpy #$06
    bne @parte
    rts
.endproc

; =============================================================================
; mascarado_draw: escreve os 4 sprites (2x2) do mascarado parado. A broca gira
; trocando de quadro a cada 8 quadros. Altera A, X.
; =============================================================================
.proc mascarado_draw
    ldx #IN_OAM_MASC

    lda #MS_Y               ; --- Y ---
    sta OAM+0, x
    sta OAM+4, x
    lda #(MS_Y + 8)
    sta OAM+8, x
    sta OAM+12, x

    lda #MS_X               ; --- X ---
    sta OAM+3, x
    sta OAM+11, x
    lda #(MS_X + 8)
    sta OAM+7, x
    sta OAM+15, x

    lda #IN_PALETA          ; --- atributo ---
    sta OAM+2, x
    sta OAM+6, x
    sta OAM+10, x
    sta OAM+14, x

    lda anim_timer          ; --- tiles: T, T+1, T+$10, T+$11 ---
    and #%00001000
    beq @quadro_a
    lda #MS_TILE_B
    jmp @tem_tile
@quadro_a:
    lda #MS_TILE_A
@tem_tile:
    sta OAM+1, x
    clc
    adc #$01
    sta OAM+5, x
    clc
    adc #$0F
    sta OAM+9, x
    clc
    adc #$01
    sta OAM+13, x
    rts
.endproc

; -----------------------------------------------------------------------------
;  TABELAS (ficam na ROM)
; -----------------------------------------------------------------------------
.segment "RODATA"

; tiles do zumbi: 6 por quadro (cima/esq, cima/dir, meio/esq, meio/dir, baixo/esq, baixo/dir)
zb_tab_tile:
    .byte $2A, $2B, $3A, $3B, $70, $71      ; 0: baixo A
    .byte $2A, $2B, $72, $3B, $73, $74      ; 1: baixo B
    .byte $2C, $2D, $3C, $3D, $70, $71      ; 2: cima A
    .byte $2C, $2D, $75, $3D, $73, $74      ; 3: cima B
    .byte $2E, $2F, $3E, $3F, $76, $77      ; 4: direita A
    .byte $2E, $2F, $3E, $78, $79, $7A      ; 5: direita B

; por direcao (DIR_DOWN, DIR_UP, DIR_RIGHT, DIR_LEFT):
zb_tab_base:  .byte 0*6, 2*6, 4*6, 4*6       ; quadro A da direcao (a esquerda usa o da direita...)
zb_tab_attr:  .byte IN_PALETA, IN_PALETA, IN_PALETA, IN_PALETA | $40   ; ...espelhado

.segment "CODE"
