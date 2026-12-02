; =============================================================================
;  inimigos.s - os dois inimigos (zumbi em todas as salas, mascarado no Spawn)
;
;  O QUE FAZ
;    - ZUMBI (16x24): aparece de surpresa, persegue por um tempo e some:
;        1. SUMIDO: nao aparece. Depois de ZB_TEMPO_SUMIDO quadros, sorteia uma celula livre
;           que esteja entre ZB_SPAWN_MIN e ZB_SPAWN_MAX celulas de caminho do personagem
;           (nem colado nele, nem num lugar sem saida) e aparece la.
;        2. OLHA:   congela por ZB_OLHA_QUADROS quadros, virado pro personagem.
;        3. CORRE:  persegue o personagem a ZB_VEL/4 pixel por quadro (o personagem anda 1),
;           trocando o passo a cada ZB_PASSO quadros. ACHA O CAMINHO contornando as paredes
;           (veja "CAMINHO" abaixo). Depois de ZB_TEMPO_CORRE quadros, some (volta pro 1).
;      Na 1a vez ele aparece ZB_TEMPO_PRIMEIRO quadros depois do START.
;      Ele NAO fica invisivel na nevoa (por enquanto, pra testar).
;    - MASCARADO (16x16): fica parado no lugar dele (so no Spawn), respirando (2 quadros).
;      Fica ESCONDIDO NA NEVOA: so aparece quando o personagem revela o tile do meio dele
;      (e depois continua visivel, porque a nevoa nao volta).
;    - Dano, golpes e pontos ficam no combate.s (ms_morto / zb_morto dizem quem morreu).
;    - O ZUMBI aparece em TODAS as salas. Quando o personagem troca de sala, o zumbi some
;      (se estava aparecendo) e volta ZB_TEMPO_SUMIDO depois, num lugar sorteado da sala nova.
;
;  O QUE ALTERAR NO main.s (3 linhas):
;     .include "inimigos.s"        junto dos outros .include de rotinas
;     start_game:  jsr inimigos_init     (depois de jsr chaves_init)
;     state_game:  jsr inimigos_update   (depois de jsr chaves_update)
;
;  Desenho: TitleSprites.chr. Zumbi: $07-$0A, $2A-$2F, $3A-$3F, $70-$77.
;  Mascarado: $26-$29, $36-$39.
;  Cores: paleta de sprite 2 do ppu.s ("inimigo que persegue") nos dois.
;  OAM: personagem $00-$0F | machado $10-$2F | chaves $30-$4F | ZUMBI $50-$67 | MASCARADO $68-$77
;
;  Colisao do zumbi: os pes dele (os 16x16 de baixo do desenho de 16x24) usam a mesma hitbox
;  do personagem (box_solid de colisao.s). A cabeca pode "entrar" na parede de cima, igual
;  a do personagem.
;
;  CAMINHO (busca em largura, "BFS")
;    - A sala vira uma grade de 16x15 CELULAS de 16x16 pixels (as paredes das salas sao
;      blocos de 16x16 alinhados). Celula = (linha * 16) + coluna, de 0 a 239.
;    - Um MAPA DE DISTANCIAS guarda, pra cada celula, quantas celulas faltam ate o
;      personagem (0 = a celula dele, $FE = parede, $FF = nao da pra chegar).
;    - Quando o personagem muda de celula, o mapa e refeito a partir da celula dele. Isso e
;      dividido em varios quadros (BFS_POR_QUADRO celulas por quadro) pra nao deixar o jogo
;      lento. Enquanto o mapa novo esta sendo feito, o zumbi usa o anterior (2 mapas).
;    - O zumbi anda de celula em celula: quando chega no canto de uma celula, escolhe a
;      vizinha com a distancia menor (de preferencia continuando reto). Na mesma celula do
;      personagem, ou se nao tem mapa ainda, vai direto nele (em linha reta).
;    - Usa 544 bytes de RAM (2 mapas de 240 + fila de 64).
; =============================================================================

; -----------------------------------------------------------------------------
;  CONFIGURACAO
; -----------------------------------------------------------------------------
MS_SALA      = ROOM_SPAWN   ; sala do mascarado (o zumbi aparece em todas)
IN_PALETA    = $02          ; paleta de sprite 2 (atributo da OAM)
IN_OAM_ZUMBI = $50          ; byte da OAM do 1o sprite do zumbi (6 sprites = 24 bytes)
IN_OAM_MASC  = $68          ; byte da OAM do 1o sprite do mascarado (4 sprites = 16 bytes)

ZB_PES       = 8            ; distancia do topo do desenho ate o topo dos pes (16x16 de baixo)
ZB_TEMPO_PRIMEIRO = 180     ; quadros depois do START ate ele aparecer a 1a vez (60 = 1 segundo)
ZB_TEMPO_CORRE    = 300     ; quanto tempo ele persegue antes de sumir (300 = 5 segundos)
ZB_TEMPO_SUMIDO   = 480     ; quanto tempo fica sumido antes de aparecer de novo (480 = 8 segundos)
ZB_SPAWN_MIN = 3            ; onde ele pode aparecer: entre 3 e 6 celulas (de 16 pixels) de
ZB_SPAWN_MAX = 6            ; caminho ate o personagem (contando as voltas nas paredes). A nevoa
                            ; mostra ~1 celula em volta do personagem, entao 3 ja nasce fora da
                            ; visao; com ZB_VEL = 3 ele chega em ~1 a 2 segundos
