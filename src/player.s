; =============================================================================
;  player.s - movimento, ataque e desenho do personagem
; =============================================================================
.segment "CODE"

; =============================================================================
; update_player: ataque e movimento
; =============================================================================
.proc update_player
    inc anim_timer          ; relogio das animacoes (da a volta em 255)

    ; --- ataque em andamento? enquanto ataca, nao anda ---
    lda attack_timer
    beq @check_attack
    dec attack_timer
    rts

@check_attack:
    ; apertou A agora? (solto no quadro anterior, apertado neste)
    lda pad1
    and #BTN_A
    beq @move
    lda pad1_old
    and #BTN_A
    bne @move
    lda #ATTACK_FRAMES
    sta attack_timer
    lda #0
    sta moving
    lda #SFX_MACHADO        ; "vuuush" do golpe (musica.s). Altera A, X, Y
    jmp sfx_toca            ; (tail call: o rts de la volta a quem chamou)

@move:
    lda #0
    sta moving

    ; --- cima ---
    lda pad1
    and #BTN_UP
    beq @not_up
    lda #DIR_UP
    sta player_dir
    lda #1
    sta moving
    lda player_y
    cmp #MIN_Y+1            ; y <= MIN_Y ? entao nao sobe mais
    bcc @not_up
    lda player_x            ; testa a posicao (x, y-1)
    sta test_x
    ldy player_y
    dey
    sty test_y
    jsr box_solid
    bcc @up_ok
    jsr assist_x            ; parede: tenta deslizar pra abertura mais perto
    jmp @not_up
@up_ok:
    dec player_y
@not_up:

    ; --- baixo ---
    lda pad1
    and #BTN_DOWN
    beq @not_down
    lda #DIR_DOWN
    sta player_dir
    lda #1
    sta moving
    lda player_y
    cmp #MAX_Y              ; y >= MAX_Y ? entao nao desce mais
    bcs @not_down
    lda player_x            ; testa a posicao (x, y+1)
    sta test_x
    ldy player_y
    iny
    sty test_y
    jsr box_solid
    bcc @down_ok
    jsr assist_x
    jmp @not_down
@down_ok:
    inc player_y
@not_down:

    ; --- esquerda ---
    lda pad1
    and #BTN_LEFT
    beq @not_left
    lda #DIR_LEFT
    sta player_dir
    lda #1
    sta moving
    lda player_x
    cmp #MIN_X+1
    bcc @not_left
    ldx player_x            ; testa a posicao (x-1, y)
    dex
    stx test_x
    lda player_y
    sta test_y
    jsr box_solid
    bcc @left_ok
    jsr assist_y
    jmp @not_left
@left_ok:
    dec player_x
@not_left:

    ; --- direita ---
    lda pad1
    and #BTN_RIGHT
    beq @not_right
    lda #DIR_RIGHT
    sta player_dir
    lda #1
    sta moving
    lda player_x
    cmp #MAX_X
    bcs @not_right
    ldx player_x            ; testa a posicao (x+1, y)
    inx
    stx test_x
    lda player_y
    sta test_y
    jsr box_solid
    bcc @right_ok
    jsr assist_y
    jmp @not_right
@right_ok:
    inc player_x
@not_right:
    rts
.endproc

; =============================================================================
; draw_player: escolhe o quadro e escreve os 4 sprites na OAM ($0200-$020F)
;
;   sprite 0 = cima/esquerda   sprite 1 = cima/direita
;   sprite 2 = baixo/esquerda  sprite 3 = baixo/direita
; =============================================================================
.proc draw_player
    ldx player_dir          ; X = direcao (indice das tabelas abaixo)

    ; --- escolhe o tile de cima/esquerda do quadro ---
    lda attack_timer
    beq @not_attacking
    lda tiles_attack, x
    jmp @got_tile

@not_attacking:
    lda moving
    beq @idle
    lda anim_timer
    and #%00001000          ; troca o passo a cada 8 quadros
    bne @walk2
    lda tiles_walk1, x
    jmp @got_tile
@walk2:
    lda tiles_walk2, x
    jmp @got_tile

@idle:
    lda anim_timer
    and #%00100000          ; respira a cada 32 quadros
    bne @idle2
    lda tiles_idle1, x
    jmp @got_tile
@idle2:
    lda tiles_idle2, x

@got_tile:
    sta tile_base
    lda attr_by_dir, x      ; paleta 0, espelhado so pra esquerda
    sta attr_tmp

    ; --- Y dos 4 sprites ---
    lda player_y
    sta OAM+0
    sta OAM+4
    clc
    adc #8
    sta OAM+8
    sta OAM+12

    ; --- X dos 4 sprites ---
    lda player_x
    sta OAM+3
    sta OAM+11
    clc
    adc #8
    sta OAM+7
    sta OAM+15

    ; --- atributos ---
    lda attr_tmp
    sta OAM+2
    sta OAM+6
    sta OAM+10
    sta OAM+14

    ; --- tiles ---
    ; normal:     esq = T,   dir = T+1   (e +$10 embaixo)
    ; espelhado:  esq = T+1, dir = T     (o desenho inteiro vira)
    lda attr_tmp
    bne @flipped

    lda tile_base
    sta OAM+1               ; cima/esq  = T
    clc
    adc #$01
    sta OAM+5               ; cima/dir  = T+1
    clc
    adc #$0F
    sta OAM+9               ; baixo/esq = T+$10
    clc
    adc #$01
    sta OAM+13              ; baixo/dir = T+$11
    rts

@flipped:
    lda tile_base
    sta OAM+5               ; cima/dir  = T
    clc
    adc #$01
    sta OAM+1               ; cima/esq  = T+1
    clc
    adc #$0F
    sta OAM+13              ; baixo/dir = T+$10
    clc
    adc #$01
    sta OAM+9               ; baixo/esq = T+$11
    rts
.endproc

.segment "RODATA"

; quadros do personagem: tile de cima/esquerda, por direcao
;                 baixo  cima   dir    esq (= dir espelhado)
tiles_walk1:  .byte $80,   $84,   $88,   $88
tiles_walk2:  .byte $82,   $86,   $8A,   $8A
tiles_idle1:  .byte $8C,   $A6,   $AA,   $AA
tiles_idle2:  .byte $8E,   $A8,   $AC,   $AC
tiles_attack: .byte $A0,   $A2,   $A4,   $A4
; atributo: bits 0-1 = paleta de sprite (0) | bit 6 = espelha na horizontal
attr_by_dir:  .byte $00,   $00,   $00,   $40
