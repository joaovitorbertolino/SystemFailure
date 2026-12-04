; =============================================================================
;  musica.s - motor de som: toca as musicas de musica_dados.s
;
;  O QUE FAZ
;    Toca 1 musica por vez, nos 4 canais do chip de som do NES (pulso 1, pulso 2,
;    triangulo e ruido), repetindo sem parar. Quem escolhe a musica e o jogo:
;       musica_toca   A = MUS_*  (se ja esta tocando essa, nao recomeca)
;                     MUS_TITULO (reset), MUS_HOSPITAL e MUS_PERSEGUE repetem sem parar. MUS_MORTE
;                     (cb_fim_de_jogo e morte_tela) e MUS_VITORIA (vitoria_tela) tocam 1 vez.
;       musica_para   silencio
;       musica_escolhe  chamada todo quadro no jogo: zumbi aparecendo -> MUS_PERSEGUE,
;                     senao MUS_HOSPITAL
;    musica_update roda no fim do NMI, 1 vez por quadro (60 por segundo).
;
;  AS MUSICAS ficam em tools/musica/compor.py, que gera src/musica_dados.s e um WAV
;  de cada musica em build/musica/ para ouvir. Nao edite musica_dados.s a mao.
;
;  FORMATO DE UM CANAL (bytes, lidos em ordem):
;    $00-$47 d    nota (indice em mus_per_lo/hi, 0 = C2) por d quadros
;                 (no ruido: periodo do ruido, 0 = agudo ... 15 = grave)
;    $FE d        pausa (silencio) por d quadros
;    $FD i        instrumento. Pulso: duty (bits 7-6) + volume (bits 3-0).
;                 Ruido: o byte do $400C ($30 + volume = volume fixo)
;    $FC r        decaimento do pulso: o volume cai 1 a cada r quadros, ate 1 (0 = nao cai)
;    $FB          fim: o canal fica em silencio ate tocar outra musica (vinhetas)
;    $FF          volta para o comeco do canal
;
;  MEMORIA: so zero page (43 bytes), nenhuma RAM normal. Os dados de cada canal ficam
;  em pares: X = canal * 2 (0, 2, 4, 6) indexa os 5 vetores de 8 bytes abaixo, e
;  Y = canal * 4 indexa os registradores do canal ($4000, $4004, $4008, $400C).
; =============================================================================

MUS_NENHUMA = $FF

.segment "ZEROPAGE"
mus_ptr:   .res 8           ; [X], [X+1] = onde o canal esta lendo
mus_ini:   .res 8           ; [X], [X+1] = comeco do canal (o $FF volta pra ca)
mus_tv:    .res 8           ; [X] = quadros que faltam na nota | [X+1] = instrumento
mus_vd:    .res 8           ; [X] = volume atual (pulso)       | [X+1] = decaimento
mus_dh:    .res 8           ; [X] = contador do decaimento     | [X+1] = ultimo byte alto do periodo (pulso)
mus_song:  .res 1           ; musica tocando (MUS_*), MUS_NENHUMA = silencio
mus_nota:  .res 1           ; nota sendo tocada (temporario)
mus_x:     .res 1           ; guarda o X (canal) enquanto X indexa a tabela de periodos

.segment "CODE"

; =============================================================================
; musica_init: chamado 1 vez no reset, com o NMI ainda desligado. Liga os 4 canais.
; =============================================================================
.proc musica_init
    lda #MUS_NENHUMA
    sta mus_song
    lda #%00001111          ; liga pulso 1, pulso 2, triangulo e ruido
    sta $4015
    jmp mus_silencio        ; (tail call)
.endproc

; =============================================================================
; musica_para: silencio. Pode ser chamada com o NMI ligado. Altera A.
; =============================================================================
.proc musica_para
    lda #MUS_NENHUMA
    sta mus_song            ; primeiro: a partir daqui o NMI nao mexe mais no som
    jmp mus_silencio
.endproc

; -----------------------------------------------------------------------------
;  mus_silencio: volume 0 nos 4 canais (sem desligar no $4015). Altera A.
; -----------------------------------------------------------------------------
.proc mus_silencio
    lda #$30                ; pulso/ruido: volume fixo 0
    sta $4000
    sta $4004
    sta $400C
    lda #$80                ; triangulo: contador linear 0 = mudo
    sta $4008
    rts
