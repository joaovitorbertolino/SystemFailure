; =============================================================================
;  enfermaria.s - dados da Enfermaria
; =============================================================================
.segment "RODATA"

enfermaria_palette:
    .incbin "assets/Enfermaria/Enfermaria.pal"
enfermaria_nametable:
    .incbin "assets/Enfermaria/Enfermaria.nam"

; portas da Enfermaria (formato em salas.s)
;          botao     x_min x_max y_min y_max  destino        x_novo y_novo
enfermaria_doors:
    .byte  BTN_LEFT, 0,    12,   104,  135,   ROOM_QUARTO2,  208,   120  ; porta da esquerda -> direita do Quarto 2
    .byte  BTN_UP,   104,  135,  0,    30,    ROOM_MAQUINAS,  112,   204  ; porta de cima -> embaixo da Sala de Maquinas
    .byte  BTN_RIGHT, 226, 255,  104,  135,   ROOM_RECEPCAO,  24,    120  ; porta da direita -> esquerda da Recepcao
    .byte  0                                                              ; fim da lista
