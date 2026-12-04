; =============================================================================
;  portas.s - portas trancadas: o desenho muda quando o jogador USA a porta
;
;  Duas coisas diferentes, que andam juntas:
;
;   1) A TRANCA (o que o jogo deixa fazer) fica em salas.s: a tabela room_need diz o que o
;      jogador precisa ter (bits ITEM_*) para ENTRAR em cada sala. check_doors so deixa passar
;      quem tem.
;
;   2) O DESENHO da porta. Toda porta com desenho comeca FECHADA, em toda sala, tenha o jogador a chave
;      ou nao. Ela so ABRE quando o jogador a usa: aperta na direcao dela, ja encostado, e a porta nao
;      esta trancada. Ai porta_anima troca os tiles para os da porta ABERTA, deixa a porta aberta
;      PORTA_QUADROS quadros (o jogo fica parado) e so depois check_doors troca de sala.
;      Na sala nova a porta volta a ser desenhada fechada.
;
;  A nametable na ROM nao muda: porta_tile recebe o tile do mapa em A e devolve o tile a desenhar.
;  Cada linha da tabela porta_tab descreve UM tile de porta:
;       tile como esta no mapa | tile FECHADA | tile ABERTA | grupo (PORTA_G_*)
;  O tile e desenhado ABERTO so se o bit do grupo dele esta ligado em porta_open; senao, FECHADO.
;  Tiles que nao estao na tabela passam sem mudar.
;
;  As 4 portas com desenho (tabela porta_uso, mais abaixo):
;       Spawn, direita  |  Enfermaria, cima  |  Maquinas, esquerda  |  Maquinas, baixo
;
;  Hoje so a chave VERDE tranca portas (a Sala de Maquinas). Para a chave azul, e so mudar room_need
;  em salas.s; para uma porta nova com desenho, acrescente linhas em porta_tab e em porta_uso.
;
;  Chamado por: fog_load_nametable (carga da sala), fog_reveal (tile descoberto) e
;  porta_load_nametable (sala sem nevoa): porta_tile.   check_doors: porta_anima.
; =============================================================================

; --- configuracao -----------------------------------------------------------
PORTA_PRIMEIRO = $AC        ; menor tile de porta que aparece no mapa (os de $00 a $AB passam direto)
PORTA_QTD      = 24         ; quantas linhas tem a tabela porta_tab
PORTA_USOS     = 4          ; quantas portas com desenho tem a tabela porta_uso
PORTA_QUADROS  = 20         ; quadros que a porta fica aberta antes de trocar de sala (60 quadros = 1 segundo)
PORTA_G_VERT   = %00000001  ; grupo das portas verticais (Spawn direita e Maquinas esquerda)
PORTA_G_PAINEL = %00000010  ; grupo dos paineis horizontais (Enfermaria cima e Maquinas baixo)

.segment "ZEROPAGE"
porta_x:    .res 1          ; guarda o X de quem chamou porta_tile
porta_open: .res 1          ; grupos de porta ABERTOS agora (bits PORTA_G_*). 0 = todas fechadas
porta_btn:  .res 1          ; botao da porta que o jogador esta usando
porta_uso:  .res 1          ; linha da tabela porta_uso (a porta que esta abrindo)
porta_i:    .res 2          ; posicao (0 a 959) do tile que esta indo para a fila: linha * 32 + coluna
porta_c:    .res 1          ; colunas que faltam na linha atual
porta_h:    .res 1          ; linhas que faltam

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
    lda porta_open          ; A <- grupos de porta abertos agora. X, Y intactos
    and porta_tab_grupo, x  ; A <- bit do grupo desta linha, se ele esta aberto. Z = 1 se nao. X, Y intactos
    beq @fechada            ; grupo fechado? usa o tile de porta fechada. A, X, Y intactos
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