.endproc

; =============================================================================
; musica_toca: comeca a musica A (MUS_*). Se ela ja esta tocando, nao faz nada.
; Pode ser chamada com o NMI ligado.  Altera A, X, Y.
; =============================================================================
.proc musica_toca
    cmp mus_song
    beq @fim                ; ja esta tocando: deixa continuar
    pha
    lda #MUS_NENHUMA
    sta mus_song            ; o NMI para de tocar enquanto os ponteiros mudam
    jsr mus_silencio
    pla
    pha
    asl a
    asl a
    tay                     ; Y <- musica * 4: 1a linha dela em mus_tab_lo/hi
    ldx #0
@canal:
    lda mus_tab_lo, y
    sta mus_ptr, x
    sta mus_ini, x
    lda mus_tab_hi, y
    sta mus_ptr+1, x
    sta mus_ini+1, x
    lda #1
    sta mus_tv, x           ; le o 1o evento ja no proximo quadro
    lda #0
    sta mus_tv+1, x         ; instrumento padrao (cada canal define o seu no comeco)
    sta mus_vd, x
    sta mus_vd+1, x
    lda #$FF
    sta mus_dh+1, x         ; forca escrever o byte alto do periodo na 1a nota
    iny
    inx
    inx
    cpx #8
    bne @canal
    pla
    sta mus_song            ; por ultimo: agora o NMI comeca a tocar
@fim:
    rts
.endproc

; =============================================================================
; musica_escolhe: chamada todo quadro no jogo (state_game, main.s). Zumbi
; aparecendo -> musica de perseguicao. Sumido -> musica do hospital.
; =============================================================================
.proc musica_escolhe
    lda zb_estado
    beq @hospital           ; ZB_SUMIDO = 0
    lda mus_song
    cmp #MUS_PERSEGUE
    beq @fim                ; ja esta na perseguicao: nada muda
    lda #MUS_PERSEGUE       ; o zumbi ACABOU de aparecer:
    jsr musica_toca
    lda #SFX_GRITO          ;   grito por cima da musica nova
    jmp sfx_toca
@fim:
    rts
@hospital:
    lda #MUS_HOSPITAL
    jmp musica_toca
.endproc

; =============================================================================
; musica_update: chamado no fim do NMI, 1 vez por quadro. Altera A, X, Y
; (o NMI guarda os tres).
; =============================================================================
.proc musica_update
    lda mus_song
    bmi @fim                ; MUS_NENHUMA: silencio
    ldx #0                  ; X = canal * 2
    ldy #0                  ; Y = canal * 4 (registradores do canal)
@canal:
    dec mus_tv, x
    bne @segue              ; a nota continua
    jsr mus_le              ; acabou: le o proximo evento
    jmp @prox
@segue:
    cpx #4
    bcs @prox               ; so os pulsos (X = 0 e 2) tem decaimento
    jsr mus_decai
@prox:
    iny
    iny
    iny
    iny
    inx
    inx
    cpx #8
    bne @canal
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  mus_byte: A <- proximo byte do canal X e avanca. X, Y intactos.
; -----------------------------------------------------------------------------
.proc mus_byte
    lda (mus_ptr, x)
    inc mus_ptr, x
    bne :+
    inc mus_ptr+1, x
:   rts
.endproc

; -----------------------------------------------------------------------------
;  mus_le: le eventos do canal X ate achar uma nota ou pausa, e toca.  X, Y intactos.
; -----------------------------------------------------------------------------
.proc mus_le
@evento:
    jsr mus_byte
    cmp #$FF
    bne @nao_fim
    lda mus_ini, x          ; $FF: volta pro comeco do canal
    sta mus_ptr, x
    lda mus_ini+1, x
    sta mus_ptr+1, x
    jmp @evento
@nao_fim:
    cmp #$FD
    bne @nao_inst
    jsr mus_byte            ; $FD i: instrumento
    sta mus_tv+1, x
    jmp @evento
@nao_inst:
    cmp #$FC
    bne @nao_dec
    jsr mus_byte            ; $FC r: decaimento
    sta mus_vd+1, x
    jmp @evento
@nao_dec:
    cmp #$FB
    bne @nao_para
    ; $FB: o canal acaba. Volta o ponteiro para o $FB e fica em pausa: daqui a 255
    ; quadros le o $FB de novo, e assim para sempre (ate tocar outra musica).
    lda mus_ptr, x
    bne :+
    dec mus_ptr+1, x
