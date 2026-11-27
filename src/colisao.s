; =============================================================================
;  colisao.s - colisao do personagem com as paredes da sala
;
;  A sala e a propria nametable (32x30 tiles de 8x8) que ja esta na ROM.
;  Regra: tile >= SOLID_TILE e parede. map_ptr aponta pra nametable da
;  sala atual (configurado em start_game).
; =============================================================================
.segment "CODE"

; =============================================================================
; tile_solid: o pixel (col_x, col_y) esta dentro de um tile solido?
;   saida: carry = 1 se solido, carry = 0 se livre
;   nao altera col_x / col_y
;
;   indice na nametable = (col_y / 8) * 32 + (col_x / 8)
;                       = (col_y AND $F8) * 4 + (col_x / 8)
; =============================================================================
.proc tile_solid
    ; --- (col_y AND $F8) * 4 -> col_ptr (16 bits) ---
    lda col_y
    and #%11111000
    sta col_ptr
    lda #0
    asl col_ptr
    rol a
    asl col_ptr
    rol a
    sta col_ptr+1           ; byte alto da linha

    ; --- + col_x / 8 (os 5 bits de baixo de col_ptr estao zerados) ---
    lda col_x
    lsr a
    lsr a
    lsr a
    ora col_ptr

    ; --- + endereco da sala ---
    clc
    adc map_ptr
    sta col_ptr
    lda col_ptr+1
    adc map_ptr+1
    sta col_ptr+1

    ; --- le o tile e compara: cmp deixa carry = 1 se tile >= SOLID_TILE ---
    ldy #0
    lda (col_ptr), y
    cmp #SOLID_TILE
    rts
.endproc

; =============================================================================
; box_solid: se o personagem estivesse em (test_x, test_y), a hitbox dele
;            encostaria numa parede?
;   saida: carry = 1 se bate, carry = 0 se pode ficar ali
;
;   Testa os 4 cantos da hitbox. Isso basta porque as paredes sao blocos
;   de 16x16 alinhados e a hitbox tem menos de 16 pixels.
; =============================================================================
.proc box_solid
    ; cima/esquerda
    lda test_x
    clc
    adc #HIT_LEFT
    sta col_x
    lda test_y
    clc
    adc #HIT_TOP
    sta col_y
    jsr tile_solid
    bcs @done

    ; cima/direita
    lda test_x
    clc
    adc #HIT_RIGHT
    sta col_x
    jsr tile_solid
    bcs @done

    ; baixo/direita
    lda test_y
    clc
    adc #HIT_BOTTOM
    sta col_y
    jsr tile_solid
    bcs @done

    ; baixo/esquerda
    lda test_x
    clc
    adc #HIT_LEFT
    sta col_x
    jsr tile_solid
@done:
    rts
.endproc

; =============================================================================
; Empurrao de quina: o personagem tentou andar e bateu na parede. Se existe
; uma abertura a ate ASSIST pixels pro lado, ele desliza 1 pixel na direcao
; dela. Repetindo a cada quadro, ele se alinha sozinho com o corredor e entra.
; Sem isso, a hitbox de 12 px so entra num corredor de 16 px se estiver
; alinhada com no maximo 4 px de erro.
; =============================================================================

; -----------------------------------------------------------------------------
; assist_x: bloqueado andando pra cima/baixo. Entrada: test_y = Y que tentou.
;           Procura X livre em player_x +-1, +-2, ... +-ASSIST.
; -----------------------------------------------------------------------------
.proc assist_x
    ldx #1
@loop:
    stx assist_d
    txa                     ; testa player_x + d
    clc
    adc player_x
    sta test_x
    jsr box_solid           ; nao altera X nem test_y
    bcc @go_right
    lda player_x            ; testa player_x - d
    sec
    sbc assist_d
    sta test_x
    jsr box_solid
    bcc @go_left
    ldx assist_d
    inx
    cpx #ASSIST+1
    bne @loop
    rts                     ; nenhuma abertura perto: fica parado

@go_right:
    ldx player_x            ; so desliza se o pixel do lado estiver livre
    inx
    stx test_x
    lda player_y
    sta test_y
    jsr box_solid
    bcs @done
    inc player_x
@done:
    rts

@go_left:
    ldx player_x
    dex
    stx test_x
    lda player_y
    sta test_y
    jsr box_solid
    bcs @done
    dec player_x
    rts
.endproc

; -----------------------------------------------------------------------------
; assist_y: bloqueado andando pra esquerda/direita. Entrada: test_x = X que
;           tentou. Procura Y livre em player_y +-1, +-2, ... +-ASSIST.
; -----------------------------------------------------------------------------
.proc assist_y
    ldx #1
@loop:
    stx assist_d
    txa                     ; testa player_y + d
    clc
    adc player_y
    sta test_y
    jsr box_solid           ; nao altera X nem test_x
    bcc @go_down
    lda player_y            ; testa player_y - d
    sec
    sbc assist_d
    sta test_y
    jsr box_solid
    bcc @go_up
    ldx assist_d
    inx
    cpx #ASSIST+1
    bne @loop
    rts

@go_down:
    ldy player_y
    iny
    sty test_y
    lda player_x
    sta test_x
    jsr box_solid
    bcs @done
    inc player_y
@done:
    rts

@go_up:
    ldy player_y
    dey
    sty test_y
    lda player_x
    sta test_x
    jsr box_solid
    bcs @done
    dec player_y
    rts
.endproc
