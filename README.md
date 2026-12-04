# SystemFailure — Jogo para NES em Assembly

Projeto desenvolvido para a disciplina de Arquitetura e Organização de Computadores (AOC). O objetivo é desenvolver um jogo para o Nintendo Entertainment System (NES) utilizando Assembly do processador 6502.

## O jogo

O personagem acorda num hospital abandonado e precisa escapar. A visão é de cima, e cada sala começa escondida por uma névoa que só some perto do personagem.

- **Objetivo:** pegar a chave verde no Quarto 2, que abre a Sala de Máquinas. Lá estão a chave vermelha e o machado. Com a chave vermelha, sair pela porta vermelha da Recepção.
- **Inimigos:** os mascarados ficam parados e escondidos na névoa, e morrem com 1 golpe (100 pontos). O zumbi aparece, persegue o personagem e some depois de um tempo. Ele não morre: a machadada só faz ele sumir.
- **Vida:** 3 corações. Encostar num inimigo tira 1 coração. Sem corações, aparece a tela de morte.

### Controles

| Botão | Função |
|---|---|
| Direcional | Anda. Para passar por uma porta, encoste nela e aperte na direção dela. |
| A | Ataca. |
| START | Começa a partida na tela inicial. Na tela de morte, volta para a tela inicial. A tela de vitória passa sozinha. |
| START ou A | Pula as telas de aviso ("O HOSPITAL", "A RUA"). |
| SELECT + START | Na tela inicial, começa a partida no **modo de teste**: o personagem não toma dano. A tela "O HOSPITAL" mostra "MODO TESTE". |

### Fluxo das telas

```text
tela inicial → START → "O HOSPITAL" (2 s) → Spawn → ... → porta vermelha da Recepção
     ↑                                                              ↓
     └──────────── "A RUA / EM BREVE" (2 s) ←── música se corrompe (7,5 s) ── "VOCE ESCAPOU DO HOSPITAL"
     └──── START ──── "VOCE MORREU" ←── vida em 0
```

## Tecnologias e ferramentas

- **Assembly 6502:** linguagem utilizada no desenvolvimento do jogo.
- **cc65:** conjunto de ferramentas utilizado para montar e gerar a ROM.
- **ca65:** assembler responsável por transformar os arquivos Assembly em arquivos objeto.
- **ld65:** linker responsável por gerar a ROM a partir dos arquivos objeto e da configuração de memória.
- **Mesen:** emulador utilizado para executar e testar o jogo.
- **Make:** ferramenta utilizada para automatizar a compilação.
- **Python 3:** só para editar as músicas e os efeitos sonoros (`tools/musica/compor.py`). Não é preciso para compilar o jogo.

## Requisitos

Para compilar e executar o projeto, é necessário ter:

