; =============================================================================
;  maquinas.s - dados da Sala de Maquinas (sala 3)
; =============================================================================
.segment "RODATA"

maquinas_palette:
    .incbin "assets/Sala-Maquinas/Sala-Maquinas.pal"
maquinas_nametable:
    .incbin "assets/Sala-Maquinas/Sala-Maquinas.nam"

; portas da Sala de Maquinas (formato em salas.s)
;          botao     x_min x_max y_min y_max  destino          x_novo y_novo
maquinas_doors:
    .byte  BTN_LEFT,  0,    14,   104,  135,   ROOM_SPAWN,      224,   120  ; porta da esquerda -> direita do Spawn
    .byte  BTN_DOWN,  104,  135,  206,  255,   ROOM_ENFERMARIA, 112,   32   ; porta de baixo -> topo da Enfermaria
    .byte  0                                                                ; fim da lista