ZB_OLHA_QUADROS = 15        ; quanto tempo ele congela quando aparece (15 = 1/4 de segundo)
ZB_PASSO     = 8            ; quadros de cada passo da corrida (o ciclo A-B dura 2 * ZB_PASSO)
ZB_VEL       = 3            ; velocidade da corrida em QUARTOS de pixel por quadro:
                            ;   3 = 0,75 (mais lento que o personagem)   4 = 1 (igual ao personagem)
                            ;   5 = 1,25    6 = 1,5 (o do GIF, rapido demais)
                            ; (o personagem anda 1 pixel por quadro)

; estados do zumbi
ZB_SUMIDO    = 0
ZB_OLHA      = 1
ZB_CORRE     = 2

; caminho (BFS)
BFS_POR_QUADRO = 24         ; celulas processadas por quadro (cada uma custa ~150 ciclos)
BFS_FILA     = 64           ; tamanho da fila (potencia de 2; as salas usam no maximo ~26)
BFS_PAREDE   = $FE          ; valor de celula que e parede no mapa de distancias
BFS_LONGE    = $FF          ; celula livre que (ainda) nao foi alcancada

MS_X         = 112          ; onde o mascarado fica parado (canto de cima/esquerda), na sala do meio
MS_Y         = 112
MS_TILE_A    = $26          ; quadro A do mascarado (2x2: T, T+1, T+$10, T+$11)
MS_TILE_B    = $28          ; quadro B (respira: o corpo desce 1 pixel)

; -----------------------------------------------------------------------------
;  Variaveis na Zero Page (prefixo zb_ = zumbi, in_ = temporarias dos inimigos)
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
zb_x:       .res 1          ; X do canto de cima/esquerda do desenho do zumbi
zb_y:       .res 1          ; Y do canto de cima/esquerda (os pes estao em zb_y + ZB_PES)
zb_dir:     .res 1          ; para onde ele esta virado (DIR_DOWN / UP / RIGHT / LEFT)
zb_moveu:   .res 1          ; 1 se andou neste quadro (anima o passo), 0 se ficou parado
zb_idx:     .res 1          ; inicio do quadro atual na tabela zb_tab_tile (quadro * 6)
zb_estado:  .res 1          ; ZB_SUMIDO / ZB_OLHA / ZB_CORRE
zb_tempo:   .res 2          ; SUMIDO: quadros ate aparecer | CORRE: quadros ate sumir
zb_rng:     .res 1          ; sorteio do lugar (LFSR de 8 bits, nunca 0)
zb_tent:    .res 1          ; tentativas de sorteio neste quadro
zb_cont:    .res 1          ; OLHA: quadros congelado | CORRE: posicao no ciclo do passo
zb_acc:     .res 1          ; CORRE: quartos de pixel acumulados (anda 1 pixel a cada 4)
zb_tx:      .res 1          ; CORRE: celula pra onde ele esta indo (pixel do canto, X dos pes)
zb_ty:      .res 1          ;        (Y dos pes = zb_y + ZB_PES)
zb_alvo_ok: .res 1          ; 1 = zb_tx/zb_ty valem
zb_caminho: .res 1          ; 1 = o ultimo pixel foi andando pelo caminho (zb_dir ja certo)
zb_cel:     .res 1          ; celula do zumbi (temporaria)
zb_mapa_sala: .res 1        ; sala cujas paredes estao nos mapas ($FF = nenhuma)
bfs_pw:     .res 2          ; mapa sendo calculado
bfs_pr:     .res 2          ; mapa pronto (o que o zumbi usa)
bfs_alvo:   .res 1          ; celula do personagem do mapa sendo calculado ($FF = nenhuma)
bfs_ativo:  .res 1          ; 1 = calculando
bfs_ini:    .res 1          ; fila: proximo a sair
bfs_fim:    .res 1          ; fila: onde entra o proximo
bfs_c:      .res 1          ; celula sendo processada
bfs_d:      .res 1          ; distancia dos vizinhos dela
bfs_n:      .res 1          ; quantas celulas ainda neste quadro
bfs_tmp:    .res 1
in_p:       .res 2          ; ponteiro temporario (le a nametable)
in_attr:    .res 1          ; atributo dos sprites (paleta + espelhamento)
in_xor:     .res 1          ; 1 = espelhado: troca a coluna da esquerda pela da direita
in_tmp:     .res 1

.segment "BSS"
zb_mapa0:   .res 240        ; os 2 mapas de distancias (um pronto, outro sendo calculado)
zb_mapa1:   .res 240
zb_fila:    .res BFS_FILA   ; fila da busca (circular)

.segment "CODE"

; =============================================================================
; inimigos_init: chamado uma vez em start_game (depois de chaves_init).
; O zumbi comeca sumido. Altera A.
; =============================================================================
.proc inimigos_init
    lda #DIR_LEFT
    sta zb_dir
    lda #$00
    sta zb_moveu
    sta zb_cont
    sta zb_acc
    sta zb_alvo_ok
    sta zb_caminho
    sta bfs_ativo
    lda #$FF
    sta zb_mapa_sala        ; paredes ainda nao lidas (le na 1a vez que entrar na sala)
    sta bfs_alvo

    ; semente do sorteio: o contador da tela inicial das chaves (depende de quanto tempo
    ; o jogador esperou pra apertar START), embaralhado com o relogio. Nunca pode ser 0.
    lda ck_rng
    eor anim_timer
    eor #$5A
    bne :+
    lda #$A5
