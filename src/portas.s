; =============================================================================
;  portas.s - portas trancadas: o desenho muda conforme o jogador tem a chave
;
;  Duas coisas diferentes, que andam juntas:
;
;   1) A TRANCA (o que o jogo deixa fazer) fica em salas.s: a tabela room_need diz o que o
;      jogador precisa ter (bits ITEM_*) para ENTRAR em cada sala. check_doors so deixa passar
;      quem tem.
;
;   2) O DESENHO da porta (aberta ou fechada) e trocado aqui, quando o mapa vai para a tela.
;      A nametable na ROM nao muda: porta_tile recebe o tile do mapa em A e devolve o tile certo.
;
;  Cada linha da tabela porta_tab descreve UM tile de porta:
;       tile como esta no mapa | tile FECHADA | tile ABERTA | item que abre (bit ITEM_*)
;  Se o jogador TEM o item, o tile vira o da coluna ABERTA; se NAO tem, vira o da FECHADA.
;  Tiles que nao estao na tabela passam sem mudar.
;
;  Hoje so a chave VERDE tranca portas (a Sala de Maquinas). Para a chave azul, e so acrescentar
;  linhas nas 4 colunas (e subir PORTA_QTD) com ITEM_KEY_BLUE, e mudar room_need em salas.s.
;
;  Chamado por: fog_load_nametable (carga da sala), fog_reveal (tile descoberto) e
;  porta_load_nametable (sala sem nevoa).   porta_tile altera A e preserva X e Y.
; =============================================================================

; --- configuracao -----------------------------------------------------------
PORTA_PRIMEIRO = $AC        ; menor tile de porta que aparece no mapa (os de $00 a $AB passam direto)
PORTA_QTD      = 24         ; quantas linhas tem a tabela porta_tab

.segment "ZEROPAGE"
porta_x:    .res 1          ; guarda o X de quem chamou porta_tile

.segment "CODE"

; =============================================================================
; porta_tile: A = tile do mapa  ->  A = tile a desenhar.   X e Y intactos.
; =============================================================================
.proc porta_tile
    cmp #PORTA_PRIMEIRO     ; tile comum (abaixo do 1o tile de porta)? C = 0 se sim. X, Y intactos
    bcc @fim                ; sim? devolve A como esta (o caso de quase todos os tiles). A, X, Y intactos
    stx porta_x             ; guarda o X do chamador (a procura usa X como indice). A, X, Y intactos
    ldx #0                  ; X <- 0: primeira linha da tabela. A, Y intactos
@procura:
    cmp porta_tab_tile, x   ; e o tile desta linha? Z = 1 se sim. X, Y intactos
    beq @achou              ; achou. A, X, Y intactos
    inx                     ; X <- X + 1: proxima linha. A, Y intactos
    cpx #PORTA_QTD          ; passou da ultima linha? Z = 1 se sim. A, Y intactos
    bne @procura            ; ainda tem linhas? repete. A, X, Y intactos
    ldx porta_x             ; nao e tile de porta: devolve o X do chamador. A, Y intactos
    rts                     ; volta com A = tile original (A nao mudou durante a procura)
@achou:
    lda porta_tab_sem, x    ; A <- sala em que esta linha NAO troca o desenho ($FF = troca em todas). X, Y intactos
    cmp room                ; e a sala em que o jogador esta? Z = 1 se sim. X, Y intactos
    bne @troca              ; nao? segue a regra normal. A, X, Y intactos
    lda porta_tab_tile, x   ; A <- o tile como esta no mapa (sem trocar). X, Y intactos
    ldx porta_x             ; X <- X do chamador. A, Y intactos
    rts                     ; volta com A = tile original do mapa
@troca:
    lda items               ; A <- itens do jogador. X, Y intactos
    and porta_tab_item, x   ; A <- bit do item que abre esta porta, se o jogador o tem. Z = 1 se nao. X, Y intactos
    beq @fechada            ; nao tem a chave? usa o tile de porta fechada. A, X, Y intactos
    lda porta_tab_aberta, x ; A <- tile da porta ABERTA. X, Y intactos
    ldx porta_x             ; X <- X do chamador. A, Y intactos
    rts                     ; volta com A = tile aberto
@fechada:
    lda porta_tab_fechada, x ; A <- tile da porta FECHADA. X, Y intactos
    ldx porta_x             ; X <- X do chamador. A, Y intactos
@fim:
    rts                     ; volta com A = tile a desenhar
.endproc

; =============================================================================
; porta_load_nametable: como load_nametable (ppu.s), mas passa cada tile por porta_tile.
; So e usada para salas SEM nevoa (fog_room_setup); a tela inicial continua usando load_nametable.
; Entrada: ptr = nametable. A tela precisa estar desligada.
; =============================================================================
.proc porta_load_nametable
    lda $2002               ; zera o latch do $2006. X, Y intactos
    lda #$20                ; A <- $20: nametable 0. X, Y intactos
    sta $2006               ; PPU endereco (alto). A, X, Y intactos
    lda #$00                ; A <- 0. X, Y intactos
    sta $2006               ; PPU endereco (baixo) = $2000. A, X, Y intactos
    ldx #$04                ; X <- 4 paginas de 256 bytes (1024 bytes). A, Y intactos
    ldy #$00                ; Y <- 0. A, X intactos
