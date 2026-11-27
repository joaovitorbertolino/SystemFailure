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
