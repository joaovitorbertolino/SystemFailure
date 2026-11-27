.PHONY: all run clean

ROM    := build/SystemFailure.nes
SRC    := $(shell find src -name '*.s' -o -name '*.inc')
ASSETS := $(shell find assets -type f)

all: $(ROM)

# main.s inclui os outros .s, entao qualquer fonte ou asset novo recompila
build/main.o: $(SRC) $(ASSETS)
	@mkdir -p build
	ca65 src/main.s -o build/main.o

$(ROM): build/main.o cfg/nes.cfg
	ld65 -C cfg/nes.cfg build/main.o -o $(ROM)

run: $(ROM)
	mesen $(ROM)

clean:
	rm -f build/*
