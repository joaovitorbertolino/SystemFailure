; =============================================================================
;  hud.s - informacoes da linha de cima: vida, itens e pontos
;
;  A linha 0 da nametable de cada sala ja tem o desenho do HUD. Aqui a parte
;  que muda (colunas 11 a 31) e montada em hud_buf a partir das variaveis
;  e mandada pra PPU:
;    col 11-13  coracoes      HUD_HEART_FULL / HUD_HEART_EMPTY
;    col 15     chave verde     (hud_room_setup forca a paleta verde nessa coluna)
;    col 17     chave vermelha  (hud_room_setup forca a paleta vermelha; no codigo: ITEM_KEY_BLUE)
;    col 19     machado
;    col 22-25  "PTS:"
;    col 26-31  pontos, 6 digitos
;
;  Pra usar no resto do jogo (todas terminam atualizando o HUD):
;    hud_damage       perde 1 de vida (para em 0)
;    hud_heal         ganha 1 de vida (para em HP_MAX)
;    hud_give_item    A = ITEM_* : o personagem ganhou o item
;    hud_add_score    A = pontos (0 a 255) somados ao placar
;
;  Como a PPU so pode ser escrita no vblank, hud_build so monta hud_buf e
;  liga hud_dirty. O NMI chama hud_flush, que copia os 21 tiles.
; =============================================================================
.segment "CODE"

; =============================================================================
; hud_init: comeco do jogo. Vida cheia, sem itens, 0 pontos.
; =============================================================================
.proc hud_init
    lda #HP_MAX
    sta hp
    lda #0
    sta items
    ldx #HUD_DIGITS-1
@zera:
    sta score, x
    dex
    bpl @zera
    ; nao chama hud_build: a tela ainda e a inicial. load_room desenha o HUD.
    rts
.endproc

; =============================================================================
; hud_damage / hud_heal: muda a vida em 1 (sem passar de 0 nem de HP_MAX)
; =============================================================================
.proc hud_damage
    lda hp
    beq @done               ; ja esta em 0
    dec hp
@done:
    jmp hud_build
.endproc

.proc hud_heal
    lda hp
    cmp #HP_MAX
    bcs @done               ; ja esta cheio
    inc hp
@done:
    jmp hud_build
.endproc

; =============================================================================
; hud_give_item: A = ITEM_KEY_GREEN / ITEM_KEY_BLUE / ITEM_AXE
; =============================================================================
.proc hud_give_item
    ora items
    sta items
    jmp hud_build
.endproc

; =============================================================================
; hud_add_score: soma A (0 a 255) aos pontos.
;   score[0] e o digito mais alto, score[5] a unidade (cada byte = 0 a 9).
;   O 6502 do NES nao tem modo decimal, entao a conta e feita digito por
;   digito: A vira 000cdu em score_add e as duas listas sao somadas da
;   direita pra esquerda, com "vai um". Passou de 999999, fica em 999999.
; =============================================================================
.proc hud_add_score
    ; --- A -> centenas, dezenas, unidades ---
    ldx #0
@cent:
    cmp #100
    bcc @fim_cent
    sbc #100                ; carry ja e 1 (o cmp deu >=)
    inx
    bne @cent
@fim_cent:
    stx score_add+3
    ldx #0
@dez:
    cmp #10
    bcc @fim_dez
    sbc #10
    inx
    bne @dez
@fim_dez:
    stx score_add+4
    sta score_add+5
    lda #0
    sta score_add+0
    sta score_add+1
    sta score_add+2

    ; --- score = score + score_add ---
    sta score_carry         ; A = 0
    ldx #HUD_DIGITS-1
@soma:
    lda score, x
    clc
    adc score_add, x
    adc score_carry
    ldy #0                  ; vai um deste digito
    cmp #10
    bcc @ok
    sbc #10                 ; carry = 1 aqui (o cmp deu >=)
    ldy #1
@ok:
    sta score, x
    sty score_carry
    dex
    bpl @soma

    lda score_carry
    beq @fim                ; nao passou de 999999
    lda #9
    ldx #HUD_DIGITS-1
@nove:
    sta score, x
    dex
    bpl @nove
@fim:
    jmp hud_build
.endproc

