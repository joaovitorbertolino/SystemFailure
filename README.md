# SystemFailure — Jogo para NES em Assembly

Projeto desenvolvido para a disciplina de Arquitetura e Organização de Computadores (AOC). O objetivo é desenvolver um jogo para o Nintendo Entertainment System (NES) utilizando Assembly do processador 6502.

## Tecnologias e ferramentas

- **Assembly 6502:** linguagem utilizada no desenvolvimento do jogo.
- **cc65:** conjunto de ferramentas utilizado para montar e gerar a ROM.
- **ca65:** assembler responsável por transformar os arquivos Assembly em arquivos objeto.
- **ld65:** linker responsável por gerar a ROM a partir dos arquivos objeto e da configuração de memória.
- **Mesen:** emulador utilizado para executar e testar o jogo.
- **Make:** ferramenta utilizada para automatizar a compilação.

## Requisitos

Para compilar e executar o projeto, é necessário ter:

- [cc65](https://cc65.github.io/) instalado.
- [Mesen](https://www.mesen.ca/) instalado.
- `make` instalado.
- Git instalado para clonar o repositório.

Os comandos abaixo consideram um ambiente Linux. A instalação das ferramentas pode variar conforme o sistema operacional.

## Como executar

### 1. Clonar o repositório

```bash
git clone https://github.com/joaovitorbertolino/SystemFailure.git
cd SystemFailure
```

### 2. Compilar o projeto

Na raiz do repositório, execute:

```bash
make
```

O comando monta o código Assembly e gera a ROM do jogo.

Após a compilação, o arquivo gerado estará em:

```text
build/SystemFailure.nes
```

### 3. Executar o jogo

Se o Mesen estiver disponível no PATH do sistema, execute:

```bash
make run
```

Caso o comando não funcione, abra o Mesen manualmente e carregue o arquivo:

```text
build/SystemFailure.nes
```

### 4. Limpar os arquivos gerados

Para remover os arquivos presentes na pasta `build/`, execute:

```bash
make clean
```

Depois, basta executar `make` novamente para recompilar o projeto.

## Estrutura do projeto

```text
SystemFailure/
├── assets/
│   ├── Quarto-2/          # paleta e nametable do Quarto 2
│   ├── Spawn/             # paleta e nametable do Spawn
│   ├── Tiles/             # tiles (CHR) da tela inicial, sprites e salas
│   └── TitleScreen/       # paleta e nametable da tela inicial
├── build/                 # gerada pelo make (não versionada)
├── cfg/
│   └── nes.cfg
├── src/
│   ├── main.s
│   ├── constantes.inc
│   ├── variaveis.s
│   ├── controle.s
│   ├── player.s
│   ├── ppu.s
│   ├── colisao.s
│   ├── titulo.s
│   └── mapas/
│       └── quarto-2.s
├── Makefile
└── README.md
```

### `assets/`

Recursos gráficos utilizados pelo jogo:

- **Tiles (`.chr`):** os desenhos 8×8 usados no cenário e nos sprites. `TitleSprites.chr` ocupa a primeira pattern table (tela inicial e sprites) e `Rooms.chr` a segunda (salas).
- **Nametables (`.nam`):** definem qual tile aparece em cada posição da tela.
- **Paletas (`.pal`):** definem as cores utilizadas.

### `build/`

Pasta criada pelo `make` com os arquivos gerados na compilação:

- `main.o`: arquivo objeto produzido pelo assembler.
- `SystemFailure.nes`: ROM que pode ser executada no emulador.

A pasta está no `.gitignore` e não vai para o repositório. Cada pessoa gera a própria ROM com `make`.

### `cfg/`

#### `nes.cfg`

Arquivo de configuração do linker `ld65`.

Define a organização da memória e os segmentos utilizados para gerar a ROM do NES, incluindo o cabeçalho, o código, os dados, os vetores de interrupção e os tiles.

### `src/`

Arquivos-fonte Assembly do jogo. O `main.s` inclui os demais com `.include`, então o `ca65` monta tudo como um único arquivo.

| Arquivo | Conteúdo |
|---|---|
| `main.s` | Cabeçalho iNES, inicialização (`reset`), loop principal, troca da tela inicial para o jogo (`start_game`), NMI, vetores e tiles. |
| `constantes.inc` | Constantes do jogo: botões, configurações da PPU, direções e limites de movimento. Só definições, não gera bytes na ROM. |
| `variaveis.s` | Variáveis na zero page. |
| `controle.s` | Leitura do controle (`read_controller`). |
| `player.s` | Movimento, ataque e desenho do personagem (`update_player`, `draw_player`) e as tabelas de animação. |
| `ppu.s` | Rotinas que copiam paletas e nametables para a PPU, e as paletas dos sprites. |
| `colisao.s` | Reservado para a colisão com as paredes (ainda vazio). |
| `titulo.s` | Dados da tela inicial. |
| `mapas/` | Dados de cada sala (paleta e nametable). |

### `Makefile`

Automatiza as etapas de compilação do projeto.

| Comando | Função |
|---|---|
| `make` | Compila o projeto e gera a ROM. |
| `make run` | Tenta executar a ROM utilizando o Mesen. |
| `make clean` | Remove os arquivos presentes em `build/`. |

O `make` recompila sempre que qualquer arquivo em `src/` ou `assets/` for alterado.

## Como funciona a compilação

O processo de compilação está dividido em duas etapas principais.

**1. Montagem do código Assembly**

O `ca65` monta o `src/main.s`, junto com todos os arquivos que ele inclui, em um arquivo objeto:

```text
src/main.s (+ includes) → build/main.o
```

**2. Geração da ROM**

O `ld65` utiliza o arquivo objeto e a configuração `cfg/nes.cfg` para gerar a ROM:

```text
build/main.o + cfg/nes.cfg → build/SystemFailure.nes
```

O arquivo `SystemFailure.nes` pode então ser carregado no Mesen para testar o jogo.

## Organização do código Assembly

O código utiliza segmentos para separar diferentes partes do programa. Cada arquivo declara o segmento que usa.

| Segmento | Função |
|---|---|
| `HEADER` | Cabeçalho iNES, que identifica o formato da ROM e a configuração do cartucho. |
| `ZEROPAGE` | Variáveis na página zero da RAM (acesso mais rápido). |
| `CODE` | Instruções executáveis do programa. |
| `RODATA` | Dados somente leitura: paletas, nametables e tabelas de animação. |
| `VECTORS` | Endereços das rotinas de NMI, reset e IRQ. |
| `CHARS` | Tiles (CHR-ROM) usados pela PPU. |

A organização dos segmentos é definida em `cfg/nes.cfg`.

## Desenvolvimento

Para contribuir com o projeto:

1. Obtenha a versão mais recente do repositório.
2. Faça as alterações nos arquivos correspondentes.
3. Execute `make` para verificar se a compilação funciona.
4. Teste a ROM no Mesen.
5. Envie suas alterações para o repositório.

Ao adicionar um novo arquivo Assembly, inclua-o no `main.s` com `.include`. O `Makefile` não precisa ser alterado.

## Estado atual

O jogo possui tela inicial e, ao apertar START, carrega o Quarto 2 com o personagem. O personagem anda nas quatro direções com animação e ataca com o botão A. Por enquanto o movimento é limitado apenas pelas bordas da tela; a colisão com as paredes e a troca entre salas ainda serão implementadas.

---

Projeto acadêmico desenvolvido para a disciplina de Arquitetura e Organização de Computadores (AOC).
