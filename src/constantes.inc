; -----------------------------------------------------------------------------
; Constantes (so definicoes com "=", nao gera bytes na ROM)
; -----------------------------------------------------------------------------
; botoes (cada bit de pad1)
BTN_A      = %10000000
BTN_B      = %01000000
BTN_SELECT = %00100000
BTN_START  = %00010000
BTN_UP     = %00001000
BTN_DOWN   = %00000100
BTN_LEFT   = %00000010
BTN_RIGHT  = %00000001

; PPUCTRL ($2000)
;   bit 7 = liga NMI
;   bit 4 = tiles do fundo:   0 = $0000 | 1 = $1000
;   bit 3 = tiles dos sprites: 0 = $0000 | 1 = $1000
PPUCTRL_TITLE = %10000000   ; fundo na pattern table 0, sprites na 0
PPUCTRL_GAME  = %10010000   ; fundo na pattern table 1 (Spawn), sprites na 0

; PPUMASK ($2001)
;   bit 4 = mostra sprites | bit 3 = mostra fundo
;   bits 2 e 1 = mostra sprites/fundo nos 8 pixels da esquerda
PPUMASK_ON = %00011110

; copia da OAM na RAM: 64 sprites x 4 bytes, de $0200 a $02FF.
; NAO use essa pagina da RAM pra outra coisa.
OAM = $0200

; direcoes do personagem
DIR_DOWN  = 0
DIR_UP    = 1
DIR_RIGHT = 2
DIR_LEFT  = 3

; personagem
PLAYER_START_X = 56     ; posicao inicial no Spawn (em pixels, canto de cima/esquerda)
PLAYER_START_Y = 48     ; precisa ser um lugar livre na sala START_ROOM
ATTACK_FRAMES  = 12     ; quantos quadros dura um ataque (12 = 0,2 segundo)

; limites da tela (rede de seguranca: quem segura o personagem sao as
; paredes, isso so evita que X/Y deem a volta numa porta aberta)
MIN_X = 8
MAX_X = 232
MIN_Y = 8
MAX_Y = 216

; colisao
SOLID_TILE = $80        ; tiles >= $80 na nametable sao parede
; hitbox do personagem, relativa a player_x/player_y (sprite de 16x16).
; menor que o sprite pra passar nos corredores de 16 pixels sem
; precisar alinhar no pixel; o topo fica mais baixo pra cabeca poder
; "entrar" um pouco na parede de cima (visao de cima, estilo Zelda).
HIT_LEFT   = 2
HIT_RIGHT  = 13
HIT_TOP    = 4
HIT_BOTTOM = 15
ASSIST     = 6          ; empurrao de quina: ate quantos pixels de erro o
                        ; personagem desliza sozinho pra entrar num corredor

; salas (indice nas tabelas room_* de salas.s)
ROOM_SPAWN   = 0
ROOM_QUARTO2 = 1
START_ROOM   = ROOM_SPAWN     ; sala onde o jogo comeca (combina com PLAYER_START_X/Y)
NUM_ROOMS    = 2              ; quantas salas existem (aumente ao criar uma sala nova)

; nevoa (fog-of-war.s)
FOG_SIZE    = 6         ; lado do quadrado visivel, em tiles de 8x8 (minimo 2, maximo 6 com FOG_BUF_MAX = 32)
FOG_TILE    = $00       ; tile vazio (so cor 0) de Rooms.chr, usado no lugar nao descoberto
FOG_BYTES   = 120       ; bits de uma sala: 32 x 30 tiles / 8
FOG_BUF_MAX = 32        ; maximo de tiles mandados pra PPU por quadro

; formato de uma porta na lista de portas da sala (offset de cada campo)
DOOR_BTN  = 0
DOOR_XMIN = 1
DOOR_XMAX = 2
DOOR_YMIN = 3
DOOR_YMAX = 4
DOOR_ROOM = 5
DOOR_X    = 6
DOOR_Y    = 7
DOOR_SIZE = 8