:
    sta zb_rng

    lda #ZB_SUMIDO
    sta zb_estado
    lda #<ZB_TEMPO_PRIMEIRO
    sta zb_tempo
    lda #>ZB_TEMPO_PRIMEIRO
    sta zb_tempo+1
    rts
.endproc

; =============================================================================
; inimigos_update: chamado todo quadro, depois de draw_player.
; Na sala dos inimigos: move o zumbi e desenha os dois. Nas outras: esconde.
; Altera A, X, Y.
; =============================================================================
.proc inimigos_update
    ; --- trocou de sala: le as paredes da sala nova; o zumbi some (e reaparece depois) ---
    lda zb_mapa_sala
    cmp room
    beq @mesma_sala
    jsr bfs_paredes
    lda room
    sta zb_mapa_sala
    lda zb_estado
    beq @mesma_sala         ; ja estava sumido: continua contando o tempo
    lda #ZB_SUMIDO          ; estava aparecendo: some, e volta ZB_TEMPO_SUMIDO depois
    sta zb_estado
    lda #$00
    sta zb_moveu
    lda #<ZB_TEMPO_SUMIDO
    sta zb_tempo
    lda #>ZB_TEMPO_SUMIDO
    sta zb_tempo+1
@mesma_sala:

    ; --- o zumbi aparece em todas as salas ---
    jsr bfs_update          ; vai calculando o mapa de distancias
    jsr zumbi_pensa
    jsr zumbi_draw

    ; --- o mascarado so na sala dele ---
    lda room
    cmp #MS_SALA
    bne :+
    jmp mascarado_draw      ; tail call
:
    ldx #IN_OAM_MASC        ; outra sala: esconde os 4 sprites do mascarado
    lda #$FF                ; Y = $FF: fora da tela
    sta OAM+0, x
    sta OAM+4, x
    sta OAM+8, x
    sta OAM+12, x
    rts
.endproc

; =============================================================================
; zumbi_pensa: um quadro do zumbi (SUMIDO -> OLHA -> CORRE -> SUMIDO). Altera A, X, Y.
; =============================================================================
.proc zumbi_pensa
    lda zb_morto
    bne @fim
    lda zb_estado
    cmp #ZB_OLHA
    beq @olha
    bcs @corre

    ; ---------- SUMIDO: espera o tempo e aparece num lugar sorteado ----------
    lda #$00
    sta zb_moveu
    jsr zb_conta            ; C = 1 quando o tempo acabou
    bcc @fim
    jsr zb_sorteia_lugar    ; C = 1 se achou um lugar (senao tenta de novo no proximo quadro)
    bcc @fim
    jsr zb_vira_lado
    lda #ZB_OLHA
    sta zb_estado
    lda #$00
    sta zb_cont
@fim:
    rts

    ; ---------- OLHA: congelado ----------
@olha:
    inc zb_cont
    lda zb_cont
    cmp #ZB_OLHA_QUADROS
    bcc @fim
    lda #ZB_CORRE
    sta zb_estado
    lda #$00
    sta zb_cont
    sta zb_acc
    sta zb_alvo_ok
    lda #<ZB_TEMPO_CORRE
    sta zb_tempo
    lda #>ZB_TEMPO_CORRE
    sta zb_tempo+1
    rts

    ; ---------- CORRE: ZB_VEL quartos de pixel por quadro, ate o tempo acabar ----------
@corre:
    jsr zb_conta            ; C = 1 quando o tempo acabou: some
    bcc @correndo
    lda #ZB_SUMIDO
    sta zb_estado
    lda #$00
    sta zb_moveu
    lda #<ZB_TEMPO_SUMIDO
    sta zb_tempo
    lda #>ZB_TEMPO_SUMIDO
    sta zb_tempo+1
    rts
@correndo:
    inc zb_cont             ; ciclo do passo: 0 a 2*ZB_PASSO-1
    lda zb_cont
    cmp #(ZB_PASSO * 2)
    bcc :+
    lda #$00
    sta zb_cont
:
    lda zb_acc              ; junta ZB_VEL quartos de pixel...
    clc
    adc #ZB_VEL
    sta zb_acc
    cmp #$04
    bcc @virar              ; ainda nao juntou 1 pixel: nao anda neste quadro, mas
                            ; zb_moveu fica como estava (senao, com ZB_VEL < 4, ele
                            ; piscaria a pose parada no meio da corrida)
    lda #$00
    sta zb_moveu            ; vai tentar andar: zumbi_passo poe 1 se conseguir
@passos:
    lda zb_acc              ; ...e anda 1 pixel a cada 4 juntados
    cmp #$04
    bcc @virar
    sbc #$04                ; (o Carry ja esta em 1, vindo do cmp)
    sta zb_acc
    jsr zb_um_pixel         ; 1 pixel pelo caminho
    jmp @passos
@virar:
    jmp zb_vira             ; acerta a pose (tail call)
.endproc

