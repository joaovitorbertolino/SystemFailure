; =============================================================================
;  inimigos.s - os dois inimigos (por enquanto so no Spawn)
;
;  O QUE FAZ
;    - ZUMBI (16x24): faz a EMBOSCADA do GIF susto-1:
;        1. ESPERA: fica parado no lugar dele, virado pro personagem, em pe
;           e um tique de cabeca de vez em quando.
;        2. OLHA:   quando a nevoa descobre o tile dos pes dele (o personagem chegou perto),
;           ele congela por ZB_OLHA_QUADROS quadros.
;        3. CORRE:  dispara atras do personagem a ZB_VEL/4 pixel por quadro (o personagem anda 1),
;           trocando o passo a cada ZB_PASSO quadros. Respeita as paredes e vai em linha reta
;           (pode ficar preso atras de uma parede). Fica correndo pra sempre.
;      Ele NAO fica invisivel na nevoa (por enquanto, pra testar): a nevoa so decide quando
;      ele dispara. Em sala sem nevoa ele dispara logo.
;    - MASCARADO (16x16): fica parado no lugar dele, respirando (2 quadros).
;    - Por enquanto NENHUM dos dois machuca o personagem.
;    - Nas outras salas os dois ficam escondidos.
;
;  O QUE ALTERAR NO main.s (3 linhas):
;     .include "inimigos.s"        junto dos outros .include de rotinas
;     start_game:  jsr inimigos_init     (depois de jsr chaves_init)
;     state_game:  jsr inimigos_update   (depois de jsr chaves_update)
;
;  Desenho: TitleSprites.chr. Zumbi: $07-$0A, $2A-$2F, $3A-$3F, $70-$77.
;  Mascarado: $26-$29, $36-$39.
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
ZB_OLHA_QUADROS = 15        ; quanto tempo ele congela quando e descoberto (15 = 1/4 de segundo)
ZB_PASSO     = 8            ; quadros de cada passo da corrida (o ciclo A-B dura 2 * ZB_PASSO)
ZB_VEL       = 3            ; velocidade da corrida em QUARTOS de pixel por quadro:
                            ;   3 = 0,75 (mais lento que o personagem)   4 = 1 (igual ao personagem)
                            ;   5 = 1,25    6 = 1,5 (o do GIF, rapido demais)
                            ; (o personagem anda 1 pixel por quadro)

; estados do zumbi
ZB_ESPERA    = 0
ZB_OLHA      = 1
ZB_CORRE     = 2

MS_X         = 112          ; onde o mascarado fica parado (canto de cima/esquerda), na sala do meio
MS_Y         = 112
MS_TILE_A    = $26          ; quadro A do mascarado (2x2: T, T+1, T+$10, T+$11)
MS_TILE_B    = $28          ; quadro B (respira: o corpo desce 1 pixel)

; -----------------------------------------------------------------------------
;  Variaveis na Zero Page (prefixo zb_ = zumbi, in_ = temporarias dos inimigos)
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
zb_x:       .res 1          ; X do canto de cima/esquerda do desenho do zumbi
zb_y:       .res 1          ; Y do canto de cima/esquerda (os pes estao em zb_y + ZB_PES)
zb_dir:     .res 1          ; para onde ele esta virado (DIR_DOWN / UP / RIGHT / LEFT)
zb_moveu:   .res 1          ; 1 se andou neste quadro (anima o passo), 0 se ficou parado
zb_idx:     .res 1          ; inicio do quadro atual na tabela zb_tab_tile (quadro * 6)
zb_estado:  .res 1          ; ZB_ESPERA / ZB_OLHA / ZB_CORRE
zb_cont:    .res 1          ; OLHA: quadros congelado | CORRE: posicao no ciclo do passo
zb_acc:     .res 1          ; CORRE: quartos de pixel acumulados (anda 1 pixel a cada 4)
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
    lda #DIR_LEFT
    sta zb_dir
    lda #$00
    sta zb_moveu
    sta zb_cont
    sta zb_acc
    lda #ZB_ESPERA
    sta zb_estado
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
    jsr zumbi_pensa
    jsr zumbi_draw
    jmp mascarado_draw      ; tail call
.endproc

