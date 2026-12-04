; =============================================================================
;  combate.s - dano no personagem, golpe nos inimigos e pontos
;
;  O QUE FAZ
;    - ENCOSTAR num inimigo tira 1 coracao (hud_damage). Contam os mascarados vivos
;      da sala (parados.s) e o zumbi quando ele esta aparecendo. Depois disso o
;      personagem fica CB_INVENCIVEL quadros piscando, sem levar dano de novo.
;    - VIDA EM 0: fim de jogo. A tela congela CB_FIM_QUADROS quadros (da pra ver os
;      coracoes vazios) e aparece a tela de morte (morte.s); START recomeca o jogo.
;    - GOLPE (botao A): acerta quem estiver num quadrado de 16x16 que fica CB_ALCANCE
;      pixels na frente do personagem. Cada golpe acerta no maximo 1 inimigo, 1 vez.
;        MASCARADO: morre com 1 golpe, com ou sem machado. Vale PTS_MASCARADO pontos.
;                   Morto, ele nao volta mais (so num jogo novo).
;        ZUMBI:     so o MACHADO acerta, e ele NUNCA morre. Cada machadada faz ele
;                   sumir, igual a quando o tempo dele acaba (volta ZB_TEMPO_SUMIDO
;                   depois, em outro lugar). Nao da pontos.
;
;  O QUE ALTERAR NO main.s (3 linhas):
;     .include "combate.s"         depois de .include "hud.s"
;     start_game:  jsr combate_init     (depois de jsr inimigos_init)
;     state_game:  jsr combate_update   (depois de jsr parados_update)
;  No parados.s: quem tem ms_morto = 1 nao e desenhado (1 byte por mascarado).
;  As variaveis cb_* ficam no variaveis.s (secao COMBATE).
;  "Perto" (cb_perto) e a mesma conta das chaves e do machado: |dx| < N e |dy| < N,
;  em 8 bits sem sinal. As caixas sao os 16x16 do personagem (player_x, player_y), de
;  cada mascarado (ms_tab_x, ms_tab_y) e dos pes do zumbi (zb_x, zb_y + ZB_PES).
; =============================================================================

; -----------------------------------------------------------------------------
;  MODO DE TESTE: personagem invencivel (nao toma dano)
;  Liga segurando SELECT ao apertar START na tela inicial (start_game, main.s):
;  start_game poe modo_teste = 1 e a tela "O HOSPITAL" mostra "MODO TESTE".
;  Cada partida nova decide de novo. So mexe no cb_toque; o golpe, os pontos e o
;  resto continuam iguais.
; -----------------------------------------------------------------------------
; -----------------------------------------------------------------------------
;  CONFIGURACAO
; -----------------------------------------------------------------------------
CB_INVENCIVEL  = 114        ; quadros sem levar dano depois de apanhar (60 = 1 segundo; 114 = 1,9 s)
CB_ZUMBI_SOME  = 6          ; o zumbi some quando faltam esses quadros pro fim do pisca (6 = 0,1 s)
CB_PISCA       = %00000100  ; bit de cb_invencivel que pisca o personagem (troca a cada 4 quadros)
CB_OAM_PISCA   = $00        ; sprites que piscam: personagem ($00-$0F) e machado na mao ($10-$1F)
CB_TOQUE       = 12         ; |dx| e |dy| menores que isso = encostou (os desenhos tem 16)
CB_ALCANCE     = 12         ; quantos pixels na frente do personagem fica o quadrado do golpe
CB_GOLPE       = 14         ; |dx| e |dy| menores que isso (golpe x inimigo) = acertou
CB_FIM_QUADROS = 120        ; quanto tempo a tela congela no fim de jogo (120 = 2 segundos)
PTS_MASCARADO  = 100        ; pontos do mascarado (hud_add_score aceita de 0 a 255)


.segment "CODE"

; =============================================================================
; combate_init: chamado uma vez em start_game (depois de inimigos_init).
; Todo mundo vivo, personagem sem piscar. Altera A, X.
; =============================================================================
.proc combate_init
    lda #0
    sta cb_invencivel
    sta cb_acertou
    ldx #(MS_QTD - 1)       ; todos os mascarados vivos (parados.s)
@vivo:
    sta ms_morto, x
    dex
    bpl @vivo
    ldx #(MS_VISTO_BYTES - 1)
@nao_visto:
    sta ms_visto, x         ; e nenhum apareceu ainda (o susto toca de novo)
    dex
    bpl @nao_visto
    rts
.endproc

; =============================================================================
; combate_update: chamado todo quadro, depois de parados_update (os inimigos ja
; andaram e ja estao na OAM). Altera A, X, Y.
; =============================================================================
.proc combate_update
    jsr cb_golpe            ; primeiro o golpe: quem morre agora nao machuca
    jsr cb_toque            ; depois o dano por encostar
    jmp cb_pisca            ; por ultimo o pisca, que mexe na OAM (tail call)