; -----------------------------------------------------------------------------
;  zb_vira_lado: zb_dir <- DIR_LEFT ou DIR_RIGHT, pro lado do personagem. Se estao no
;  mesmo X, mantem a direcao (senao ele virava pra direita do nada). Altera A.
; -----------------------------------------------------------------------------
.proc zb_vira_lado
    lda player_x
    cmp zb_x
    beq @fim                ; mesmo X: nao vira
    lda #DIR_RIGHT
    bcs :+                  ; player_x > zb_x: direita
    lda #DIR_LEFT
:
    sta zb_dir
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_vira: so muda de direcao se o zumbi andou. Andando pelo caminho, zb_um_pixel ja
;  virou ele pra onde andou. Indo direto no personagem: fica de LADO se a distancia em X
;  for maior ou igual a distancia em Y; senao fica de frente/costas. Assim ele nao fica
;  trocando de pose a cada pixel quando anda na diagonal.  Altera A.
; -----------------------------------------------------------------------------
.proc zb_vira
    lda zb_moveu
    beq @fim                ; parado: mantem a pose
    lda zb_caminho
    bne @fim                ; andou pelo caminho: zb_dir ja e a direcao do passo
    lda zb_x                ; in_tmp <- |zb_x - player_x|
    sec
    sbc player_x
    bcs :+
    eor #$FF
    adc #$01
:
    sta in_tmp
    lda zb_y                ; A <- |pes do zumbi - player_y|
    clc
    adc #ZB_PES
    sec
    sbc player_y
    bcs :+
    eor #$FF
    adc #$01
:
    cmp in_tmp
    beq @lado               ; empate: de lado
    bcc @lado               ; dy < dx: de lado
    lda zb_y                ; dy > dx: cima ou baixo
    clc
    adc #ZB_PES
    cmp player_y
    lda #DIR_DOWN
    bcc :+                  ; pes acima do personagem: desce
    lda #DIR_UP
:
    sta zb_dir
@fim:
    rts
@lado:
    jmp zb_vira_lado        ; tail call
.endproc

; -----------------------------------------------------------------------------
;  zb_conta: zb_tempo <- zb_tempo - 1 (16 bits, para no 0).
;  Saida: C = 1 se o tempo acabou (zb_tempo = 0).  Altera A.
; -----------------------------------------------------------------------------
.proc zb_conta
    lda zb_tempo
    ora zb_tempo+1
    beq @acabou             ; ja estava em 0
    lda zb_tempo
    bne :+
    dec zb_tempo+1          ; byte de baixo vai dar a volta: tira 1 do de cima
:
    dec zb_tempo
    lda zb_tempo
    ora zb_tempo+1
    beq @acabou
    clc
    rts
@acabou:
    sec
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_aleatorio: A <- proximo numero do sorteio (1 a 255). LFSR de 8 bits, o mesmo
;  das chaves (chaves.s). Altera A.
; -----------------------------------------------------------------------------
.proc zb_aleatorio
    lda zb_rng
    lsr a
    bcc :+
    eor #$B8
:
    sta zb_rng
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_sorteia_lugar: sorteia ate 8 celulas. A primeira que esteja entre ZB_SPAWN_MIN e
;  ZB_SPAWN_MAX celulas de caminho do personagem (no mapa de distancias) vira a posicao
;  do zumbi (pes no canto da celula).
;  Saida: C = 1 se achou (se nao, o zumbi tenta de novo no proximo quadro).  Altera A, Y.
; -----------------------------------------------------------------------------
.proc zb_sorteia_lugar
    lda #$08
    sta zb_tent
@loop:
    jsr zb_aleatorio
    cmp #240
    bcs @prox               ; 240 a 255 nao sao celulas
    tay
    lda (bfs_pr), y         ; distancia dessa celula ate o personagem
    cmp #ZB_SPAWN_MIN
    bcc @prox               ; perto demais
    cmp #(ZB_SPAWN_MAX + 1)
    bcs @prox               ; longe demais, parede ($FE) ou sem caminho ($FF)
    tya                     ; achou: pes no canto da celula
    and #$F0
    sec
    sbc #ZB_PES
    sta zb_y                ; zb_y = linha*16 - ZB_PES (a linha 0 e parede, entao nao fica negativo)
    tya
    asl a
    asl a
    asl a
    asl a
    sta zb_x                ; zb_x = coluna*16
    lda #$00
    sta zb_alvo_ok
    sta zb_acc
    sec
    rts
@prox:
    dec zb_tent
    bne @loop
    clc
    rts
.endproc

; =============================================================================
; CAMINHO: o zumbi anda de celula em celula pelo mapa de distancias
; =============================================================================

; -----------------------------------------------------------------------------
;  cel_zumbi / cel_player: A <- celula (linha*16 + coluna) do ponto do meio dos pes.
;  Esse ponto sempre esta dentro da hitbox, entao a celula dele nunca e parede.
;  Altera A.
; -----------------------------------------------------------------------------
.proc cel_zumbi
    lda zb_y
    clc
    adc #(ZB_PES + 8)
    and #$F0                ; A <- linha * 16
    sta in_tmp
    lda zb_x
    clc
    adc #8
    lsr a
    lsr a
    lsr a
    lsr a                   ; A <- coluna
    ora in_tmp
    rts
.endproc