; =============================================================================
; zumbi_pensa: um quadro da emboscada (ESPERA -> OLHA -> CORRE). Altera A, X, Y.
; =============================================================================
.proc zumbi_pensa
    lda zb_estado
    cmp #ZB_OLHA
    beq @olha
    bcs @corre

    ; ---------- ESPERA: virado pro personagem, ate a nevoa descobrir os pes dele ----------
    lda #$00
    sta zb_moveu
    jsr zb_vira_lado
    jsr zb_descoberto       ; C = 1 se o tile dos pes ja foi descoberto
    bcc @fim
    lda #ZB_OLHA
    sta zb_estado
    lda #$00
    sta zb_cont
@fim:
    rts

    ; ---------- OLHA: congelado ----------
@olha:
    inc zb_cont
    lda zb_cont
    cmp #ZB_OLHA_QUADROS
    bcc @fim
    lda #ZB_CORRE
    sta zb_estado
    lda #$00
    sta zb_cont
    sta zb_acc
    rts

    ; ---------- CORRE: ZB_VEL quartos de pixel por quadro ----------
@corre:
    inc zb_cont             ; ciclo do passo: 0 a 2*ZB_PASSO-1
    lda zb_cont
    cmp #(ZB_PASSO * 2)
    bcc :+
    lda #$00
    sta zb_cont
:
    lda zb_acc              ; junta ZB_VEL quartos de pixel...
    clc
    adc #ZB_VEL
    sta zb_acc
    cmp #$04
    bcc @virar              ; ainda nao juntou 1 pixel: nao anda neste quadro, mas
                            ; zb_moveu fica como estava (senao, com ZB_VEL < 4, ele
                            ; piscaria a pose parada no meio da corrida)
    lda #$00
    sta zb_moveu            ; vai tentar andar: zumbi_passo poe 1 se conseguir
@passos:
    lda zb_acc              ; ...e anda 1 pixel a cada 4 juntados
    cmp #$04
    bcc @virar
    sbc #$04                ; (o Carry ja esta em 1, vindo do cmp)
    sta zb_acc
    jsr zumbi_passo
    jmp @passos
@virar:
    jmp zb_vira             ; vira pro lado em que o personagem esta mais longe (tail call)
.endproc

; -----------------------------------------------------------------------------
;  zb_vira_lado: zb_dir <- DIR_LEFT ou DIR_RIGHT, pro lado do personagem. Se estao no
;  mesmo X, mantem a direcao (senao ele virava pra direita do nada). Altera A.
; -----------------------------------------------------------------------------
.proc zb_vira_lado
    lda player_x
    cmp zb_x
    beq @fim                ; mesmo X: nao vira
    lda #DIR_RIGHT
    bcs :+                  ; player_x > zb_x: direita
    lda #DIR_LEFT
:
    sta zb_dir
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_vira: so muda de direcao se o zumbi andou. Fica de LADO se a distancia em X for
;  maior ou igual a distancia em Y; senao fica de frente/costas. Assim ele nao fica
;  trocando de pose a cada pixel quando anda na diagonal.  Altera A.
; -----------------------------------------------------------------------------
.proc zb_vira
    lda zb_moveu
    beq @fim                ; parado: mantem a pose
    lda zb_x                ; in_tmp <- |zb_x - player_x|
    sec
    sbc player_x
    bcs :+
    eor #$FF
    adc #$01
:
    sta in_tmp
    lda zb_y                ; A <- |pes do zumbi - player_y|
    clc
    adc #ZB_PES
    sec
    sbc player_y
    bcs :+
    eor #$FF
    adc #$01
:
    cmp in_tmp
    beq @lado               ; empate: de lado
    bcc @lado               ; dy < dx: de lado
    lda zb_y                ; dy > dx: cima ou baixo
    clc
    adc #ZB_PES
    cmp player_y
    lda #DIR_DOWN
    bcc :+                  ; pes acima do personagem: desce
    lda #DIR_UP
:
    sta zb_dir
@fim:
    rts
@lado:
    jmp zb_vira_lado        ; tail call
.endproc

; -----------------------------------------------------------------------------
;  zb_descoberto: o tile dos pes do zumbi ja foi descoberto pela nevoa?
;  Saida: C = 1 se sim (ou se a sala nao tem nevoa).  Altera A, X, Y.
;    tile:  tx = (zb_x + 8) / 8     ty = (zb_y + ZB_PES + 8) / 8
;    bit:   fog_ptr[ty*4 + tx/8], mascara fog_mask[tx AND 7] (fog-of-war.s)
; -----------------------------------------------------------------------------
.proc zb_descoberto
    lda fog_on
    bne @tem_nevoa
    sec                     ; sala sem nevoa: conta como descoberto
    rts
