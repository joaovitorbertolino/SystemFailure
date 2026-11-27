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
PLAYER_START_Y = 48
ATTACK_FRAMES  = 12     ; quantos quadros dura um ataque (12 = 0,2 segundo)

; limites de movimento (PROVISORIO: so impede de sair da tela.
; a colisao com as paredes do mapa vem depois)
MIN_X = 16
MAX_X = 224
MIN_Y = 40
MAX_Y = 208