:   dec mus_ptr, x
    lda #255
    sta mus_tv, x
    jmp @pausa
@nao_para:
    sta mus_nota
    jsr mus_byte            ; duracao
    sta mus_tv, x
    lda mus_nota
    cmp #$FE
    bne @nota

    ; ---------- pausa ----------
@pausa:
    lda #0
    sta mus_vd, x           ; volume 0: o decaimento nao religa o som
    cpx #4
    beq @pausa_tri
    jsr mus_livre
    bne @sai                ; um efeito sonoro esta usando o canal: nao escreve
    lda mus_tv+1, x         ; pulso/ruido: o instrumento com volume 0
    and #$C0
    ora #$30
    sta $4000, y
    rts
@pausa_tri:
    lda #$80
    sta $4008
    rts

@nota:
    cpx #4
    beq @tri
    bcs @ruido

    ; ---------- pulso ----------
    lda mus_tv+1, x
    and #$0F
    sta mus_vd, x           ; volume inicial = o do instrumento
    lda mus_vd+1, x
    sta mus_dh, x           ; recomeca o contador do decaimento
    jsr mus_livre
    bne @sai                ; um efeito sonoro esta usando o canal: nao escreve
    lda mus_tv+1, x
    ora #$30                ; volume fixo, sem contador de duracao
    sta $4000, y
    lda #$08                ; sweep desligado (o "negate" evita mudo nas notas graves)
    sta $4001, y
    stx mus_x               ; guarda o canal: X vai indexar a tabela de periodos
    ldx mus_nota
    lda mus_per_lo, x
    sta $4002, y
    lda mus_per_hi, x
    ldx mus_x               ; X de volta = canal
    cmp mus_dh+1, x
    beq @mesmo_alto         ; byte alto igual: nao escreve ($4003 reinicia a onda e estala)
    sta mus_dh+1, x
    ora #$08                ; contador de duracao != 0 (senao o canal fica mudo)
    sta $4003, y
@mesmo_alto:
    rts

@tri:
    ldx mus_nota
    lda #$FF                ; contador linear no maximo: toca enquanto nao mandar parar
    sta $4008
    lda mus_per_lo, x
    sta $400A
    lda mus_per_hi, x
    ora #$08
    sta $400B
    ldx #4                  ; X de volta = canal do triangulo
    rts

@ruido:
    jsr mus_livre
    bne @sai                ; um efeito sonoro esta usando o ruido: nao escreve
    lda mus_tv+1, x
    sta $400C
    lda mus_nota
    sta $400E
    lda #$08
    sta $400F               ; recomeca o envelope
@sai:
    rts
.endproc

; -----------------------------------------------------------------------------
;  mus_decai: pulso X: o volume cai 1 a cada mus_vd+1 quadros, ate 1.  X, Y intactos.
; -----------------------------------------------------------------------------
.proc mus_decai
    lda mus_vd+1, x
    beq @fim                ; sem decaimento
    dec mus_dh, x
    bne @fim
    sta mus_dh, x           ; recomeca o contador
    lda mus_vd, x
    cmp #2
    bcc @fim                ; ja esta no minimo (ou em pausa)
    dec mus_vd, x
    jsr mus_livre
    bne @fim                ; um efeito sonoro esta usando o canal: nao escreve
    lda mus_tv+1, x
    and #$C0
    ora #$30
    ora mus_vd, x
    sta $4000, y
@fim:
    rts
.endproc

; =============================================================================
;  EFEITOS SONOROS
;
;  Um efeito usa o pulso 2 e/ou o ruido por alguns quadros. Enquanto ele toca, a
;  musica continua andando nesse canal, mas sem escrever no chip (mus_livre). Quando
;  o efeito acaba, o canal fica mudo ate a proxima nota da musica.
;     sfx_toca   A = SFX_* (musica_dados.s). Um efeito novo no mesmo canal corta o antigo.
;  sfx_update roda no NMI, logo ANTES de musica_update: assim, no quadro em que o efeito
;  acaba, o canal ja esta livre quando a musica toca a nota seguinte.
;
;  FORMATO (gerado pelo compor.py): 1 linha por quadro, $FF no fim.
;    pulso 2: valor do $4004 (duty e volume), periodo baixo, periodo alto
;    ruido:   valor do $400C (volume), valor do $400E (periodo)
;  SLOTS: X = 0 pulso 2, X = 2 ruido (ponteiros em pares, como na musica).
; =============================================================================