; =============================================================================
; hud_build: monta hud_buf (colunas 11 a 31 da linha 0) e liga hud_dirty
; =============================================================================
.proc hud_build
    lda #0
    sta hud_dirty           ; o NMI nao le o buffer enquanto ele muda

    ; --- tudo vazio, depois preenche ---
    ldx #HUD_LEN-1
@limpa:
    lda hud_fixo, x
    sta hud_buf, x
    dex
    bpl @limpa

    ; --- coracoes ---
    ldx #0
@cor:
    cpx #HP_MAX
    beq @itens
    lda #HUD_HEART_EMPTY
    cpx hp
    bcs :+                  ; x >= hp: coracao vazio
    lda #HUD_HEART_FULL
:
    sta hud_buf + (HUD_COL_HEARTS - HUD_COL), x
    inx
    bne @cor

@itens:
    lda items
    and #ITEM_KEY_GREEN
    beq :+
    lda #HUD_TILE_KEY_G
    sta hud_buf + (HUD_COL_KEY_GREEN - HUD_COL)
:
    lda items
    and #ITEM_KEY_BLUE
    beq :+
    lda #HUD_TILE_KEY
    sta hud_buf + (HUD_COL_KEY_BLUE - HUD_COL)
:
    lda items
    and #ITEM_AXE
    beq :+
    lda #HUD_TILE_AXE
    sta hud_buf + (HUD_COL_AXE - HUD_COL)
:

    ; --- pontos: tile do digito = HUD_TILE_0 + digito ---
    ldx #HUD_DIGITS-1
@dig:
    lda score, x
    clc
    adc #HUD_TILE_0
    sta hud_buf + (HUD_COL_SCORE - HUD_COL), x
    dex
    bpl @dig

    lda #1
    sta hud_dirty           ; por ultimo: buffer pronto
    rts
.endproc

; =============================================================================
; hud_flush: copia hud_buf pra linha 0 da nametable ($2000 + HUD_COL).
;   So no vblank (NMI) ou com a tela desligada. Altera A, X.
;   Nao mexe no $2000; quem chama restaura a rolagem.
; =============================================================================
.proc hud_flush
    lda $2002               ; zera o latch do $2006
    lda #$20
    sta $2006
    lda #HUD_COL
    sta $2006
    ldx #0
@loop:
    lda hud_buf, x
    sta $2007
    inx
    cpx #HUD_LEN
    bne @loop
    lda #0
    sta hud_dirty
    rts
.endproc

; =============================================================================
; hud_room_setup: chamado por load_room com a tela desligada, logo depois de
;   copiar a nametable. Reescreve a linha 0 inteira da sala (nome da sala),
;   porque a nevoa pode ter escondido ela, e poe o HUD atualizado por cima.
; =============================================================================
.proc hud_room_setup
    lda $2002
    lda #$20
    sta $2006
    lda #$00
    sta $2006
    ldy #0
@linha0:
    lda (map_ptr), y
    sta $2007
    iny
    cpy #64
    bne @linha0

    ; --- cor das chaves: o atributo do mapa vale, menos nos 2 quadrados das chaves ---
    ; byte $23C3 (colunas 12-15): bits 3-2 = colunas 14-15 -> paleta 2 (cor 1 = verde)
    ; byte $23C4 (colunas 16-19): bits 1-0 = colunas 16-17 -> paleta 0 (cor 1 = $16 vermelho)
    lda map_ptr
    sta ptr
    lda map_ptr+1
    clc
    adc #3                  ; ptr <- ultima pagina da nametable (atributos em +$C0)
    sta ptr+1
    lda $2002
    lda #$23
    sta $2006
    lda #$C3
    sta $2006
    ldy #$C3
    lda (ptr), y
    and #%11110011
    ora #(HUD_PAL_KEY_GREEN << 2)
    sta $2007
    iny
    lda (ptr), y
    and #%11111100
    ora #HUD_PAL_KEY_RED
    sta $2007

    jsr hud_build
    jmp hud_flush
.endproc

.segment "RODATA"

; o que fica nas colunas 11 a 31 antes de por coracoes, itens e pontos
;               11   12   13   14   15   16   17   18   19   20   21
hud_fixo: .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
;               22   23   24   25   26-31 (digitos, preenchidos depois)
          .byte $1F, $23, $22, $34, $00, $00, $00, $00, $00, $00   ; "PTS:"