; =============================================================================
; porta_anima: o jogador usou uma porta que nao esta trancada. Chamada por check_doors, logo
; antes de trocar de sala. Se a porta tem desenho (tabela porta_uso):
;   1. liga o grupo dela em porta_open (porta_tile passa a devolver o tile ABERTO);
;   2. poe os tiles da porta na fila da nevoa, que o NMI manda para a PPU no proximo vblank;
;   3. espera PORTA_QUADROS quadros com a porta aberta: o jogo fica parado, porque o loop principal
;      so continua quando esta rotina volta;
;   4. fecha de novo (porta_open = 0), para a sala nova ser desenhada com as portas fechadas.
; Se a porta nao tem desenho, volta na hora sem fazer nada.
; Entrada: door_cur = a porta (formato em salas.s).   Altera A, X, Y.
; =============================================================================
.proc porta_anima
    ldy #DOOR_BTN           ; Y <- posicao do botao na linha da porta. A, X intactos
    lda (door_cur), y       ; A <- botao desta porta. X, Y intactos
    sta porta_btn           ; [porta_btn] <- A. A, X, Y intactos
    ldx #(PORTA_USOS - 1)   ; X <- ultima linha da tabela porta_uso. A, Y intactos
@procura:
    lda porta_uso_sala, x   ; A <- sala em que esta linha vale. X, Y intactos
    cmp room                ; e a sala do jogador? Z = 1 se sim. X, Y intactos
    bne @proxima            ; outra sala? tenta a linha de baixo. A, X, Y intactos
    lda porta_uso_btn, x    ; A <- botao da porta desta linha. X, Y intactos
    cmp porta_btn           ; e o botao desta porta? Z = 1 se sim. X, Y intactos
    beq @achou              ; sim: e uma porta com desenho. A, X, Y intactos
@proxima:
    dex                     ; X <- X - 1: linha anterior. A, Y intactos
    bpl @procura            ; ainda tem linhas? repete. A, X, Y intactos
    lda #SFX_PORTA_NORMAL   ; porta sem desenho (ex.: Spawn -> Quarto 2): nada a animar, so
    jmp sfx_toca            ; os passos de atravessar (musica.s; tail call). Altera A, X, Y

@achou:
    stx porta_uso           ; [porta_uso] <- linha achada (X vai ser usado como fila). A, X, Y intactos
    lda porta_uso_grupo, x  ; A <- grupo desta porta. X, Y intactos
    ora porta_open          ; A <- grupos abertos + este. X, Y intactos
    sta porta_open          ; [porta_open] <- A: a partir daqui porta_tile devolve o tile ABERTO. A, X, Y intactos
    lda porta_uso_lo, x     ; A <- posicao do 1o tile da porta (parte baixa). X, Y intactos
    sta porta_i             ; [porta_i] <- A. A, X, Y intactos
    lda porta_uso_hi, x     ; A <- posicao do 1o tile da porta (parte alta). X, Y intactos
    sta porta_i+1           ; [porta_i+1] <- A. A, X, Y intactos
    lda porta_uso_alt, x    ; A <- quantas linhas de tiles a porta tem. X, Y intactos
    sta porta_h             ; [porta_h] <- A. A, X, Y intactos
    ldx fog_count           ; X <- fim da fila da nevoa (0 aqui: o NMI esvaziou a fila no quadro anterior). A, Y intactos

@linha:
    ldy porta_uso           ; Y <- linha da tabela porta_uso. A, X intactos
    lda porta_uso_larg, y   ; A <- quantas colunas de tiles a porta tem. X, Y intactos
    sta porta_c             ; [porta_c] <- A: colunas que faltam nesta linha. A, X, Y intactos
@tile:
    lda map_ptr             ; A <- parte baixa do endereco do mapa da sala. X, Y intactos
    sta col_ptr             ; [col_ptr] <- A. A, X, Y intactos
    lda map_ptr+1           ; A <- parte alta do endereco do mapa. X, Y intactos
    clc                     ; C <- 0. A, X, Y intactos
    adc porta_i+1           ; A <- parte alta + pagina do tile (0 a 3). X, Y intactos
    sta col_ptr+1           ; [col_ptr+1] <- A: col_ptr aponta para o inicio da pagina do tile. A, X, Y intactos
    ldy porta_i             ; Y <- posicao dentro da pagina. A, X intactos
    lda (col_ptr), y        ; A <- tile do mapa (o que esta na ROM). X, Y intactos
    jsr porta_tile          ; A <- o tile ABERTO (o grupo ja esta ligado). X, Y intactos
    sta fog_buf+2, x        ; fila: [tile] <- A. A, X, Y intactos
    lda porta_i+1           ; A <- pagina do tile (0 a 3). X, Y intactos
    ora #$20                ; A <- $20 + pagina: endereco alto na PPU. X, Y intactos
    sta fog_buf, x          ; fila: [endereco alto] <- A. A, X, Y intactos
    lda porta_i             ; A <- posicao dentro da pagina: endereco baixo na PPU. X, Y intactos
    sta fog_buf+1, x        ; fila: [endereco baixo] <- A. A, X, Y intactos
    inx                     ; X <- X + 1. A, Y intactos
    inx                     ; X <- X + 1. A, Y intactos
    inx                     ; X <- X + 3 no total: proxima posicao livre da fila. A, Y intactos
    inc porta_i             ; porta_i <- porta_i + 1: tile ao lado. A, X, Y intactos
    bne @mesma_pagina       ; nao deu a volta no byte baixo? segue. A, X, Y intactos
    inc porta_i+1           ; deu a volta: proxima pagina. A, X, Y intactos