@tem_nevoa:
    lda zb_y
    clc
    adc #(ZB_PES + 8)
    lsr a
    lsr a
    lsr a                   ; A <- ty
    asl a
    asl a                   ; A <- ty * 4
    sta in_tmp
    lda zb_x
    clc
    adc #8
    lsr a
    lsr a
    lsr a                   ; A <- tx
    tax
    lsr a
    lsr a
    lsr a                   ; A <- tx / 8
    ora in_tmp
    tay                     ; Y <- byte do mapa de bits
    txa
    and #%00000111
    tax
    lda (fog_ptr), y
    and fog_mask, x
    cmp #$01                ; C = 1 se o bit estava ligado
    rts
.endproc

; =============================================================================
; zumbi_passo: anda 1 pixel na direcao do personagem (em X e depois em Y), se nao
; bater na parede. Os pes do zumbi (zb_y + ZB_PES) perseguem os pes do personagem
; (player_y). Poe zb_moveu = 1 se andou.  Altera A, X, Y.
; =============================================================================
.proc zumbi_passo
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
    jmp @andou

@cima:
    lda zb_x                ; --- sobe: testa (x, y-1) ---
    sta test_x
    ldx zb_y
    dex
    txa
    jsr zb_bate
    bcs @fim
    dec zb_y

@andou:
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
    ; --- qual quadro ---
    ldx zb_dir
    lda zb_estado
    cmp #ZB_OLHA
    bne :+
    lda #ZB_Q_PARADO        ; OLHA: congelado, sem tique
    jmp @tem_quadro
:
    lda zb_moveu
    bne @andando

    ; parado (ESPERA, ou CORRE sem conseguir andar): de frente/costas fica no quadro A;
    ; de lado, em pe com o tique
    cpx #DIR_RIGHT
    bcs @parado_lado        ; DIR_RIGHT ou DIR_LEFT
    lda zb_tab_base, x
    jmp @tem_quadro
@parado_lado:
    lda anim_timer
    and #%00111100          ; tique: 4 quadros a cada 64 (~1 segundo)
    bne @sem_tique
    lda #ZB_Q_TIQUE
    jmp @tem_quadro
@sem_tique:
    lda #ZB_Q_PARADO
    jmp @tem_quadro

@andando:                   ; correndo: passo A na 1a metade do ciclo, B na 2a
    lda zb_cont
    cmp #ZB_PASSO
    bcc @passo_a
    lda zb_tab_base, x
    clc
    adc #$06                ; quadro B = o proximo da tabela
    jmp @tem_quadro
@passo_a:
    lda zb_tab_base, x      ; quadro A desta direcao
@tem_quadro:
    sta zb_idx              ; inicio do quadro na tabela (quadro * 6)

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
; mascarado_draw: escreve os 4 sprites (2x2) do mascarado parado. Ele respira
; trocando de quadro a cada 32 quadros. Altera A, X.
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
    and #%00100000          ; respira a cada 32 quadros, igual ao idle do personagem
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
; ($00 = tile vazio, pedaco transparente do desenho)
zb_tab_tile:
    .byte $2A, $2B, $3A, $3B, $70, $71      ; 0: baixo A
    .byte $2A, $2B, $72, $3B, $73, $74      ; 1: baixo B
    .byte $2C, $2D, $3C, $3D, $70, $71      ; 2: cima A
    .byte $2C, $2D, $75, $3D, $73, $74      ; 3: cima B
    .byte $2E, $2F, $3E, $3F, $76, $77      ; 4: andando de lado A (passo)
    .byte $2E, $2F, $3E, $3F, $07, $08      ; 5: andando de lado B (em pe)
    .byte $2E, $2F, $3E, $3F, $07, $08      ; 6: parado de lado (em pe)
    .byte $09, $0A, $3E, $3F, $07, $08      ; 7: tique (a cabeca da um tranco pra tras)
ZB_Q_PARADO = 6*6
ZB_Q_TIQUE  = 7*6

; por direcao (DIR_DOWN, DIR_UP, DIR_RIGHT, DIR_LEFT):
zb_tab_base:  .byte 0*6, 2*6, 4*6, 4*6       ; quadro A da direcao (a esquerda usa o da direita...)
zb_tab_attr:  .byte IN_PALETA, IN_PALETA, IN_PALETA, IN_PALETA | $40   ; ...espelhado

.segment "CODE"
