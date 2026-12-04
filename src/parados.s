; =============================================================================
;  parados.s - os inimigos PARADOS (mascarados)
;
;  O QUE FAZ
;    - Cada mascarado fica parado num lugar fixo de uma sala, respirando (2 quadros,
;      a cada 32). Todos usam o mesmo desenho e a paleta 2 (IN_PALETA, inimigos.s).
;    - Fica ESCONDIDO NA NEVOA: so aparece quando o personagem revela o tile do meio
;      dele (e depois continua visivel, porque a nevoa nao volta).
;    - Quem morreu (ms_morto = 1, marcado pelo combate.s) nao aparece mais.
;
;  COMO CRIAR UM MASCARADO NOVO (so na tabela do fim deste arquivo)
;    1. Acrescente a sala, o X e o Y dele no fim das 3 linhas ms_tab_sala, ms_tab_x e
;       ms_tab_y (cada mascarado e uma coluna).
;    2. Suba MS_QTD em 1.
;    Se as 3 linhas nao tiverem MS_QTD valores, o make da erro e diz qual esta errada.
;
;  ONDE FICA (X, Y): canto de cima/esquerda do desenho de 16x16, em pixels. As paredes
;  sao blocos de 16x16, entao e so contar os blocos da tela (16 de largura, 15 de altura):
;     X = coluna * 16   (coluna 0 = borda da esquerda, 15 = borda da direita)
;     Y = linha  * 16   (linha 0 = HUD, linha 1 = parede de cima, 14 = parede de baixo)
;  Exemplo: o mascarado do Spawn esta na coluna 7, linha 7 -> X = 112, Y = 112.
;  Dica: pra ver todos de uma vez, desligue a nevoa (room_fog = 0 no salas.s) so pra testar.
;
;  LIMITES
;    - No jogo todo pode ter quantos quiser, mas no maximo MS_POR_SALA (8) numa mesma
;      sala: so os da sala atual usam vagas na OAM. Os que passarem de 8 numa sala nao
;      aparecem na tela (mas continuam machucando), entao nao passe de 8.
;    - O NES so mostra 8 sprites numa mesma linha horizontal da tela. Personagem,
;      machado, chave e zumbi ja podem somar 8: nao ponha 2 mascarados da mesma sala
;      na mesma altura (Y com menos de 16 de diferenca), senao eles piscam ou somem.
;
;  O QUE ALTERAR NO main.s (2 linhas):
;     .include "parados.s"         depois de .include "inimigos.s"
;     state_game:  jsr parados_update   (depois de jsr inimigos_update)
;
;  Desenho: TitleSprites.chr $26-$29, $36-$39.
;  OAM: personagem $00-$0F | machado $10-$2F | chaves $30-$4F | zumbi $50-$67 |
;       MASCARADOS $68-$E7 (8 vagas de 16 bytes, so os da sala atual)
; =============================================================================

; -----------------------------------------------------------------------------
;  CONFIGURACAO
; -----------------------------------------------------------------------------
MS_QTD       = 26           ; quantos mascarados existem no jogo todo (colunas das tabelas ms_tab_*)
MS_POR_SALA  = 8            ; quantos podem aparecer AO MESMO TEMPO numa sala (vagas na OAM)
MS_OAM       = $68          ; 1a vaga na OAM; cada vaga tem 16 bytes (4 sprites)
MS_OAM_FIM   = MS_OAM + MS_POR_SALA * 16   ; fim das vagas ($E8)
MS_TILE_A    = $26          ; quadro A (2x2: T, T+1, T+$10, T+$11)
MS_TILE_B    = $28          ; quadro B (respira: o corpo desce 1 pixel)
MS_VISTO_BYTES = (MS_QTD + 7) / 8   ; bytes de ms_visto (1 bit por mascarado)