.endproc

; =============================================================================
; cb_golpe: o personagem esta atacando? Monta o quadrado do golpe e testa os
; mascarados. Se nao acertou nenhum, testa o zumbi (cb_machadada).
; =============================================================================
.proc cb_golpe
    lda attack_timer
    beq @fim                ; nao esta atacando
    cmp #ATTACK_FRAMES
    bne :+                  ; ataque no meio: cb_acertou continua como esta
    lda #0                  ; 1o quadro do ataque (update_player acabou de por
    sta cb_acertou          ; ATTACK_FRAMES): golpe novo, ainda nao acertou ninguem
:
    lda cb_acertou
    bne @fim                ; este golpe ja acertou alguem: nao acerta de novo

    ; --- quadrado do golpe: o 16x16 do personagem, CB_ALCANCE pixels pra frente ---
    ldx player_dir
    lda player_x
    clc
    adc cb_tab_dx, x
    sta cb_ax
    lda player_y
    clc
    adc cb_tab_dy, x
    sta cb_ay
    lda #CB_GOLPE
    sta cb_dist

    ; --- mascarados: morrem com qualquer golpe ---
    jsr cb_mascarado        ; C = 1 se o golpe pegou num mascarado (X = qual)
    bcc @zumbi
    lda #1
    sta ms_morto, x         ; parados.s para de desenhar ele
    sta cb_acertou
    lda #SFX_INIMIGO        ; som do inimigo acertado (musica.s). Altera A, X, Y
    jsr sfx_toca
    lda #PTS_MASCARADO
    jmp hud_add_score       ; soma os pontos e atualiza o HUD (tail call)
@zumbi:
    jmp cb_machadada        ; (tail call)
@fim:
    rts
.endproc

; =============================================================================
; cb_machadada: so o machado acerta o zumbi. Acertou: ele some e volta depois,
; em outro lugar. Ele nunca morre, nao importa quantas machadadas leve.
; Entrada: cb_ax, cb_ay, cb_dist = quadrado do golpe (cb_golpe).  Altera A, X, Y.
; =============================================================================
.proc cb_machadada
    lda items
    and #ITEM_AXE
    beq @fim                ; sem machado: o golpe nao faz nada no zumbi
    jsr cb_zumbi            ; C = 1 se ele esta aparecendo (cb_ex, cb_ey = pes dele)
    bcc @fim
    jsr cb_perto
    bcc @fim
    lda #1
    sta cb_acertou
    lda #SFX_INIMIGO        ; o mesmo som quando a machadada faz o zumbi sumir
    jsr sfx_toca

    ; --- some, igual a quando o tempo dele acaba (inimigos.s) ---
    lda #ZB_SUMIDO
    sta zb_estado
    lda #0
    sta zb_moveu
    lda #<ZB_TEMPO_SUMIDO
    sta zb_tempo
    lda #>ZB_TEMPO_SUMIDO
    sta zb_tempo+1

@fim:
    rts
.endproc

; =============================================================================
; cb_toque: o personagem encostou num inimigo? Tira 1 coracao, se ele nao estiver
; piscando. Se a vida acabou, fim de jogo.  Altera A, X, Y.
; =============================================================================
.proc cb_toque
    lda modo_teste
    bne @fim                ; MODO DE TESTE (SELECT+START na tela inicial): nunca toma dano
    lda cb_invencivel
    bne @fim                ; piscando: nao leva dano
    lda player_x            ; caixa do personagem
    sta cb_ax
    lda player_y
    sta cb_ay
    lda #CB_TOQUE
    sta cb_dist

    jsr cb_mascarado        ; C = 1 se encostou num mascarado
    bcs @apanha
    jsr cb_zumbi
    bcc @fim
    jsr cb_perto
    bcc @fim                ; nao encostou em ninguem
@apanha:
    lda #SFX_DANO           ; som de dano (musica.s). Altera A, X, Y
    jsr sfx_toca
    lda #CB_INVENCIVEL
    sta cb_invencivel
    jsr hud_damage          ; hp - 1 e o HUD atualiza (hud.s)
    lda hp
    bne @fim
    jmp cb_fim_de_jogo      ; acabou a vida (nao volta)
@fim:
    rts
.endproc