.proc cel_player
    lda player_y
    clc
    adc #8
    and #$F0
    sta in_tmp
    lda player_x
    clc
    adc #8
    lsr a
    lsr a
    lsr a
    lsr a
    ora in_tmp
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_um_pixel: anda 1 pixel atras do personagem.
;    - na mesma celula dele: vai direto (zumbi_passo)
;    - senao: anda ate o canto da celula alvo (zb_tx, zb_ty); quando chega, escolhe a
;      proxima celula pelo mapa. Sem mapa (ou mapa velho), vai direto.
;  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc zb_um_pixel
    lda #$00
    sta zb_caminho
    jsr cel_zumbi
    sta zb_cel
    jsr cel_player
    cmp zb_cel
    beq @direto             ; mesma celula do personagem: vai direto

    lda zb_alvo_ok
    bne @tem_alvo
    lda zb_cel              ; sem alvo: primeiro se alinha no canto da celula em que esta
    asl a
    asl a
    asl a
    asl a                   ; A <- coluna * 16
    sta zb_tx
    lda zb_cel
    and #$F0                ; A <- linha * 16
    sta zb_ty
    lda #$01
    sta zb_alvo_ok

@tem_alvo:
    lda zb_x                ; ja chegou no canto da celula alvo?
    cmp zb_tx
    bne @anda
    lda zb_y
    clc
    adc #ZB_PES
    cmp zb_ty
    bne @anda
    jsr zb_escolhe          ; chegou: escolhe a proxima. C = 0 se nao tem caminho
    bcc @direto
@anda:
    jsr zb_anda_alvo        ; C = 1 se bateu na parede
    bcs @direto
    rts

@direto:
    lda #$00
    sta zb_alvo_ok
    jmp zumbi_passo         ; tail call
.endproc

; -----------------------------------------------------------------------------
;  zb_escolhe: o zumbi esta no canto da celula zb_cel. Escolhe a vizinha que esta 1
;  mais perto do personagem, de preferencia continuando na direcao zb_dir (assim ele
;  faz curvas em L, e nao uma escadinha). Poe zb_tx/zb_ty nela.
;  Saida: C = 1 se achou, C = 0 se nao tem caminho (mapa ainda nao pronto, personagem
;  inalcancavel, ou mapa velho).  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc zb_escolhe
    ldy zb_cel
    lda (bfs_pr), y         ; A <- distancia da celula do zumbi
    beq @nao                ; 0: mapa velho (o personagem ja saiu daquela celula)
    cmp #BFS_PAREDE
    bcs @nao                ; $FE / $FF: sem caminho
    sec
    sbc #$01
    sta bfs_tmp             ; bfs_tmp <- a distancia que a proxima celula tem que ter

    ldx zb_dir              ; 1o: continuar reto
    jsr zb_testa_dir
    bcs @sim
    ldx #$00                ; depois as outras 3 direcoes
@loop:
    cpx zb_dir
    beq @prox
    jsr zb_testa_dir
    bcs @sim
@prox:
    inx
    cpx #$04
    bne @loop
@nao:
    clc
    rts
@sim:
    sec
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_testa_dir: a vizinha de zb_cel na direcao X (DIR_*) tem distancia bfs_tmp?
;  Se tem, poe zb_tx/zb_ty no canto dela.  Saida: C = 1 se sim.  Altera A, Y. X intacto.
; -----------------------------------------------------------------------------
.proc zb_testa_dir
    lda zb_cel
    cpx #DIR_UP
    beq @cima
    cpx #DIR_RIGHT
    beq @direita
    cpx #DIR_LEFT
    beq @esquerda
    cmp #224                ; --- baixo: nao pode estar na ultima linha ---
    bcs @nao
    adc #16                 ; (C = 0)
    jmp @testa
@cima:
    cmp #16                 ; --- cima: nao pode estar na primeira linha ---
    bcc @nao
    sbc #16                 ; (C = 1)
    jmp @testa
@direita:
    and #$0F                ; --- direita: nao pode estar na ultima coluna ---
    cmp #$0F
    beq @nao
    lda zb_cel
    clc
    adc #$01
    jmp @testa
@esquerda:
    and #$0F                ; --- esquerda: nao pode estar na primeira coluna ---
    beq @nao
    lda zb_cel
    sec
    sbc #$01
@testa:
    tay
    lda (bfs_pr), y
    cmp bfs_tmp
    bne @nao
    tya                     ; alvo = canto da vizinha
    and #$F0
    sta zb_ty
    tya
    asl a
    asl a
    asl a
    asl a
    sta zb_tx
    sec
    rts
@nao:
    clc
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_anda_alvo: anda 1 pixel na direcao de (zb_tx, zb_ty): tenta X e, se nao der
;  (ou X ja esta certo), tenta Y. Vira o zumbi pra onde andou.
;  Saida: C = 1 se nao conseguiu andar (bateu).  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc zb_anda_alvo
    lda zb_x
    cmp zb_tx
    beq @y
    bcs @esquerda

    ldx zb_x                ; --- direita ---
    inx
    stx test_x
    lda zb_y
    jsr zb_bate
    bcs @y
    inc zb_x
    lda #DIR_RIGHT
    jmp @andou

@esquerda:
    ldx zb_x
    dex
    stx test_x
    lda zb_y
    jsr zb_bate
    bcs @y
    dec zb_x
    lda #DIR_LEFT
    jmp @andou

