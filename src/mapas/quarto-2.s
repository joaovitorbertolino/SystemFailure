; =============================================================================
;  quarto-2.s - dados do Quarto 2
; =============================================================================
.segment "RODATA"

quarto2_palette:
    .incbin "assets/Quarto-2/quarto_2.pal"
quarto2_nametable:
    .incbin "assets/Quarto-2/quarto_2.nam"

; portas do Quarto 2 (formato em salas.s)
;          botao     x_min x_max y_min y_max  destino        x_novo y_novo
quarto2_doors:
    .byte  BTN_UP,   104,  135,  0,    30,    ROOM_SPAWN,    112,   204  ; porta de cima -> embaixo do Spawn
    .byte  0                                                              ; fim da lista