@loop:
    lda (ptr), y            ; A <- tile do mapa. X, Y intactos
    cpx #$01                ; ultima pagina (a dos atributos)? Z = 1 se sim. A, X, Y intactos
    bne @tile               ; nao? e tile de mapa. A, X, Y intactos
    cpy #$C0                ; na ultima pagina, so os 192 primeiros bytes sao tiles; o resto e atributo. A, X intactos
    bcs @grava              ; atributo? nao passa por porta_tile. A, X, Y intactos
@tile:
    jsr porta_tile          ; A <- tile certo (aberto ou fechado). X, Y intactos
@grava:
    sta $2007               ; manda para a PPU. A, X, Y intactos
    iny                     ; Y <- Y + 1. A, X intactos
    bne @loop               ; repete 256 vezes. A, X, Y intactos
    inc ptr+1               ; proxima pagina do mapa. A, X, Y intactos
    dex                     ; X <- X - 1. A, Y intactos
    bne @loop               ; ainda faltam paginas? repete. A, X, Y intactos
    rts                     ; volta
.endproc

.segment "RODATA"

; ---- porta VERTICAL da Sala de Maquinas (lado esquerdo) e do Spawn (lado direito) ----
; ABERTA = a porta verde que ja esta no mapa. FECHADA = a porta cinza com parafusos ($4E..$7F).
; O desenho da porta tem 2 tiles de largura por 4 de altura:
;   Maquinas (esq): $CC $CD / $DC $DD / $EC $ED / $FC $FD        Spawn (dir): $CE $CF / $DE $DF / $EE $EF / $FE $FF
; ---- PAINEL HORIZONTAL (Enfermaria em cima, Sala de Maquinas embaixo) ----
; FECHADA = cinza com 3 luzes ($AC..$AF / $BC..$BF). ABERTA = verde cheio ($8C..$8F / $9C..$9F).

; coluna 1: tile como esta no mapa
porta_tab_tile:
    .byte $CC,$CD,$DC,$DD,$EC,$ED,$FC,$FD      ; porta vertical (Maquinas, esq)
    .byte $CE,$CF,$DE,$DF,$EE,$EF,$FE,$FF      ; porta vertical (Spawn, dir)
    .byte $AC,$AD,$AE,$AF,$BC,$BD,$BE,$BF      ; painel horizontal (Enfermaria em cima, Maquinas embaixo)
; coluna 2: tile FECHADA (sem a chave)
porta_tab_fechada:
    .byte $4E,$4F,$5E,$5F,$6E,$6F,$7E,$7F
    .byte $4E,$4F,$5E,$5F,$6E,$6F,$7E,$7F
    .byte $AC,$AD,$AE,$AF,$BC,$BD,$BE,$BF
; coluna 3: tile ABERTA (com a chave)
porta_tab_aberta:
    .byte $CC,$CD,$DC,$DD,$EC,$ED,$FC,$FD
    .byte $CE,$CF,$DE,$DF,$EE,$EF,$FE,$FF
    .byte $8C,$8D,$8E,$8F,$9C,$9D,$9E,$9F
; coluna 4: item que abre a porta (a chave verde abre as tres portas)
porta_tab_item:
    .repeat PORTA_QTD
    .byte ITEM_KEY_GREEN
    .endrepeat
; coluna 5: sala em que o desenho NAO troca (fica sempre como esta no mapa). $FF = troca em todas as salas.
; O painel de BAIXO da Sala de Maquinas (mesmos tiles $AC..$BF do painel de cima da Enfermaria) fica sempre
; como no mapa: fechado, com as 3 luzes.
porta_tab_sem:
    .repeat 16
    .byte $FF               ; portas verticais (Maquinas esq. e Spawn dir.): trocam em todas as salas
    .endrepeat
    .repeat 8
    .byte ROOM_MAQUINAS     ; painel horizontal: na Sala de Maquinas nao troca
    .endrepeat

; ---- A TRANCA: itens que o jogador precisa ter para ENTRAR em cada sala -----------------------------
; Uma linha por sala, na ordem dos numeros ROOM_* (0, 1, 2...). 0 = a sala abre sem nada.
; Vale para QUALQUER porta que leve a essa sala: nao precisa mexer nas listas de portas.
; A Sala de Maquinas so abre com a chave verde (as duas entradas: a do Spawn e a da Enfermaria).
;                  ROOM_SPAWN  ROOM_QUARTO2  ROOM_ENFERMARIA  ROOM_MAQUINAS
room_need:       .byte 0,          0,            0,              ITEM_KEY_GREEN
room_need_fim:
; Trava de compilacao: criou uma sala nova (NUM_ROOMS)? Acrescente a linha dela acima, senao o jogo
; leria um byte que nao e da tabela e trancaria ou destrancaria portas sem motivo.
.assert (room_need_fim - room_need) = NUM_ROOMS, error, "portas.s: room_need precisa ter uma linha por sala (NUM_ROOMS)"

.segment "CODE"