@mesma_pagina:
    dec porta_c             ; [porta_c] <- [porta_c] - 1. Z = 1 se acabou a linha. A, X, Y intactos
    bne @tile               ; faltam colunas? proximo tile. A, X, Y intactos
    ; --- fim da linha: porta_i <- porta_i + 32 - largura (comeco da linha de baixo) ---
    ldy porta_uso           ; Y <- linha da tabela porta_uso. A, X intactos
    lda #32                 ; A <- 32: tiles por linha da nametable. X, Y intactos
    sec                     ; C <- 1, antes de subtrair. A, X, Y intactos
    sbc porta_uso_larg, y   ; A <- 32 - largura. X, Y intactos
    clc                     ; C <- 0. A, X, Y intactos
    adc porta_i             ; A <- porta_i + (32 - largura). C = 1 se passou de 255. X, Y intactos
    sta porta_i             ; [porta_i] <- A. A, X, Y intactos
    bcc @sem_vai_um         ; nao passou de 255? segue. A, X, Y intactos
    inc porta_i+1           ; passou: proxima pagina. A, X, Y intactos
@sem_vai_um:
    dec porta_h             ; [porta_h] <- [porta_h] - 1. Z = 1 se acabou a porta. A, X, Y intactos
    bne @linha              ; faltam linhas? repete. A, X, Y intactos
    stx fog_count           ; fila pronta: por ultimo, para o NMI so ver a fila inteira. A, X, Y intactos

    lda #SFX_PORTA_ABRE     ; rangido da porta, do tamanho do tempo aberta (musica.s). Altera A, X, Y
    jsr sfx_toca

    ; --- a porta fica aberta PORTA_QUADROS quadros (cada volta espera 1 vblank) ---
    ldy #PORTA_QUADROS      ; Y <- quantos quadros esperar. A, X intactos
@espera:
    lda nmi_ready           ; A <- 1 se o NMI ja rodou neste quadro. X, Y intactos
    beq @espera             ; ainda nao? espera. A, X, Y intactos
    lda #0                  ; A <- 0. X, Y intactos
    sta nmi_ready           ; [nmi_ready] <- 0: gasta este quadro (como o main_loop faz). A, X, Y intactos
    dey                     ; Y <- Y - 1. A, X intactos
    bne @espera             ; faltam quadros? espera o proximo. A, X, Y intactos

    lda #0                  ; A <- 0. X, Y intactos
    sta porta_open          ; [porta_open] <- 0: todas as portas voltam a ser desenhadas fechadas. A, X, Y intactos
    rts                     ; volta para check_doors, que troca de sala
.endproc

.segment "RODATA"

; ---- porta VERTICAL da Sala de Maquinas (lado esquerdo) e do Spawn (lado direito) ----
; As duas portas usam a MESMA arte, nas duas salas (2 tiles de largura por 4 de altura):
;   FECHADA = a porta verde fechada:           $CC $CD / $DC $DD / $EC $ED / $FC $FD
;   ABERTA  = a porta verde entreaberta:       $CE $CF / $DE $DF / $EE $EF / $FE $FF
; (no mapa, a da Maquinas usa o desenho $CC.. e a do Spawn usa o $CE..)
; ---- PAINEL HORIZONTAL (Enfermaria em cima, Sala de Maquinas embaixo) ----
; FECHADA = cinza com 3 luzes ($AC..$AF / $BC..$BF). ABERTA = verde cheio ($8C..$8F / $9C..$9F).

