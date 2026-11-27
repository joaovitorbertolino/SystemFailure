; =============================================================================
;  controle.s - leitura do controle
; =============================================================================
.segment "CODE"

; =============================================================================
; read_controller: le o controle 1 em pad1 (e guarda o anterior em pad1_old)
; =============================================================================
.proc read_controller
    lda pad1
    sta pad1_old

    lda #$01
    sta $4016
    lda #$00
    sta $4016

    ldx #$08
loop:
    lda $4016
    lsr a
    rol pad1
    dex
    bne loop
    rts
.endproc