; -----------------------------------------------------------------------------
;  Variaveis na Zero Page
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
ms_morto:   .res MS_QTD     ; 1 = esse mascarado morreu (combate.s marca, combate_init zera)
ms_i:       .res 1          ; mascarado sendo desenhado (coluna das tabelas)
ms_oam:     .res 1          ; byte da OAM dele
ms_tmp:     .res 1
ms_visto:   .res MS_VISTO_BYTES     ; 1 bit por mascarado: 1 = ja apareceu (o susto nao repete)

.segment "CODE"

; =============================================================================
; parados_update: chamado todo quadro, depois de inimigos_update. Desenha os
; mascarados vivos e ja revelados DESTA sala, um em cada vaga da OAM (a 1a vaga e
; MS_OAM, a proxima 16 bytes depois...), e esconde as vagas que sobraram.
; Assim a OAM so precisa de vagas pra uma sala (MS_POR_SALA), nao pro jogo todo.
; Altera A, X, Y.
; =============================================================================
.proc parados_update
    lda #0
    sta ms_i
    lda #MS_OAM
    sta ms_oam              ; proxima vaga livre na OAM
@cada:
    lda ms_oam
    cmp #MS_OAM_FIM
    bcs @esconde            ; acabaram as vagas: os outros desta sala nao aparecem
    ldx ms_i
    lda ms_tab_sala, x
    cmp room
    bne @prox               ; e de outra sala: nao usa vaga
    lda ms_morto, x
    bne @prox               ; morreu
    lda ms_tab_x, x         ; tile do meio: coluna = (x + 8) / 8
    clc
    adc #8
    lsr a
    lsr a
    lsr a
    sta ms_tmp
    lda ms_tab_y, x         ; linha = (y + 8) / 8
    clc
    adc #8
    lsr a
    lsr a
    lsr a
    ldx ms_tmp
    jsr in_revelado         ; C = 1 se a nevoa ja revelou (inimigos.s). Altera A, X, Y
    bcc @prox               ; ainda na nevoa: nao usa vaga
    jsr ms_susto            ; 1a vez que aparece? toca o susto
    jsr ms_desenha          ; desenha na vaga ms_oam
    lda ms_oam              ; proxima vaga: 16 bytes adiante
    clc
    adc #16
    sta ms_oam
@prox:
    inc ms_i
    lda ms_i
    cmp #MS_QTD
    bne @cada

    ; --- esconde as vagas que sobraram (de ms_oam ate MS_OAM_FIM) ---
@esconde:
    ldx ms_oam
@vaga:
    cpx #MS_OAM_FIM
    bcs @fim
    lda #$FF                ; Y = $FF: fora da tela
    sta OAM+0, x
    sta OAM+4, x
    sta OAM+8, x
    sta OAM+12, x
    txa
    clc
    adc #16
    tax
    jmp @vaga
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  ms_susto: se o mascarado ms_i ainda nao tinha aparecido, marca e toca o susto.
;  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc ms_susto
    lda ms_i
    lsr a
    lsr a
    lsr a
    tay                     ; Y <- byte de ms_visto (ms_i / 8)
    lda ms_i
    and #%00000111
    tax                     ; X <- bit dentro do byte (ms_i mod 8)
    lda ms_bit, x
    and ms_visto, y
    bne @ja_visto
    lda ms_bit, x
    ora ms_visto, y
    sta ms_visto, y
    lda #SFX_MASCARADO      ; musica.s
    jmp sfx_toca
@ja_visto:
    rts
.endproc

; -----------------------------------------------------------------------------
;  ms_desenha: escreve os 4 sprites (2x2) do mascarado ms_i em OAM + ms_oam.
;  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc ms_desenha
    ldy ms_i
    ldx ms_oam

    lda ms_tab_y, y         ; --- Y ---
    sta OAM+0, x
    sta OAM+4, x
    clc
    adc #8
    sta OAM+8, x
    sta OAM+12, x

    lda ms_tab_x, y         ; --- X ---
    sta OAM+3, x
    sta OAM+11, x
    clc
    adc #8
    sta OAM+7, x
    sta OAM+15, x

    lda #IN_PALETA          ; --- atributo: paleta 2 (inimigos.s) ---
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
;  TABELA DOS MASCARADOS (fica na ROM). Cada COLUNA e um mascarado: 0, 1, 2...
;  Para criar um: acrescente sala, X e Y no fim das 3 linhas e suba MS_QTD.
;  Para mover um: some ou tire 16 do X (1 bloco pro lado) ou do Y (1 bloco pra cima/baixo).
; -----------------------------------------------------------------------------
.segment "RODATA"