@y:
    lda zb_y
    clc
    adc #ZB_PES
    cmp zb_ty
    beq @bateu              ; Y ja certo (e X nao deu): nao tem pra onde ir
    bcs @cima

    lda zb_x                ; --- baixo ---
    sta test_x
    ldx zb_y
    inx
    txa
    jsr zb_bate
    bcs @bateu
    inc zb_y
    lda #DIR_DOWN
    jmp @andou

@cima:
    lda zb_x
    sta test_x
    ldx zb_y
    dex
    txa
    jsr zb_bate
    bcs @bateu
    dec zb_y
    lda #DIR_UP

@andou:
    sta zb_dir
    lda #$01
    sta zb_moveu
    sta zb_caminho
    clc
    rts
@bateu:
    sec
    rts
.endproc

; =============================================================================
; bfs_update: chamado todo quadro na sala dos inimigos. Le as paredes (1a vez na
; sala), recomeca o mapa quando o personagem muda de celula e processa ate
; BFS_POR_QUADRO celulas. Quando termina, o mapa novo vira o "pronto".
; Altera A, X, Y.
; =============================================================================
.proc bfs_update
    jsr cel_player
    cmp bfs_alvo
    beq @continua
    jsr bfs_comeca          ; personagem mudou de celula: recomeca a partir dela
@continua:
    lda bfs_ativo
    beq @fim
    lda #BFS_POR_QUADRO
    sta bfs_n
@loop:
    lda bfs_ini
    cmp bfs_fim
    beq @pronto             ; fila vazia: acabou
    jsr bfs_passo
    dec bfs_n
    bne @loop
@fim:
    rts

@pronto:                    ; troca os mapas: o calculado vira o pronto
    ldx bfs_pr
    lda bfs_pw
    sta bfs_pr
    stx bfs_pw
    ldx bfs_pr+1
    lda bfs_pw+1
    sta bfs_pr+1
    stx bfs_pw+1
    lda #$00
    sta bfs_ativo
    rts
.endproc

; -----------------------------------------------------------------------------
;  bfs_paredes: le as paredes da sala (map_ptr) nos 2 mapas. 1 tile por celula (o de
;  cima/esquerda do bloco 2x2): tile >= SOLID_TILE e parede. A 1a linha de celulas
;  (linhas 0-1 da tela, o HUD) conta como parede.  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc bfs_paredes
    lda #<zb_mapa0
    sta bfs_pr
    lda #>zb_mapa0
    sta bfs_pr+1
    lda #<zb_mapa1
    sta bfs_pw
    lda #>zb_mapa1
    sta bfs_pw+1
    lda map_ptr
    sta in_p
    lda map_ptr+1
    sta in_p+1

    ldx #$00                ; X = celula
@linha:
    ldy #$00                ; Y = tile na linha (coluna * 2)
@coluna:
    lda (in_p), y
    cmp #SOLID_TILE         ; C = 1 se parede
    lda #BFS_LONGE
    bcc :+
    lda #BFS_PAREDE
:
    cpx #16
    bcs :+
    lda #BFS_PAREDE         ; linha do HUD
:
    sta zb_mapa0, x
    sta zb_mapa1, x
    inx
    iny
    iny
    cpy #32
    bne @coluna
    lda in_p                ; desce 2 linhas de tiles (64 bytes)
    clc
    adc #64
    sta in_p
    bcc :+
    inc in_p+1
:
    cpx #240
    bne @linha

    lda #$FF
    sta bfs_alvo            ; forca recomecar o mapa
    lda #$00
    sta bfs_ativo
    sta zb_alvo_ok
    rts
.endproc

; -----------------------------------------------------------------------------
;  bfs_comeca: recomeca o mapa de trabalho a partir da celula A (a do personagem).
;  Altera A, Y.
; -----------------------------------------------------------------------------
.proc bfs_comeca
    sta bfs_alvo
    ldy #$00                ; livre -> $FF (as paredes ficam)
@zera:
    lda (bfs_pw), y
    cmp #BFS_PAREDE
    beq :+
    lda #BFS_LONGE
    sta (bfs_pw), y
:
    iny
    cpy #240
    bne @zera

    ldy bfs_alvo
    lda #$00
    sta (bfs_pw), y         ; celula do personagem: distancia 0
    sta bfs_ini
    tya
    sta zb_fila             ; fila = [celula do personagem]
    lda #$01
    sta bfs_fim
    sta bfs_ativo
    rts
.endproc

; -----------------------------------------------------------------------------
;  bfs_passo: tira 1 celula da fila e poe na fila as vizinhas livres ainda nao
;  alcancadas, com distancia + 1.  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc bfs_passo
    ldx bfs_ini
    lda zb_fila, x
    sta bfs_c
    inx
    txa
    and #(BFS_FILA - 1)
    sta bfs_ini

    ldy bfs_c
    lda (bfs_pw), y
    clc
    adc #$01
    sta bfs_d

    lda bfs_c               ; cima
    cmp #16
    bcc :+
    sbc #16
    jsr bfs_vizinha
:
    lda bfs_c               ; baixo
    cmp #224
    bcs :+
    adc #16
    jsr bfs_vizinha
:
    lda bfs_c               ; esquerda
    and #$0F
    beq :+
    lda bfs_c
    sec
    sbc #$01
    jsr bfs_vizinha
