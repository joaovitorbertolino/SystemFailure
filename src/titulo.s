; =============================================================================
;  titulo.s - dados da tela inicial
; =============================================================================
.segment "RODATA"

titleScreen_palette:
    .incbin "assets/TitleScreen/title.pal" ;arquivo de paleta da tela inicial
titleScreen_nametable:
    .incbin "assets/TitleScreen/title.nam" ;arquivo de nametable da tela inicial
