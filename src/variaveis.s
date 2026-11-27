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
