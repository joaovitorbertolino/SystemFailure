.PHONY: all run clean

ROM    := build/SystemFailure.nes
# so funcoes do proprio make (sem find), pra funcionar igual em Linux, macOS e Windows
SRC    := $(wildcard src/*.s src/*.inc src/mapas/*.s)
ASSETS := $(wildcard assets/*/*)

# caminhos de busca explicitos: versoes novas do ca65 procuram .include e
# .incbin so na pasta do arquivo-fonte (src/), nao na pasta onde o make roda.
#   -I src                 -> .include "constantes.inc", "mapas/quarto-2.s", ...
#   --bin-include-dir .    -> .incbin "assets/..."
CA65FLAGS := -I src --bin-include-dir .

all: $(ROM)

# main.s inclui os outros .s, entao qualquer fonte ou asset novo recompila.
# a pasta build/ ja vem no repositorio (build/.gitkeep), nao precisa de mkdir.
build/main.o: $(SRC) $(ASSETS)
	ca65 $(CA65FLAGS) src/main.s -o build/main.o

$(ROM): build/main.o cfg/nes.cfg
	ld65 -C cfg/nes.cfg build/main.o -o $(ROM)

run: $(ROM)
	mesen $(ROM)

clean:
	rm -f build/main.o $(ROM)
	