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
ROOM_ENFERMARIA = 2
ROOM_MAQUINAS = 3             ; reservado: a Sala de Maquinas ainda nao esta nas tabelas de salas.s
ROOM_RECEPCAO = 4
START_ROOM   = ROOM_SPAWN     ; sala onde o jogo comeca (combina com PLAYER_START_X/Y)
NUM_ROOMS    = 5              ; quantas salas existem (aumente ao criar uma sala nova)

; destino "sala" especial: nao e uma sala de verdade (nao tem linha nas tabelas
; room_* de salas.s nem em room_need de portas.s). Quando uma porta tem este
; numero como destino, check_doors chama vitoria_tela (vitoria.s) em vez de
; load_room. Precisa ser >= NUM_ROOMS para nunca colidir com uma sala real.
ROOM_VITORIA = 200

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

; HUD (hud.s): linha 0 da tela
HP_MAX          = 3     ; coracoes
HUD_DIGITS      = 6     ; digitos dos pontos
HUD_COL         = 11    ; primeira coluna que o HUD reescreve
HUD_LEN         = 21    ; colunas 11 a 31
HUD_COL_HEARTS  = 11    ; 3 coracoes: colunas 11, 12, 13
HUD_COL_KEY_GREEN = 15  ; hud_room_setup pinta essa coluna de verde (paleta HUD_PAL_KEY_GREEN)
HUD_COL_KEY_BLUE  = 17  ; ... e essa de VERMELHO (paleta HUD_PAL_KEY_RED). O nome "BLUE" ficou por historico
HUD_PAL_KEY_GREEN = 2   ; paleta de fundo da coluna da chave verde (cor 1 = $19/$1A verde em todas as salas)
HUD_PAL_KEY_RED   = 0   ; paleta de fundo da coluna da chave vermelha (cor 1 = $16, o vermelho dos coracoes)
HUD_COL_AXE     = 19
HUD_COL_SCORE   = 26    ; 6 digitos: colunas 26 a 31

; tiles do HUD em Rooms.chr
HUD_TILE_0      = $2A   ; digito 0 (1 = $2B, ..., 9 = $33)
HUD_HEART_FULL  = $35
HUD_HEART_EMPTY = $36
HUD_TILE_KEY    = $37                ; icone da chave vermelha (desenho na cor 1; a paleta da coluna da o vermelho)
HUD_TILE_KEY_G  = $37                ; icone da chave verde: o mesmo tile, a paleta da coluna 15 da o verde
HUD_TILE_AXE    = $38

; itens (bits da variavel items)
ITEM_KEY_GREEN  = %00000001
ITEM_KEY_BLUE   = %00000010
ITEM_AXE        = %00000100
