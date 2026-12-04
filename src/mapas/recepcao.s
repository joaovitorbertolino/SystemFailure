; =============================================================================
;  recepcao.s - dados da Recepcao (sala 4)
; =============================================================================
.segment "RODATA"

recepcao_palette:
    .incbin "assets/Recepcao/Recepcao.pal"
recepcao_nametable:
    .incbin "assets/Recepcao/Recepcao.nam"

; portas da Recepcao (formato em salas.s)
;          botao      x_min x_max y_min y_max  destino          x_novo y_novo
recepcao_doors:
    .byte  BTN_LEFT,  0,    12,   104,  135,   ROOM_ENFERMARIA, 224,   120  ; porta da esquerda -> direita da Enfermaria
    .byte  BTN_RIGHT, 216,  240,  28,   60,    ROOM_VITORIA,    0,     0    ; porta VERMELHA (canto cima-direita, cols 30-31 / linhas 4-7) -> tela de vitoria
    .byte  0                                                                ; fim da lista
