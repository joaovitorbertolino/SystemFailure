; =============================================================================
;  spwan.s - dados do Spawn
; =============================================================================
.segment "RODATA"

spawn_palette:
    .incbin "assets/Spawn/Spawn-session1.pal"
spawn_nametable:
    .incbin "assets/Spawn/Spawn-session1.nam"

; portas do Spawn (formato em salas.s)
;          botao     x_min x_max y_min y_max  destino        x_novo y_novo
spawn_doors:
    .byte  BTN_DOWN, 104,  135,  206,  255,   ROOM_QUARTO2,  112,   32   ; porta de baixo -> topo do Quarto 2
    .byte  BTN_RIGHT, 216, 255,  104,  135,   ROOM_MAQUINAS,  18,    120  ; porta da direita -> esquerda da Sala de Maquinas
    .byte  0                                                              ; fim da lista