:
    lda bfs_c               ; direita
    and #$0F
    cmp #$0F
    beq :+
    lda bfs_c
    clc
    adc #$01
    jmp bfs_vizinha         ; tail call
:
    rts
.endproc

; -----------------------------------------------------------------------------
;  bfs_vizinha: se a celula A e livre e ainda nao foi alcancada, poe bfs_d nela e
;  coloca ela na fila.  Altera A, X, Y.
; -----------------------------------------------------------------------------
.proc bfs_vizinha
    tay
    lda (bfs_pw), y
    cmp #BFS_LONGE
    bne @fim
    lda bfs_d
    sta (bfs_pw), y
    ldx bfs_fim
    tya
    sta zb_fila, x
    inx
    txa
    and #(BFS_FILA - 1)
    sta bfs_fim
@fim:
    rts
.endproc

; =============================================================================
; zumbi_passo: anda 1 pixel DIRETO na direcao do personagem (em X e depois em Y), se nao
; bater na parede. Os pes do zumbi (zb_y + ZB_PES) perseguem os pes do personagem
; (player_y). Poe zb_moveu = 1 se andou.  Altera A, X, Y.
; =============================================================================
.proc zumbi_passo
    ; ---------- X ----------
@x:
    lda zb_x
    cmp player_x
    beq @y                  ; mesmo X: nao mexe em X
    bcs @esquerda           ; zb_x > player_x: vai pra esquerda

    ldx zb_x                ; --- direita: testa (x+1, y) ---
    inx
    stx test_x
    lda zb_y
    jsr zb_bate             ; C = 1 se bate
    bcs @y
    inc zb_x
    lda #$01
    sta zb_moveu
    jmp @y

@esquerda:
    ldx zb_x                ; --- esquerda: testa (x-1, y) ---
    dex
    stx test_x
    lda zb_y
    jsr zb_bate
    bcs @y
    dec zb_x
    lda #$01
    sta zb_moveu

    ; ---------- Y ----------
@y:
    lda zb_y
    clc
    adc #ZB_PES             ; A <- Y dos pes do zumbi
    cmp player_y
    beq @fim                ; mesma altura: nao mexe em Y
    bcs @cima               ; pes mais abaixo que o personagem: sobe

    lda zb_x                ; --- desce: testa (x, y+1) ---
    sta test_x
    ldx zb_y
    inx
    txa
    jsr zb_bate
    bcs @fim
    inc zb_y
    jmp @andou

@cima:
    lda zb_x                ; --- sobe: testa (x, y-1) ---
    sta test_x
    ldx zb_y
    dex
    txa
    jsr zb_bate
    bcs @fim
    dec zb_y

@andou:
    lda #$01
    sta zb_moveu
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  zb_bate: o zumbi bateria na parede se estivesse com o topo do desenho em Y = A
;  (e X = test_x)? Testa a hitbox dos pes.  Saida: C = 1 se bate.
;  Altera A, Y.   X intacto.
; -----------------------------------------------------------------------------
.proc zb_bate
    clc
    adc #ZB_PES             ; A <- Y dos pes
    sta test_y
    jmp box_solid           ; tail call: box_solid devolve o Carry
.endproc

; =============================================================================
; zumbi_draw: escreve os 6 sprites (2 colunas x 3 linhas) do zumbi na OAM.
;   parte:  0 1     tile = zb_tab_tile[quadro*6 + parte]
;           2 3     espelhado (esquerda): parte XOR 1 = troca as colunas
;           4 5
; Altera A, X, Y.
; =============================================================================
.proc zumbi_draw
    ; --- sumido: esconde os 6 sprites ---
    lda zb_estado
    bne @aparece            ; ZB_SUMIDO = 0
    ldx #IN_OAM_ZUMBI
    lda #$FF
@esconde:
    sta OAM, x
    inx
    inx
    inx
    inx
    cpx #(IN_OAM_ZUMBI + 24)
    bne @esconde
    rts
@aparece:
    ; --- qual quadro ---
    ldx zb_dir
    lda zb_estado
    cmp #ZB_OLHA
    bne :+
    lda #ZB_Q_PARADO        ; OLHA: congelado, sem tique
    jmp @tem_quadro
:
    lda zb_moveu
    bne @andando

    ; parado (ESPERA, ou CORRE sem conseguir andar): de frente/costas fica no quadro A;
    ; de lado, em pe com o tique
    cpx #DIR_RIGHT
    bcs @parado_lado        ; DIR_RIGHT ou DIR_LEFT
    lda zb_tab_base, x
    jmp @tem_quadro
@parado_lado:
    lda anim_timer
    and #%00111100          ; tique: 4 quadros a cada 64 (~1 segundo)
    bne @sem_tique
    lda #ZB_Q_TIQUE
    jmp @tem_quadro
@sem_tique:
    lda #ZB_Q_PARADO
    jmp @tem_quadro

@andando:                   ; correndo: passo A na 1a metade do ciclo, B na 2a
    lda zb_cont
    cmp #ZB_PASSO
    bcc @passo_a
    lda zb_tab_base, x
    clc
    adc #$06                ; quadro B = o proximo da tabela
    jmp @tem_quadro
@passo_a:
    lda zb_tab_base, x      ; quadro A desta direcao
