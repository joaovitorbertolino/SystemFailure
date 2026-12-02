; -----------------------------------------------------------------------------
; Variaveis na zero page
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
ptr:          .res 2    ; ponteiro p/ copiar paleta e nametable
pad1:         .res 1    ; botoes do controle 1 neste quadro
pad1_old:     .res 1    ; botoes no quadro anterior
game_state:   .res 1    ; 0 = tela inicial | 1 = jogo
nmi_ready:    .res 1    ; o NMI poe 1 aqui a cada quadro

player_x:     .res 1    ; posicao X do personagem (pixels)
player_y:     .res 1    ; posicao Y do personagem (pixels)
player_dir:   .res 1    ; DIR_DOWN / DIR_UP / DIR_RIGHT / DIR_LEFT
moving:       .res 1    ; 1 se andou neste quadro
anim_timer:   .res 1    ; conta quadros, usado nas animacoes
attack_timer: .res 1    ; > 0 enquanto o ataque acontece
tile_base:    .res 1    ; tile de cima/esquerda do quadro atual
attr_tmp:     .res 1    ; atributo dos 4 sprites (paleta + espelhamento)

map_ptr:      .res 2    ; nametable da sala atual (usada pra colisao)
col_ptr:      .res 2    ; ponteiro temporario da colisao
col_x:        .res 1    ; pixel testado por tile_solid
col_y:        .res 1
test_x:       .res 1    ; posicao testada por box_solid
test_y:       .res 1
assist_d:     .res 1    ; distancia testada no empurrao de quina

room:         .res 1    ; sala atual (ROOM_*)
door_ptr:     .res 2    ; lista de portas da sala atual
door_cur:     .res 2    ; porta sendo testada em check_doors

fog_on:       .res 1    ; 1 se a sala atual tem nevoa
fog_direct:   .res 1    ; 1 = fog_reveal so marca os bits (tela desligada)
fog_ptr:      .res 2    ; mapa de bits da sala atual
fog_count:    .res 1    ; bytes na fila fog_buf (o NMI manda e zera)
fog_n:        .res 1    ; bytes da fila sendo montada
fog_x0:       .res 1    ; quadrado visivel, em tiles
fog_x1:       .res 1
fog_y0:       .res 1
fog_y1:       .res 1
fog_tx:       .res 1    ; tile sendo testado
fog_ty:       .res 1
fog_tmp:      .res 1
fog_i:        .res 1
fog_hi:       .res 1
fog_lo:       .res 1

; -----------------------------------------------------------------------------
; Variaveis na RAM normal ($0300 em diante)
; -----------------------------------------------------------------------------
.segment "BSS"
fog_bits:     .res FOG_BYTES * NUM_ROOMS  ; tiles descobertos de cada sala
fog_buf:      .res FOG_BUF_MAX * 3        ; fila pro NMI: alto, baixo, tile

; -----------------------------------------------------------------------------
; HUD (hud.s)
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
hp:           .res 1    ; vida, 0 a HP_MAX
items:        .res 1    ; bits ITEM_*
hud_dirty:    .res 1    ; 1 = hud_buf pronto, o NMI manda pra PPU
score_carry:  .res 1    ; vai um da soma dos pontos

.segment "BSS"
score:        .res HUD_DIGITS   ; pontos, 1 digito (0 a 9) por byte, o mais alto primeiro
score_add:    .res HUD_DIGITS   ; pontos sendo somados (mesmo formato)
hud_buf:      .res HUD_LEN      ; tiles das colunas 11 a 31 da linha 0


; -----------------------------------------------------------------------------
; COMBATE (combate.s)
; -----------------------------------------------------------------------------
.segment "ZEROPAGE"
ms_morto:      .res 1   ; 1 = o mascarado (inimigo parado) morreu
zb_morto:      .res 1   ; 1 = o zumbi levou ZB_VIDA machadadas e morreu de vez
zb_golpes:     .res 1   ; machadadas que o zumbi ja levou
cb_invencivel: .res 1   ; > 0: o personagem pisca e nao leva dano (conta pra baixo)
cb_acertou:    .res 1   ; 1 = o golpe atual ja acertou alguem
cb_ax:         .res 1   ; caixa de quem bate: personagem ou quadrado do golpe
cb_ay:         .res 1
cb_ex:         .res 1   ; caixa do inimigo
cb_ey:         .res 1
cb_dist:       .res 1   ; |dx| e |dy| menores que isso = perto
cb_tmp:        .res 1
cb_cont:       .res 1   ; conta as 4 somas de 250 (1000 pontos do zumbi)
