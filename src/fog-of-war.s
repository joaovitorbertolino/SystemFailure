; =============================================================================
;  fog-of-war.s - nevoa: nas salas com nevoa so aparece o que o personagem
;                 ja viu
;
;  Cada sala com nevoa tem um mapa de bits na RAM (fog_bits), 1 bit por tile
;  da nametable (32x30 = 960 tiles = 120 bytes). Bit 1 = tile descoberto.
;  Os bits nunca sao apagados (so no reset), entao sair e voltar pra sala
;  mantem o que ja foi descoberto.
;
;  Tile escondido = FOG_TILE (todo na cor 0 = cor de fundo da paleta).
;  A colisao continua usando a nametable da ROM, entao as paredes escondidas
;  continuam sendo parede.
;
;  Quem usa:
;    load_room     -> fog_room_setup (com a tela desligada)
;    loop do jogo  -> fog_update (todo quadro, depois de check_doors)
;    NMI           -> fog_flush (manda pra PPU os tiles descobertos)
;
;  Quais salas tem nevoa: tabela room_fog em salas.s.
; =============================================================================
.segment "CODE"

; =============================================================================
; fog_room_setup: prepara a nevoa da sala X e copia a nametable pra PPU
;   entrada: X = sala, ptr = nametable da sala, player_x/y ja na chegada
;   so chamar com a renderizacao (e o NMI) desligados
; =============================================================================
.proc fog_room_setup
    lda #0
    sta fog_count           ; descarta tiles pendentes da sala anterior

    lda room_fog, x
    sta fog_on
    bne @fog
    jmp porta_load_nametable ; sala sem nevoa: copia tudo, com as portas certas (termina com rts)

@fog:
    lda fog_mem_lo, x       ; mapa de bits desta sala
    sta fog_ptr
    lda fog_mem_hi, x
    sta fog_ptr+1

    ; descobre o quadrado em volta do personagem direto nos bits;
    ; a copia da nametable logo abaixo ja mostra esses tiles
    lda #1
    sta fog_direct
    jsr fog_reveal
    lda #0
    sta fog_direct
    ; (cai em fog_load_nametable)
.endproc

; =============================================================================
; fog_load_nametable: copia a nametable (ptr) pra $2000 trocando os tiles
;                     nao descobertos por FOG_TILE. Os 64 bytes de atributo
;                     vao sem mudanca.
; =============================================================================
.proc fog_load_nametable
    lda $2002
    lda #$20
    sta $2006
    lda #$00
    sta $2006

    lda #0
    sta fog_i               ; byte do mapa de bits (0 a FOG_BYTES-1)
@byte:
    ldy fog_i
    lda (fog_ptr), y
    sta fog_tmp             ; 8 bits = 8 tiles seguidos (bit 0 = o primeiro)
    ldy #0
@bit:
    lda (ptr), y            ; tile de verdade
    lsr fog_tmp             ; C = bit deste tile
    bcs @show
    lda #FOG_TILE           ; nao descoberto: tile vazio
@show:
    jsr porta_tile          ; PORTAS: aberta ou fechada, conforme os itens (FOG_TILE passa sem mudar)
    sta $2007
    iny
    cpy #8
    bne @bit

    lda ptr                 ; ptr += 8
    clc
    adc #8
    sta ptr
    bcc :+
    inc ptr+1
:
    inc fog_i
    lda fog_i
    cmp #FOG_BYTES
    bne @byte

    ; --- atributos (ptr ja esta no byte 960) ---
    ldy #0
@attr:
    lda (ptr), y
    sta $2007
    iny
    cpy #64
    bne @attr
    rts
.endproc

; =============================================================================
; fog_update: todo quadro. Descobre o quadrado em volta do personagem e poe
;             os tiles novos na fila que o NMI manda pra PPU.
; =============================================================================
.proc fog_update
    lda fog_on
    beq @done
    jmp fog_reveal          ; termina com rts
@done:
    rts
.endproc

; =============================================================================
; fog_reveal: marca como descobertos os tiles do quadrado FOG_SIZE x FOG_SIZE
;             centrado no personagem, aumentado ate fechar blocos 2x2 inteiros
;             (o mesmo bloco 16x16 das paredes e da paleta).
;   fog_direct = 1: so marca os bits (tela desligada, sem fila)
;   fog_direct = 0: tambem poe cada tile novo na fila fog_buf. Se a fila
;                   enche, o resto fica pro proximo quadro.
; =============================================================================
.proc fog_reveal
    ; --- coluna inicial e final (em tiles), presas na tela ---
    lda player_x
    sec
    sbc #(FOG_SIZE*4 - 8)   ; centro do sprite (+8) menos meio quadrado
    bcs :+
    lda #0                  ; ficou negativo: comeca no tile 0