; =============================================================================
; cb_pisca: enquanto cb_invencivel > 0, conta pra baixo e esconde o personagem (e o
; machado da mao) metade do tempo. Roda depois de draw_player e machado_update, que
; ja escreveram esses sprites neste quadro.
; Quando faltam CB_ZUMBI_SOME quadros, o zumbi some (igual a quando o tempo dele
; acaba), se estiver aparecendo.  Altera A, X.
; =============================================================================
.proc cb_pisca
    lda cb_invencivel
    beq @fim
    dec cb_invencivel

    ; --- zumbi some um pouco antes do fim do pisca (usa X: A guarda o valor de antes do dec) ---
    ldx cb_invencivel
    cpx #CB_ZUMBI_SOME
    bne @pisca              ; ainda nao e a hora
    ldx zb_estado
    beq @pisca              ; ZB_SUMIDO = 0: ja esta sumido, nao mexe no tempo dele
    ldx #ZB_SUMIDO
    stx zb_estado
    ldx #0
    stx zb_moveu
    ldx #<ZB_TEMPO_SUMIDO
    stx zb_tempo
    ldx #>ZB_TEMPO_SUMIDO
    stx zb_tempo+1

@pisca:
    and #CB_PISCA           ; A ainda tem o valor de antes do dec
    beq @fim                ; nesta metade do tempo ele aparece
    lda #$FF                ; Y = $FF: fora da tela
    ldx #CB_OAM_PISCA
@esconde:
    sta OAM+0, x
    inx
    inx
    inx
    inx
    cpx #(CB_OAM_PISCA + 8*4)   ; 8 sprites: personagem (4) + machado na mao (4)
    bne @esconde
@fim:
    rts
.endproc


; =============================================================================
; cb_fim_de_jogo: a vida acabou. Congela a tela CB_FIM_QUADROS quadros (o NMI
; continua mandando a OAM e o HUD, entao aparecem os coracoes vazios) e mostra
; a tela de morte (morte.s), que espera START e recomeca pelo reset. Nao volta.
; =============================================================================
.proc cb_fim_de_jogo
    lda #MUS_MORTE          ; a vinheta da morte comeca junto com a tela congelada
    jsr musica_toca         ; altera A, X, Y
    ldx #CB_FIM_QUADROS
@quadro:
    lda nmi_ready           ; espera o proximo NMI (1 quadro)
    beq @quadro
    lda #0
    sta nmi_ready
    dex
    bne @quadro
    jmp morte_tela
.endproc

; -----------------------------------------------------------------------------
;  cb_mascarado: algum mascarado vivo desta sala esta perto de (cb_ax, cb_ay)?
;  (perto = cb_perto, com cb_dist). Testa todos, na ordem da tabela do parados.s.
;  Saida: C = 1 se sim, e X = qual (coluna das tabelas ms_tab_*).  Altera A, X.
; -----------------------------------------------------------------------------
.proc cb_mascarado
    ldx #0
@cada:
    lda ms_tab_sala, x
    cmp room
    bne @prox               ; outra sala
    lda ms_morto, x
    bne @prox               ; ja morreu
    lda ms_tab_x, x
    sta cb_ex
    lda ms_tab_y, x
    sta cb_ey
    jsr cb_perto            ; C = 1 se perto. Altera A (X fica)
    bcs @fim                ; achou: volta com C = 1 e X = ele
@prox:
    inx
    cpx #MS_QTD
    bne @cada
    clc                     ; nenhum perto
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  cb_zumbi: C = 1 se o zumbi esta aparecendo (nao SUMIDO). Se esta, poe os pes
;  dele (os 16x16 de baixo) em cb_ex, cb_ey.  Altera A.
; -----------------------------------------------------------------------------
.proc cb_zumbi
    lda zb_estado
    beq @nao                ; ZB_SUMIDO = 0
    lda zb_x
    sta cb_ex
    lda zb_y
    clc
    adc #ZB_PES
    sta cb_ey
    sec
    rts
@nao:
    clc
    rts
.endproc

; -----------------------------------------------------------------------------
;  cb_perto: |cb_ax - cb_ex| < cb_dist  e  |cb_ay - cb_ey| < cb_dist ?
;  Saida: C = 1 se perto.  Altera A.
;  Conta: d = a - e (da a volta se negativo); d + dist fica entre 0 e 2*dist-1 so se
;  estiver perto.
; -----------------------------------------------------------------------------
.proc cb_perto
    lda cb_dist
    asl a
    sta cb_tmp              ; largura da janela = 2 * cb_dist
    lda cb_ax
    sec
    sbc cb_ex
    clc
    adc cb_dist
    cmp cb_tmp
    bcs @longe              ; longe em X
    lda cb_ay
    sec
    sbc cb_ey
    clc
    adc cb_dist
    cmp cb_tmp
    bcs @longe              ; longe em Y
    sec
    rts
@longe:
    clc
    rts
.endproc

; -----------------------------------------------------------------------------
;  TABELAS (ficam na ROM)
; -----------------------------------------------------------------------------
.segment "RODATA"

; quadrado do golpe em relacao ao personagem, por direcao (DIR_DOWN, DIR_UP, DIR_RIGHT, DIR_LEFT)
cb_tab_dx: .lobytes 0,          0,           CB_ALCANCE, -CB_ALCANCE
cb_tab_dy: .lobytes CB_ALCANCE, -CB_ALCANCE, 0,          0

.segment "CODE"