- [cc65](https://cc65.github.io/) instalado.
- [Mesen](https://www.mesen.ca/) instalado.
- `make` instalado.
- Git instalado para clonar o repositório.
- Python 3, se for mexer nas músicas.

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
│   ├── Enfermaria/        # paleta e nametable de cada sala
│   ├── Quarto-2/
│   ├── Recepcao/
│   ├── Sala-Maquinas/
│   ├── Spawn/
│   ├── Tiles/             # tiles (CHR) da tela inicial, sprites e salas
│   └── TitleScreen/       # paleta e nametable da tela inicial
├── build/                 # gerada pelo make (não versionada)
├── cfg/
│   └── nes.cfg
├── src/
│   ├── main.s             # e os outros .s (tabela abaixo)
│   └── mapas/             # dados de cada sala
├── tools/
│   └── musica/
│       └── compor.py      # as músicas e os efeitos sonoros
├── Makefile
└── README.md
```

### `assets/`

Recursos gráficos utilizados pelo jogo:

- **Tiles (`.chr`):** os desenhos 8×8 usados no cenário e nos sprites. `TitleSprites.chr` ocupa a primeira pattern table (tela inicial e sprites) e `Rooms.chr` a segunda (salas e a fonte das letras).
- **Nametables (`.nam`):** definem qual tile aparece em cada posição da tela. Nas salas, a nametable também é o mapa de colisão: tiles a partir de `$80` são parede.
- **Paletas (`.pal`):** definem as cores utilizadas.

### `build/`

Pasta criada pelo `make` com os arquivos gerados na compilação:

- `main.o`: arquivo objeto produzido pelo assembler.
- `SystemFailure.nes`: ROM que pode ser executada no emulador.
- `musica/`: um arquivo `.wav` de cada música e efeito sonoro, gerado pelo `compor.py`, para ouvir sem abrir o emulador.

A pasta está no `.gitignore` e não vai para o repositório. Cada pessoa gera a própria ROM com `make`.

### `cfg/`

#### `nes.cfg`

Arquivo de configuração do linker `ld65`.

Define a organização da memória e os segmentos utilizados para gerar a ROM do NES, incluindo o cabeçalho, o código, os dados, os vetores de interrupção e os tiles.

### `src/`

Arquivos-fonte Assembly do jogo. O `main.s` inclui os demais com `.include`, então o `ca65` monta tudo como um único arquivo.

| Arquivo | Conteúdo |
|---|---|
| `main.s` | Cabeçalho iNES, inicialização (`reset`), loop principal, começo da partida (`start_game`), NMI, vetores e tiles. |
| `constantes.inc` | Constantes do jogo: botões, PPU, salas, formato das portas, HUD e itens. Só definições, não gera bytes na ROM. |
| `variaveis.s` | Variáveis na zero page e na RAM. |
| `controle.s` | Leitura do controle (`read_controller`). |
| `player.s` | Movimento, ataque e desenho do personagem. |
| `colisao.s` | Colisão do personagem com as paredes, com o "empurrão de quina" para entrar nos corredores. |
| `salas.s` | Carrega as salas (`load_room`) e atravessa as portas (`check_doors`), incluindo as portas trancadas e a porta da vitória. |
| `portas.s` | Desenho das portas (fechada/aberta), animação ao abrir e a tabela `room_need` com as chaves exigidas por sala. |
| `fog-of-war.s` | A névoa: esconde a sala e revela os tiles em volta do personagem. |
| `hud.s` | A linha de cima: nome da sala, corações, itens e pontos. |
| `chaves.s` | As chaves verde e vermelha: sorteio do lugar a cada partida e coleta. |
| `machado.s` | O machado: no chão da Sala de Máquinas e na mão do personagem. |
| `inimigos.s` | O zumbi que persegue o personagem. |
| `parados.s` | Os mascarados, inimigos parados. A tabela no fim do arquivo diz a sala e a posição de cada um. |
| `combate.s` | Dano no personagem, golpe nos inimigos, pontos e o modo de teste. |
| `morte.s` | Tela de morte. |
| `vitoria.s` | Tela de vitória. |
| `intro.s` | Telas de aviso de 2 segundos: "O HOSPITAL" e "A RUA". |
| `musica.s` | Motor de som: toca as músicas e os efeitos sonoros. |
| `musica_dados.s` | Notas das músicas e dos efeitos. **Gerado** pelo `compor.py`: não edite à mão. |
| `titulo.s` | Dados da tela inicial. |
| `mapas/` | Dados de cada sala: paleta, nametable e lista de portas. |

### `Makefile`

Automatiza as etapas de compilação do projeto.

| Comando | Função |
|---|---|
| `make` | Compila o projeto e gera a ROM. |
| `make run` | Tenta executar a ROM utilizando o Mesen. |
| `make clean` | Remove os arquivos presentes em `build/`. |

O `make` recompila sempre que qualquer arquivo em `src/` ou `assets/` for alterado.

## Som e música

O NES não toca arquivos de áudio. Ele tem um chip de som com 4 canais (2 de onda quadrada, 1 triangular e 1 de ruído) que gera o som na hora, a partir de comandos de nota, volume e duração. O `musica.s` é um motor de som feito para o jogo: 60 vezes por segundo, no NMI, ele lê as notas de `musica_dados.s` e manda os comandos para o chip. Ele usa só a zero page, sem RAM normal.

### Músicas

| Música | Quando toca |
|---|---|
| Tela inicial | Na tela inicial. Melodia lenta com um monitor cardíaco por baixo. Repete. |
| Hospital | Da tela "O HOSPITAL" em diante, durante o jogo. Valsa lenta, como uma caixinha de música. Repete. |
| Perseguição | Enquanto o zumbi está aparecendo. Rápida e tensa. Repete. |
| Morte | Quando a vida chega a 0. Toca 1 vez. |
| Vitória | Na tela de vitória. A fanfarra toca limpa e vai se corrompendo até desmoronar e cortar (7,5 s); aí aparece "A RUA / EM BREVE". Toca 1 vez. |

### Efeitos sonoros

Golpe, inimigo acertado, dano, pegar chave, pegar o machado, porta abrindo, porta trancada, porta normal, START, grito do zumbi e susto do mascarado (só na primeira vez que cada mascarado aparece).

Como a música já usa os 4 canais, o efeito "empresta" o pulso 2 e/ou o ruído enquanto toca. A melodia principal e o baixo nunca são cortados.

### Como mudar uma música ou um efeito

As músicas e os efeitos estão escritos nota por nota em `tools/musica/compor.py`. O começo do arquivo explica o formato (por exemplo, `"A4:30"` é um Lá 4 por 30 quadros, meio segundo). Depois de mudar:

```bash
python3 tools/musica/compor.py   # gera src/musica_dados.s e os .wav em build/musica/
make                             # monta a ROM com o som novo
```

Para ouvir uma música sem abrir o emulador, toque o `.wav` dela em `build/musica/` (por exemplo, `aplay build/musica/hospital.wav`). O `.wav` é uma simulação aproximada do chip de som; no emulador o timbre pode sair um pouco diferente.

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
| `BSS` | Variáveis na RAM normal, a partir de `$0300` (por exemplo, o mapa da névoa). |
| `CODE` | Instruções executáveis do programa. |
| `RODATA` | Dados somente leitura: paletas, nametables, tabelas e músicas. |
| `VECTORS` | Endereços das rotinas de NMI, reset e IRQ. |
| `CHARS` | Tiles (CHR-ROM) usados pela PPU. |

A organização dos segmentos é definida em `cfg/nes.cfg`. A página `$0200` da RAM é a cópia da OAM (sprites) e não pode ser usada para outra coisa.

## Desenvolvimento

Para contribuir com o projeto:

1. Obtenha a versão mais recente do repositório.
2. Faça as alterações nos arquivos correspondentes.
3. Execute `make` para verificar se a compilação funciona.
4. Teste a ROM no Mesen. Para testar sem morrer, comece a partida com SELECT + START.
5. Envie suas alterações para o repositório.

Ao adicionar um novo arquivo Assembly, inclua-o no `main.s` com `.include`. O `Makefile` não precisa ser alterado.

## Estado atual

A primeira fase, o hospital, está completa: tela inicial, 5 salas ligadas por portas (Spawn, Quarto 2, Enfermaria, Sala de Máquinas e Recepção), colisão com as paredes, névoa, HUD, chaves, machado, portas trancadas, zumbi, mascarados, pontos, telas de morte e vitória, músicas e efeitos sonoros.

A próxima fase será a rua, depois que o personagem escapa do hospital. Por enquanto, a tela "A RUA / EM BREVE" aparece depois da vitória e o jogo volta para a tela inicial.

---

Projeto acadêmico desenvolvido para a disciplina de Arquitetura e Organização de Computadores (AOC).