:
    lsr a
    lsr a
    lsr a
    sta fog_x0
    clc
    adc #(FOG_SIZE - 1)
    ora #1                  ; termina no fim de um bloco 2x2 (tile impar)
    cmp #32
    bcc :+
    lda #31
:
    sta fog_x1
    lda fog_x0
    and #%11111110          ; comeca no inicio de um bloco 2x2 (tile par)
    sta fog_x0

    ; --- linha inicial e final ---
    lda player_y
    sec
    sbc #(FOG_SIZE*4 - 8)   ; centro do sprite (+8) menos meio quadrado
    bcs :+
    lda #0                  ; ficou negativo: comeca no tile 0
:
    lsr a
    lsr a
    lsr a
    sta fog_y0
    clc
    adc #(FOG_SIZE - 1)
    ora #1                  ; termina no fim de um bloco 2x2 (tile impar)
    cmp #30
    bcc :+
    lda #29
:
    sta fog_y1
    lda fog_y0
    and #%11111110          ; comeca no inicio de um bloco 2x2 (tile par)
    bne :+
    lda #1                  ; linha 0 e do HUD (hud.s): a nevoa nao mexe nela,
:                           ; senao o HUD de exemplo da nametable apaga o real
    sta fog_y0

    lda #0
    sta fog_n               ; bytes usados na fila neste quadro

    lda fog_y0
    sta fog_ty
@row:
    lda fog_x0
    sta fog_tx
@col:
    ; --- byte do mapa de bits = ty*4 + tx/8 ---
    lda fog_ty
    asl a
    asl a
    sta fog_tmp
    lda fog_tx
    lsr a
    lsr a
    lsr a
    ora fog_tmp
    tay
    ; --- bit = tx AND 7 ---
    lda fog_tx
    and #%00000111
    tax
    lda fog_mask, x
    sta fog_tmp

    lda (fog_ptr), y
    and fog_tmp
    bne @next               ; ja descoberto

    lda fog_direct
    bne @mark               ; tela desligada: nao precisa de fila
    lda fog_n
    cmp #(FOG_BUF_MAX*3)
    bcs @next               ; fila cheia: fica pro proximo quadro

    ; --- fila: endereco na PPU ($2000 + ty*32 + tx) e o tile ---
    ;   alto  = $20 + ty/8
    ;   baixo = (ty AND 7)*32 + tx
    ldx fog_n
    lda fog_ty
    lsr a
    lsr a
    lsr a
    sta fog_hi              ; ty/8 (byte alto do indice na nametable)
    ora #$20
    sta fog_buf, x
    lda fog_ty
    asl a
    asl a
    asl a
    asl a
    asl a
    ora fog_tx
    sta fog_buf+1, x
    sta fog_lo

    ; tile de verdade = map_ptr[ty*32 + tx]
    lda map_ptr
    sta col_ptr
    lda map_ptr+1
    clc
    adc fog_hi
    sta col_ptr+1
    sty fog_i               ; guarda o byte do mapa de bits
    ldy fog_lo
    lda (col_ptr), y
    jsr porta_tile          ; PORTAS: aberta ou fechada, conforme os itens do jogador
    sta fog_buf+2, x
    ldy fog_i

    txa
    clc
    adc #3
    sta fog_n

@mark:
    lda (fog_ptr), y
    ora fog_tmp
    sta (fog_ptr), y

@next:
    lda fog_tx
    cmp fog_x1
    inc fog_tx
    bcc @col                ; tx (antes do inc) < x1: proxima coluna
    lda fog_ty
    cmp fog_y1
    inc fog_ty
    bcc @row

    lda fog_direct
    bne @done
    lda fog_n
    sta fog_count           ; por ultimo: o NMI so ve a fila pronta
@done:
    rts
.endproc

; =============================================================================
; fog_flush: chamado pelo NMI (no vblank). Escreve na PPU os tiles da fila.
;   Altera A, X.
; =============================================================================
.proc fog_flush
    lda fog_count
    beq @done
    lda $2002               ; zera o latch do $2006
    ldx #0
@loop:
    lda fog_buf, x
    sta $2006
    lda fog_buf+1, x
    sta $2006
    lda fog_buf+2, x
    sta $2007
    inx
    inx
    inx
    cpx fog_count
    bne @loop

    lda #0
    sta fog_count
    lda #PPUCTRL_GAME       ; $2006 mexe na nametable da rolagem: restaura
    sta $2000
@done:
    rts
.endproc

.segment "RODATA"

fog_mask: .byte $01, $02, $04, $08, $10, $20, $40, $80

; endereco do mapa de bits de cada sala
fog_mem_lo:
.repeat NUM_ROOMS, i
    .byte <(fog_bits + i*FOG_BYTES)
.endrepeat
fog_mem_hi:
.repeat NUM_ROOMS, i
    .byte >(fog_bits + i*FOG_BYTES)
.endrepeat