@tem_quadro:
    sta zb_idx              ; inicio do quadro na tabela (quadro * 6)

    ; --- atributo e espelhamento ---
    lda zb_tab_attr, x
    sta in_attr
    and #$40
    beq @sem_espelho
    lda #$01
@sem_espelho:
    sta in_xor              ; 0 = normal, 1 = espelhado

    ; --- 6 sprites ---
    ldx #IN_OAM_ZUMBI
    ldy #$00                ; Y = parte (0 a 5)
@parte:
    tya                     ; Y do sprite = zb_y + (parte / 2) * 8
    lsr a                   ; A <- linha (0, 1 ou 2)
    asl a
    asl a
    asl a                   ; A <- linha * 8
    clc
    adc zb_y
    sta OAM+0, x

    tya                     ; X do sprite = zb_x + (parte AND 1) * 8
    and #$01
    asl a
    asl a
    asl a
    clc
    adc zb_x
    sta OAM+3, x

    lda in_attr
    sta OAM+2, x

    sty in_tmp              ; tile = zb_tab_tile[zb_idx + (parte XOR in_xor)]
    tya
    eor in_xor
    clc
    adc zb_idx
    tay
    lda zb_tab_tile, y
    sta OAM+1, x
    ldy in_tmp

    inx
    inx
    inx
    inx
    iny
    cpy #$06
    bne @parte
    rts
.endproc

; -----------------------------------------------------------------------------
;  in_revelado: o tile (coluna X, linha A) da nametable ja foi revelado pela nevoa?
;  Saida: C = 1 se sim (ou se a sala nao tem nevoa).  Altera A, X, Y.
;    bit: fog_ptr[linha*4 + coluna/8], mascara fog_mask[coluna AND 7] (fog-of-war.s)
; -----------------------------------------------------------------------------
.proc in_revelado
    pha
    lda fog_on
    bne @tem_nevoa
    pla
    sec                     ; sala sem nevoa: tudo visivel
    rts
@tem_nevoa:
    pla
    asl a
    asl a                   ; A <- linha * 4
    sta in_tmp
    txa
    lsr a
    lsr a
    lsr a                   ; A <- coluna / 8
    ora in_tmp
    tay                     ; Y <- byte do mapa de bits
    txa
    and #%00000111
    tax
    lda (fog_ptr), y
    and fog_mask, x
    cmp #$01                ; C = 1 se o bit estava ligado
    rts
.endproc

; =============================================================================
; mascarado_draw: escreve os 4 sprites (2x2) do mascarado parado. Ele respira
; trocando de quadro a cada 32 quadros. Altera A, X.
; =============================================================================
.proc mascarado_draw
    lda ms_morto
    bne @esconde
    ; --- escondido na nevoa ate o personagem revelar o tile do meio dele ---
    ldx #((MS_X + 8) / 8)
    lda #((MS_Y + 8) / 8)
    jsr in_revelado         ; C = 1 se ja foi revelado
    bcs @aparece
@esconde:
    ldx #IN_OAM_MASC
    lda #$FF                ; Y = $FF: fora da tela
    sta OAM+0, x
    sta OAM+4, x
    sta OAM+8, x
    sta OAM+12, x
    rts
@aparece:
    ldx #IN_OAM_MASC

    lda #MS_Y               ; --- Y ---
    sta OAM+0, x
    sta OAM+4, x
    lda #(MS_Y + 8)
    sta OAM+8, x
    sta OAM+12, x

    lda #MS_X               ; --- X ---
    sta OAM+3, x
    sta OAM+11, x
    lda #(MS_X + 8)
    sta OAM+7, x
    sta OAM+15, x

    lda #IN_PALETA          ; --- atributo ---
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
;  TABELAS (ficam na ROM)
; -----------------------------------------------------------------------------
.segment "RODATA"

; tiles do zumbi: 6 por quadro (cima/esq, cima/dir, meio/esq, meio/dir, baixo/esq, baixo/dir)
; ($00 = tile vazio, pedaco transparente do desenho)
zb_tab_tile:
    .byte $2A, $2B, $3A, $3B, $70, $71      ; 0: baixo A
    .byte $2A, $2B, $72, $3B, $73, $74      ; 1: baixo B
    .byte $2C, $2D, $3C, $3D, $70, $71      ; 2: cima A
    .byte $2C, $2D, $75, $3D, $73, $74      ; 3: cima B
    .byte $2E, $2F, $3E, $3F, $76, $77      ; 4: andando de lado A (passo)
    .byte $2E, $2F, $3E, $3F, $07, $08      ; 5: andando de lado B (em pe)
    .byte $2E, $2F, $3E, $3F, $07, $08      ; 6: parado de lado (em pe)
    .byte $09, $0A, $3E, $3F, $07, $08      ; 7: tique (a cabeca da um tranco pra tras)
ZB_Q_PARADO = 6*6
ZB_Q_TIQUE  = 7*6

; por direcao (DIR_DOWN, DIR_UP, DIR_RIGHT, DIR_LEFT):
zb_tab_base:  .byte 0*6, 2*6, 4*6, 4*6       ; quadro A da direcao (a esquerda usa o da direita...)
zb_tab_attr:  .byte IN_PALETA, IN_PALETA, IN_PALETA, IN_PALETA | $40   ; ...espelhado

.segment "CODE"
