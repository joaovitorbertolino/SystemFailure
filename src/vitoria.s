; =============================================================================
;  vitoria.s - tela de vitoria (o jogador saiu pela porta vermelha da Recepcao)
;
;  O QUE FAZ
;    Chamada por check_doors (salas.s) quando o jogador atravessa uma porta cujo
;    destino e o numero sentinela ROOM_VITORIA. Apaga a sala, esconde os sprites
;    e escreve, no fundo preto:
;          VOCE ESCAPOU DO HOSPITAL   (verde,  linha 10)
;          PONTOS: 000000             (branco, linha 15)
;    A fanfarra da vitoria (MUS_VITORIA) toca limpa e vai se corrompendo ate desmoronar
;    e cortar (a corrupcao esta escrita nas notas, em tools/musica/compor.py). Quando ela
;    acaba (MUS_VITORIA_QUADROS quadros), passa sozinha para a tela "A RUA" / "EM BREVE"
;    por 2 segundos (rua_tela, em intro.s) e recomeca o jogo do zero pelo reset (main.s),
;    que volta para a tela inicial. Nenhum botao pula esta tela.
;
;  FONTE: as letras A-Z sao os tiles $10-$29 do Rooms.chr (pattern table do fundo
;  no jogo), os digitos sao $2A-$33 (HUD_TILE_0) e ':' e $34. As letras usam a cor
;  2 da paleta. Reaproveita a macro TEXTO e a rotina morte_texto de morte.s.
;  Para mudar um texto: troque a string em TEXTO "..." la embaixo (so A-Z, 0-9, ':'
;  e espaco) e ajuste a coluna (VITORIA_POS linha, coluna) para continuar
;  centralizado: (32 - tamanho) / 2.
; =============================================================================

; posicao na nametable 0 ($2000) de um texto: linha (0 a 29) e coluna (0 a 31)
.define VITORIA_POS(lin, col) ($2000 + (lin) * 32 + (col))

.segment "ZEROPAGE"
vit_tempo:  .res 2          ; quadros que faltam para a musica corrompida acabar (16 bits)

.segment "CODE"

; =============================================================================
; vitoria_tela: monta a tela de vitoria, espera a musica corromper ate o fim,
; mostra "A RUA" e reinicia o jogo. Nao volta.
; =============================================================================
.proc vitoria_tela
    lda #MUS_VITORIA        ; a fanfarra, que vai se corrompendo ate sumir (compor.py)
    jsr musica_toca
    ; --- desliga NMI e tela: so assim da pra escrever a nametable inteira ---
    lda #$00
    sta $2000
    sta $2001
    sta fog_count           ; descarta tiles da nevoa que estavam na fila
    sta hud_dirty           ; e o HUD pendente (senao o NMI escreveria por cima)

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

    ; --- paleta da tela de vitoria ---
    lda #<vitoria_paleta
    sta ptr
    lda #>vitoria_paleta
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

    ; --- atributos das linhas 8 a 11: linhas 10-11 na paleta 1 (verde) ---
    lda #>($23C0 + 2*8)     ; linha de atributos 2 = linhas de tiles 8 a 11
    sta $2006
    lda #<($23C0 + 2*8)
    sta $2006
    lda #%01010000          ; quadrados de baixo (linhas 10-11) = paleta 1, de cima = paleta 0
    ldx #8
@attr:
    sta $2007
    dex
    bne @attr

    ; --- textos (reaproveita morte_texto de morte.s) ---
    lda #<vitoria_txt_venceu
    sta ptr
    lda #>vitoria_txt_venceu
    sta ptr+1
    jsr morte_texto

    lda #<vitoria_txt_pontos
    sta ptr
    lda #>vitoria_txt_pontos
    sta ptr+1
    jsr morte_texto         ; deixa o endereco da PPU logo depois de "PONTOS: "
    ldx #$00
@digito:
    lda score, x            ; pontos da partida (1 digito por byte, o mais alto primeiro)
    clc
    adc #HUD_TILE_0
    sta $2007
    inx
    cpx #HUD_DIGITS
    bne @digito

    ; --- religa a tela no proximo vblank ---
    bit $2002
@vblank:
    bit $2002
    bpl @vblank
    lda #$00
    sta $2005
    sta $2005
    lda #PPUMASK_ON
    sta $2001
    lda #PPUCTRL_GAME       ; NMI ligado + fundo no Rooms.chr (onde esta a fonte)
    sta $2000

    ; --- espera a musica corromper ate o fim: MUS_VITORIA_QUADROS quadros (gerado pelo
    ;     compor.py). Passa sozinho, sem botao. Contador de 16 bits: passa de 255.
    lda #<MUS_VITORIA_QUADROS
    sta vit_tempo
    lda #>MUS_VITORIA_QUADROS
    sta vit_tempo+1
@espera:
    lda nmi_ready
    beq @espera
    lda #0
    sta nmi_ready
    lda vit_tempo           ; vit_tempo <- vit_tempo - 1 (16 bits)
    bne :+
    dec vit_tempo+1
:   dec vit_tempo
    lda vit_tempo
    ora vit_tempo+1
    bne @espera             ; ainda nao chegou a 0
    jsr musica_para         ; garante o silencio antes da proxima tela
    jsr rua_tela            ; "A RUA" / "EM BREVE" por 2 segundos (intro.s)
    jmp reset               ; jogo novo, desde a tela inicial
.endproc

.segment "RODATA"

; paleta: fundo preto. Paleta 0 = letras brancas, paleta 1 = letras verdes (cor 2)
vitoria_paleta:
    .byte $0F, $0F, $30, $0F,   $0F, $0F, $2A, $0F,   $0F, $0F, $30, $0F,   $0F, $0F, $30, $0F
    .byte $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F,   $0F, $0F, $0F, $0F

vitoria_txt_venceu:                             ; 24 letras: coluna (32 - 24) / 2 = 4
    .dbyt VITORIA_POS(10, 4)
    TEXTO "VOCE ESCAPOU DO HOSPITAL"
    .byte $FF
vitoria_txt_pontos:                             ; 8 + 6 digitos = 14: coluna 9
    .dbyt VITORIA_POS(15, 9)
    TEXTO "PONTOS: "
    .byte $FF

.segment "CODE"