.segment "ZEROPAGE"
sfx_ptr:   .res 4           ; [0],[1] = pulso 2 | [2],[3] = ruido
sfx_on:    .res 4           ; [0] = 1 se o pulso 2 esta tocando efeito | [2] = o mesmo para o ruido
sfx_hi:    .res 1           ; ultimo periodo alto escrito no $4007 pelo efeito

.segment "CODE"

; =============================================================================
; sfx_toca: comeca o efeito A (SFX_*). Pode ser chamada com o NMI ligado.
; Altera A, X, Y.
; =============================================================================
.proc sfx_toca
    tay                     ; Y <- efeito
    lda sfx_tab_p_hi, y
    beq @sem_pulso          ; ponteiro 0: o efeito nao usa o pulso 2
    ldx #0
    stx sfx_on              ; o NMI para de ler enquanto o ponteiro muda
    sta sfx_ptr+1
    lda sfx_tab_p_lo, y
    sta sfx_ptr
    lda #$08
    sta $4005               ; sweep desligado
    lda #$FF
    sta sfx_hi              ; forca escrever o $4007 no 1o quadro
    lda #1
    sta sfx_on              ; por ultimo: o NMI comeca a tocar
@sem_pulso:
    lda sfx_tab_r_hi, y
    beq @fim
    ldx #0
    stx sfx_on+2
    sta sfx_ptr+3
    lda sfx_tab_r_lo, y
    sta sfx_ptr+2
    lda #$08
    sta $400F               ; contador de duracao do ruido != 0
    lda #1
    sta sfx_on+2
@fim:
    rts
.endproc

; =============================================================================
; sfx_update: chamado no NMI, antes de musica_update. Altera A, X, Y.
; =============================================================================
.proc sfx_update
    ; ---------- pulso 2 ----------
    lda sfx_on
    beq @ruido
    ldx #0
    lda (sfx_ptr, x)
    cmp #$FF
    beq @fim_pulso
    sta $4004
    jsr sfx_avanca
    lda (sfx_ptr, x)
    sta $4006
    jsr sfx_avanca
    lda (sfx_ptr, x)
    jsr sfx_avanca
    cmp sfx_hi
    beq @ruido              ; periodo alto igual: nao escreve (o $4007 estala)
    sta sfx_hi
    ora #$08
    sta $4007
    jmp @ruido
@fim_pulso:
    lda #0
    sta sfx_on              ; devolve o canal para a musica:
    sta mus_vd+2            ;   volume 0, para o decaimento nao religar a nota antiga
    lda #$FF
    sta mus_dh+3            ;   a proxima nota escreve o periodo alto de novo
    lda #$30
    sta $4004               ;   e mudo ate a proxima nota

    ; ---------- ruido ----------
@ruido:
    lda sfx_on+2
    beq @fim
    ldx #2
    lda (sfx_ptr, x)
    cmp #$FF
    beq @fim_ruido
    sta $400C
    jsr sfx_avanca
    lda (sfx_ptr, x)
    sta $400E
    jmp sfx_avanca          ; (tail call)
@fim_ruido:
    lda #0
    sta sfx_on+2
    lda #$30
    sta $400C
@fim:
    rts
.endproc

; -----------------------------------------------------------------------------
;  sfx_avanca: o ponteiro do slot X anda 1 byte. A, X, Y intactos.
; -----------------------------------------------------------------------------
.proc sfx_avanca
    inc sfx_ptr, x
    bne :+
    inc sfx_ptr+1, x
:   rts
.endproc

; -----------------------------------------------------------------------------
;  mus_livre: a musica pode escrever no chip pelo canal X (canal * 2)?
;  Z = 1 se pode (nenhum efeito tocando nele). Altera A.  X, Y intactos.
; -----------------------------------------------------------------------------
.proc mus_livre
    cpx #2
    beq @pulso2
    cpx #6
    beq @ruido
    lda #0                  ; pulso 1 e triangulo: sempre livres
    rts
@pulso2:
    lda sfx_on
    rts
@ruido:
    lda sfx_on+2
    rts
.endproc
