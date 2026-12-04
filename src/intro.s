; =============================================================================
;  intro.s - telas de aviso: fundo preto com texto, por 2 segundos
;
;  O QUE FAZ
;    hospital_tela  "O HOSPITAL"          chamada por start_game (main.s), depois
;                                         do START na tela inicial e antes da 1a sala.
;    rua_tela       "A RUA" / "EM BREVE"  chamada por vitoria_tela (vitoria.s), depois
;                                         do START na tela de vitoria. Quando a fase da
;                                         rua existir, e so tirar o "EM BREVE" e carregar
;                                         a 1a sala da rua depois dela.
;
;    As duas usam tela_aviso: mostra o texto por AVISO_QUADROS quadros (ou ate o jogador
;    apertar START/A para pular) e VOLTA (rts) com a renderizacao DESLIGADA. Quem chama
;    monta a proxima tela e religa.
;
;  FONTE: letras A-Z = tiles $10-$29 do Rooms.chr. Reaproveita a macro TEXTO e a rotina
;  morte_texto de morte.s. So A-Z, 0-9, ':' e espaco (sem acento nem ponto).
;  Para mudar um texto: troque a string em TEXTO "..." la embaixo e ajuste a coluna
;  (INTRO_POS linha, coluna) para centralizar: (32 - tamanho) / 2.
;  Para criar uma tela nova: copie hospital_tela e faca uma lista de textos nova.
; =============================================================================

.define INTRO_POS(lin, col) ($2000 + (lin) * 32 + (col))

AVISO_QUADROS = 120         ; quanto tempo a tela fica (120 quadros = 2 segundos a 60 fps)

.segment "ZEROPAGE"
aviso_ptr:  .res 2          ; texto atual da lista de textos da tela

.segment "CODE"

; =============================================================================
; hospital_tela: "O HOSPITAL" (e "MODO TESTE" embaixo, se modo_teste = 1).
; Volta com a tela desligada.
; =============================================================================
.proc hospital_tela
    lda modo_teste
    bne @teste
    lda #<intro_txts_hospital
    ldx #>intro_txts_hospital
    jmp tela_aviso          ; (tail call: o rts de la volta a quem chamou)
@teste:
    lda #<intro_txts_hospital_teste
    ldx #>intro_txts_hospital_teste
    jmp tela_aviso
.endproc

; =============================================================================
; rua_tela: "A RUA" / "EM BREVE". Volta com a tela desligada.
; =============================================================================
.proc rua_tela
    lda #<intro_txts_rua
    ldx #>intro_txts_rua
    jmp tela_aviso
.endproc

; =============================================================================
; tela_aviso: tela preta com textos, por AVISO_QUADROS quadros (ou ate START/A).
;   Entrada: A = byte baixo, X = byte alto da lista de textos. A lista e uma
;   sequencia de textos no formato de morte_texto (endereco na PPU, tiles, $FF)
;   e termina com um byte $00.
;   Sai com a renderizacao DESLIGADA. Altera A, X, Y.
; =============================================================================
.proc tela_aviso
    sta aviso_ptr
    stx aviso_ptr+1

    ; --- desliga NMI e tela: so assim da pra escrever a nametable inteira ---
    lda #$00
    sta $2000
    sta $2001
    sta fog_count           ; descarta tiles da nevoa que estavam na fila
    sta hud_dirty           ; e o HUD pendente

    ; --- esconde os 64 sprites (Y = $FF) e manda a OAM ja vazia pra PPU ---
    lda #$FF
    ldx #$00
@oam:
    sta OAM, x
    inx
    bne @oam
    lda #$00
    sta $2003
    lda #>OAM
    sta $4014

    ; --- paleta: fundo preto, letras brancas ---
    lda #<intro_paleta
    sta ptr
    lda #>intro_paleta
    sta ptr+1
    jsr load_palette

    ; --- limpa a nametable 0 inteira (tiles e atributos = 0) ---
    lda $2002
    lda #$20
    sta $2006
    lda #$00
    sta $2006
    ldx #$04                ; 4 x 256 = 1024 bytes
    ldy #$00
@limpa:
    sta $2007
    iny
    bne @limpa
    dex
    bne @limpa

    ; --- textos da lista, ate o byte $00 (o endereco na PPU nunca comeca com $00) ---
@texto:
    ldy #0
    lda (aviso_ptr), y
    beq @textos_ok          ; $00: acabou a lista
    lda aviso_ptr
    sta ptr
    lda aviso_ptr+1
    sta ptr+1
    jsr morte_texto         ; escreve; volta com Y = posicao do $FF deste texto
    iny                     ; Y <- tamanho do texto inteiro (com o $FF)
    tya
    clc
    adc aviso_ptr           ; aviso_ptr <- proximo texto da lista
    sta aviso_ptr
    bcc @texto
    inc aviso_ptr+1
    jmp @texto
@textos_ok:

    ; --- religa a tela no proximo vblank (fundo no Rooms.chr, onde esta a fonte) ---
    bit $2002
@vblank:
    bit $2002
    bpl @vblank
    lda #$00
    sta $2005
    sta $2005
    lda #PPUMASK_ON
    sta $2001
    lda #PPUCTRL_GAME
    sta $2000

    ; --- espera AVISO_QUADROS quadros, ou que o jogador aperte START/A para pular ---
    ; O contador fica em Y: read_controller usa X (e devolve X = 0), entao com X a
    ; contagem nunca acabava.
    ldy #AVISO_QUADROS
@espera:
    lda nmi_ready
    beq @espera
    lda #0
    sta nmi_ready
    jsr read_controller     ; altera A e X. Y intacto
    lda pad1
    and #(BTN_START | BTN_A)
    beq @nao_pulou          ; nada apertado: continua contando
    lda pad1_old
    and #(BTN_START | BTN_A)
    beq @fim                ; apertou AGORA (nao estava apertado antes): pula
@nao_pulou:
    dey
    bne @espera

@fim:
    ; --- desliga a tela de novo: quem chamou monta a proxima e religa ---
    lda #$00
    sta $2000
    sta $2001
    rts
.endproc

.segment "RODATA"

; paleta: fundo preto, cor 2 da paleta 0 = branco (as letras usam a cor 2)
intro_paleta:
    .byte $0F, $0F, $30, $0F,   $0F, $0F, $30, $0F,   $0F, $0F, $30, $0F,   $0F, $0F, $30, $0F
    .byte $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F

; ---- listas de textos de cada tela (terminam com $00) ----
intro_txts_hospital:
    .dbyt INTRO_POS(14, 11)                     ; "O HOSPITAL" = 10 letras: coluna (32 - 10) / 2 = 11
    TEXTO "O HOSPITAL"
    .byte $FF
    .byte $00

intro_txts_hospital_teste:                      ; o mesmo, com o aviso do modo de teste embaixo
    .dbyt INTRO_POS(14, 11)
    TEXTO "O HOSPITAL"
    .byte $FF
    .dbyt INTRO_POS(18, 11)                     ; "MODO TESTE" = 10 letras: coluna 11
    TEXTO "MODO TESTE"
    .byte $FF
    .byte $00

intro_txts_rua:
    .dbyt INTRO_POS(13, 13)                     ; "A RUA" = 5 letras: coluna 13
    TEXTO "A RUA"
    .byte $FF
    .dbyt INTRO_POS(16, 12)                     ; "EM BREVE" = 8 letras: coluna 12
    TEXTO "EM BREVE"
    .byte $FF
    .byte $00

.segment "CODE"