; A 2a linha de cada tabela continua a 1a (mascarados 7 a 11).
;                   0           1             2             3                4                5              6
;                   Spawn       Quarto 2      Quarto 2      Enfermaria       Enfermaria       Maquinas       Maquinas
;                   7             8             9              10             11
;                   Quarto 2      Quarto 2      Recepcao       Recepcao       Recepcao
;                   12            13            14
;                   Spawn         Spawn         Spawn      (sala "QUARTO I": porta cima, centro-dir, canto inf-esq)
;                   15            16            17             18
;                   Maquinas      Maquinas      Maquinas       Maquinas   (dir-alto, "HE SEES YOU", "HA HA", "FIGHT BACK")
;                   19            20            21             22
;                   Enfermaria    Enfermaria    Enfermaria     Enfermaria (cama de cima, meio-esq, armario esq, armario do meio)
;                   23            24            25
;                   Recepcao      Recepcao      Recepcao   (corredor azul de cima, meio-esq, baixo-esq)
ms_tab_sala:  .byte ROOM_SPAWN, ROOM_QUARTO2, ROOM_QUARTO2, ROOM_ENFERMARIA, ROOM_ENFERMARIA, ROOM_MAQUINAS, ROOM_MAQUINAS
              .byte ROOM_QUARTO2, ROOM_QUARTO2, ROOM_RECEPCAO, ROOM_RECEPCAO, ROOM_RECEPCAO
              .byte ROOM_SPAWN,   ROOM_SPAWN,   ROOM_SPAWN
              .byte ROOM_MAQUINAS, ROOM_MAQUINAS, ROOM_MAQUINAS, ROOM_MAQUINAS
              .byte ROOM_ENFERMARIA, ROOM_ENFERMARIA, ROOM_ENFERMARIA, ROOM_ENFERMARIA
              .byte ROOM_RECEPCAO, ROOM_RECEPCAO, ROOM_RECEPCAO
ms_tab_x:     .byte 112,        144,          112,          224,             176,             180,           70
              .byte 208,          144,          111,           64,            224
              .byte 128,          159,          66
              .byte 224,          160,          99,            224
              .byte 47,           64,           64,            144
              .byte 47,           96,           59
ms_tab_y:     .byte 112,        142,          175,          48,              207,             31,            63
              .byte 56,           108,          93,            141,           161
              .byte 49,           112,          208
              .byte 66,           144,          160,           160
              .byte 32,           96,           128,           160
              .byte 32,           145,          177
ms_tab_fim:

ms_bit:       .byte $01, $02, $04, $08, $10, $20, $40, $80   ; bit de cada mascarado em ms_visto

; Trava de compilacao: as 3 linhas precisam ter MS_QTD valores cada.
.assert (ms_tab_x - ms_tab_sala) = MS_QTD, error, "parados.s: ms_tab_sala precisa ter MS_QTD valores"
.assert (ms_tab_y - ms_tab_x) = MS_QTD, error, "parados.s: ms_tab_x precisa ter MS_QTD valores"
.assert (ms_tab_fim - ms_tab_y) = MS_QTD, error, "parados.s: ms_tab_y precisa ter MS_QTD valores"
.assert MS_QTD >= 1, error, "parados.s: precisa ter pelo menos 1 mascarado"
.assert MS_OAM_FIM <= $100, error, "parados.s: as MS_POR_SALA vagas nao cabem na OAM"
.segment "CODE"