; =============================================================================
;  ppu.s - rotinas que copiam paletas e nametables para a PPU
;  (so chamar com a renderizacao desligada)
; =============================================================================
.segment "CODE"

; =============================================================================
; load_palette: copia 32 bytes (ptr) para $3F00
; =============================================================================
.proc load_palette
    lda $2002
    lda #$3F
    sta $2006
    lda #$00
    sta $2006
    ldy #$00
loop:
    lda (ptr), y
    sta $2007
    iny
    cpy #$20
    bne loop
    rts
.endproc

; =============================================================================
; load_sprite_palettes: copia as 4 paletas de sprite (16 bytes) para $3F10
; =============================================================================
.proc load_sprite_palettes
    lda $2002
    lda #$3F
    sta $2006
    lda #$10
    sta $2006
    ldx #$00
loop:
    lda sprite_palettes, x
    sta $2007
    inx
    cpx #$10
    bne loop
    rts
.endproc

; =============================================================================
; load_nametable: copia 1024 bytes (ptr) para $2000
; =============================================================================
.proc load_nametable
    lda $2002
    lda #$20
    sta $2006
    lda #$00
    sta $2006

    ldx #$04
    ldy #$00
loop:
    lda (ptr), y
    sta $2007
    iny
    bne loop
    inc ptr+1
    dex
    bne loop
    rts
.endproc

.segment "RODATA"

; as 4 paletas de sprite (combinadas com o grupo)
sprite_palettes:
    .byte $0F, $07, $37, $31    ; 0: personagem
    .byte $0F, $0B, $2A, $10    ; 1: inimigo parado
    .byte $0F, $06, $16, $30    ; 2: inimigo que persegue
    .byte $0F, $07, $10, $28    ; 3: itens