; coluna 1: tile como esta no mapa
porta_tab_tile:
    .byte $CC,$CD,$DC,$DD,$EC,$ED,$FC,$FD      ; porta vertical (Maquinas, esq)
    .byte $CE,$CF,$DE,$DF,$EE,$EF,$FE,$FF      ; porta vertical (Spawn, dir)
    .byte $AC,$AD,$AE,$AF,$BC,$BD,$BE,$BF      ; painel horizontal (Enfermaria em cima, Maquinas embaixo)
; coluna 2: tile FECHADA (sem a chave)
porta_tab_fechada:
    .byte $CC,$CD,$DC,$DD,$EC,$ED,$FC,$FD
    .byte $CC,$CD,$DC,$DD,$EC,$ED,$FC,$FD
    .byte $AC,$AD,$AE,$AF,$BC,$BD,$BE,$BF
; coluna 3: tile ABERTA (com a chave)
porta_tab_aberta:
    .byte $CE,$CF,$DE,$DF,$EE,$EF,$FE,$FF
    .byte $CE,$CF,$DE,$DF,$EE,$EF,$FE,$FF
    .byte $8C,$8D,$8E,$8F,$9C,$9D,$9E,$9F
; coluna 4: grupo da linha (liga e desliga junto em porta_open)
porta_tab_grupo:
    .repeat 16
    .byte PORTA_G_VERT      ; portas verticais (Maquinas esq. e Spawn dir.)
    .endrepeat
    .repeat 8
    .byte PORTA_G_PAINEL    ; paineis horizontais (Enfermaria em cima, Maquinas embaixo)
    .endrepeat

; ---- AS PORTAS COM DESENHO (uma linha por porta; PORTA_USOS linhas) ----
; porta_anima acha a linha pela sala do jogador e pelo botao da porta (o mesmo da lista de portas da sala).
; lo/hi = posicao do tile de cima/esquerda da porta na nametable (linha * 32 + coluna); larg/alt em tiles.
;                  Spawn dir.   Enfermaria cima   Maquinas esq.   Maquinas baixo
porta_uso_sala:  .byte ROOM_SPAWN, ROOM_ENFERMARIA, ROOM_MAQUINAS, ROOM_MAQUINAS
porta_uso_btn:   .byte BTN_RIGHT,  BTN_UP,          BTN_LEFT,      BTN_DOWN
porta_uso_grupo: .byte PORTA_G_VERT, PORTA_G_PAINEL, PORTA_G_VERT, PORTA_G_PAINEL
porta_uso_lo:    .byte <(14*32+30), <(2*32+14),     <(14*32+0),    <(28*32+14)
porta_uso_hi:    .byte >(14*32+30), >(2*32+14),     >(14*32+0),    >(28*32+14)
porta_uso_larg:  .byte 2,           4,              2,             4
porta_uso_alt:   .byte 4,           2,              4,             2
porta_uso_fim:
.assert (porta_uso_fim - porta_uso_alt) = PORTA_USOS, error, "portas.s: as tabelas porta_uso_* precisam ter PORTA_USOS linhas"

; ---- A TRANCA: itens que o jogador precisa ter para ENTRAR em cada sala -----------------------------
; Uma linha por sala, na ordem dos numeros ROOM_* (0, 1, 2...). 0 = a sala abre sem nada.
; Vale para QUALQUER porta que leve a essa sala: nao precisa mexer nas listas de portas.
; A Sala de Maquinas so abre com a chave verde (as duas entradas: a do Spawn e a da Enfermaria).
;                  ROOM_SPAWN  ROOM_QUARTO2  ROOM_ENFERMARIA  ROOM_MAQUINAS   ROOM_RECEPCAO
room_need:       .byte 0,          0,            0,              ITEM_KEY_GREEN, 0
room_need_fim:
; Trava de compilacao: criou uma sala nova (NUM_ROOMS)? Acrescente a linha dela acima, senao o jogo
; leria um byte que nao e da tabela e trancaria ou destrancaria portas sem motivo.
.assert (room_need_fim - room_need) = NUM_ROOMS, error, "portas.s: room_need precisa ter uma linha por sala (NUM_ROOMS)"

.segment "CODE"
