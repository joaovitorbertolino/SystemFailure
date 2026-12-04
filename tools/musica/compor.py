#!/usr/bin/env python3
# =============================================================================
#  compor.py - as musicas do jogo
#
#  O QUE FAZ
#    1. Le as musicas escritas aqui embaixo (em notas: "A4:30" = La 4 por 30 quadros).
#    2. Gera src/musica_dados.s, que o jogo usa (motor em src/musica.s).
#    3. Gera build/musica/<nome>.wav para ouvir a musica sem abrir o emulador.
#       O WAV simula o chip de som do NES seguindo as mesmas regras do motor.
#
#  COMO USAR
#    python3 tools/musica/compor.py      (rode na pasta do projeto, depois rode make)
#
#  COMO ESCREVER UMA MUSICA
#    Cada musica tem 4 canais, que tocam juntos:
#      pulso1, pulso2  onda quadrada (melodia, acompanhamento)
#      triangulo       grave (baixo). Escreva a nota que deve SOAR.
#      ruido           percussao: "R7:4" = ruido de periodo 7 (0 = agudo ... 15 = grave)
#    Cada evento e "NOTA:QUADROS" (60 quadros = 1 segundo):
#      "C4:30"  Do 4,  "F#3:10" Fa sustenido 3,  "-:20" = pausa
#      "inst:N" = muda o instrumento do canal (ver abaixo).  "dec:N" = decaimento.
#      "fim"    = o canal acaba e fica em silencio (vinheta que toca 1 vez so).
#                 Sem "fim", o canal volta ao comeco e a musica repete sem parar.
#    Pulso:  inst = duty * 64 + volume   (duty 0 = 12,5%, 1 = 25%, 2 = 50%; volume 0 a 15)
#            dec  = a cada quantos quadros o volume cai 1 (0 = nao cai). Para no volume 1.
#    Ruido:  inst = byte do $400C. $30 + volume = volume fixo (0 a 15).
#
#  EFEITOS SONOROS (lista EFEITOS, mais abaixo): 1 linha por quadro.
#    pulso 2: (duty 0-3, volume 0-15, periodo)   periodo = CPU / (16 * Hz) - 1 (maior = mais grave)
#    ruido:   (volume 0-15, periodo 0-15)        0 = agudo ... 15 = grave
#  Enquanto o efeito toca, a musica fica muda naquele canal.
#
#    Os 4 canais de uma musica precisam ter o MESMO tamanho total (em quadros),
#    senao eles saem do ritmo quando a musica repete. O script avisa se nao tiverem.
# =============================================================================
import math, os, struct, wave

RAIZ = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
CPU = 1789773
FPS = 60.0988

NOMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
NOTA0_MIDI = 36           # indice 0 da tabela = C2
NUM_NOTAS = 72            # C2 ... B7


def midi(nome):
    n = NOMES[nome[0]]
    i = 1
    if nome[i] == "#":
        n += 1
        i += 1
    elif nome[i] == "b":
        n -= 1
        i += 1
    return 12 * (int(nome[i:]) + 1) + n


def periodo(indice):
    f = 440.0 * 2 ** ((indice + NOTA0_MIDI - 69) / 12)
    return round(CPU / (16 * f) - 1)


# -----------------------------------------------------------------------------
#  AS MUSICAS
# -----------------------------------------------------------------------------
def rep(lista, vezes):
    return lista * vezes


# ---- MUSICA 0: O HOSPITAL --------------------------------------------------
# Valsa lenta em La menor, como uma caixinha de musica quebrada. Compasso 3/4,
# 1 tempo = 30 quadros (120 por minuto). 16 compassos de 90 quadros = 24 segundos.
Q, H, DH = 30, 60, 90
hosp_melodia = ["inst:70", "dec:6"] + [  # duty 25%, volume 6, cai devagar (som de caixinha)
    "A4:%d" % Q, "C5:%d" % Q, "E5:%d" % Q,
    "D#5:%d" % H, "E5:%d" % Q,
    "C5:%d" % Q, "B4:%d" % Q, "A4:%d" % Q,
    "G#4:%d" % DH,
    "A4:%d" % Q, "C5:%d" % Q, "E5:%d" % Q,
    "F5:%d" % H, "E5:%d" % Q,
    "D5:%d" % Q, "C5:%d" % Q, "B4:%d" % Q,
    "A4:%d" % DH,
    "E5:%d" % Q, "F5:%d" % Q, "E5:%d" % Q,
    "D#5:%d" % Q, "E5:%d" % Q, "B4:%d" % Q,
    "C5:%d" % Q, "B4:%d" % Q, "A4:%d" % Q,
    "G#4:%d" % Q, "A4:%d" % Q, "B4:%d" % Q,
    "C5:%d" % H, "B4:%d" % Q,
    "A4:%d" % Q, "G#4:%d" % Q, "F4:%d" % Q,
    "E4:%d" % Q, "G#4:%d" % Q, "B4:%d" % Q,
    "A4:%d" % DH,
]
#                  1     2     3     4     5     6     7     8     9     10    11    12    13    14    15    16
hosp_acorde = ["C4", "C4", "C4", "B3", "C4", "D4", "B3", "C4", "C4", "B3", "C4", "B3", "C4", "D4", "B3", "C4"]
hosp_baixo = ["A2", "A2", "A2", "E2", "A2", "D2", "E2", "A2", "A2", "E2", "A2", "E2", "A2", "D2", "E2", "A2"]
hosp_fundo = ["inst:4", "dec:20"] + ["%s:%d" % (n, DH) for n in hosp_acorde]   # duty 12,5%, volume 4: fundo baixinho
hosp_tri = sum((["%s:%d" % (n, H), "-:%d" % Q] for n in hosp_baixo), [])     # grave no 1o tempo de cada compasso
hosp_ruido = ["inst:52"] + rep(["R12:6", "-:6", "R12:6", "-:72"], 16)       # "tum-tum" de coracao ($34 = volume 4)

# ---- MUSICA 1: PERSEGUICAO --------------------------------------------------
# Rapida, em Mi frigio, com tritono e cromatismo. 1 colcheia = 10 quadros (180 por minuto).
# 8 compassos de 80 quadros = 10,7 segundos. Os compassos 5 a 8 repetem tudo 3 semitons acima.
E = 10


def transpor(evento, semitons):
    if evento == "fim":
        return evento
    nota, q = evento.split(":")
    if nota in ("-", "inst", "dec") or nota.startswith("R"):
        return evento
    m = midi(nota) + semitons
    nomes = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]
    return "%s%d:%s" % (nomes[m % 12], m // 12 - 1, q)


pers_lead_a = [
    "B4:20", "C5:20", "B4:40",
    "A#4:20", "B4:20", "F5:40",
    "E5:20", "F5:20", "E5:10", "D#5:10", "E5:20",
    "B4:60", "-:20",
]
pers_lead = ["inst:7", "dec:3"] + pers_lead_a + [transpor(e, 3) for e in pers_lead_a]   # duty 12,5%, volume 7

pers_trem = ["inst:131", "dec:0"] + rep(["E4:5", "F4:5"], 32) + rep(["G4:5", "G#4:5"], 32)  # duty 50%, volume 3: tremido

pers_baixo_a = ["E2", "E2", "F2", "E2", "E2", "E2", "A#2", "A2", "E2", "E2", "F2", "E2", "G2", "F#2", "F2", "E2"]
pers_tri = []
for semitons in (0, 0, 3, 3):                                   # 2 compassos cada: Mi, Mi, Sol, Sol
    for n in pers_baixo_a:
        pers_tri += [transpor("%s:7" % n, semitons), "-:3"]     # colcheia curta (7 + 3 de silencio)

batida = ["inst:54", "R13:4", "-:6",      # bumbo  (grave, volume 6)
          "inst:51", "R2:2", "-:8",       # chimbal (agudo, volume 3)
          "inst:54", "R6:4", "-:6",       # caixa
          "inst:51", "R2:2", "-:8",
          "inst:54", "R13:4", "-:6",
          "inst:54", "R13:4", "-:6",
          "inst:54", "R6:4", "-:6",
          "inst:51", "R2:2", "-:8"]
pers_ruido = rep(batida, 8)

# ---- MUSICA 2: MORTE (vinheta, toca 1 vez) ------------------------------------
# Lenta, em La menor: a melodia desce em semitons, como alguem perdendo as forcas,
# e um sino grave bate a cada compasso. 1 tempo = 24 quadros. 6 segundos.
morte_melodia = ["inst:135", "dec:8",                   # duty 50%, volume 7
                 "E5:24", "D#5:24", "D5:24", "C#5:24",
                 "C5:48", "B4:48",
                 "A#4:24", "A4:24", "G#4:48",
                 "A4:72", "fim"]
morte_fundo = ["inst:4", "dec:12",                      # duty 12,5%, volume 4
               "C5:96", "A4:96", "F4:96", "E4:72", "fim"]
morte_tri = ["A2:96", "F2:96", "E2:96", "A1:72", "fim"]
morte_ruido = ["inst:53", "R14:4", "-:92", "R14:4", "-:92", "R14:4", "-:92",   # sino grave ($35 = volume 5)
               "R15:4", "-:68", "fim"]

# ---- MUSICA 3: VITORIA (vinheta, toca 1 vez) -----------------------------------
# Fanfarra rapida em Do maior: o alivio de sair do hospital. 1 colcheia = 12 quadros.
# 4 compassos, 6 segundos.
vit_melodia = ["inst:136", "dec:6",                     # duty 50%, volume 8
               "G4:12", "C5:12", "E5:12", "G5:36",
               "E5:12", "G5:12", "C6:48",
               "A5:12", "G5:12", "F5:12", "E5:12", "D5:24", "E5:24",
               "B4:24", "D5:24", "C5:72", "fim"]
vit_fundo = ["inst:69", "dec:6",                        # duty 25%, volume 5: terca abaixo da melodia
             "E4:12", "G4:12", "C5:12", "E5:36",
             "C5:12", "E5:12", "G5:48",
             "F5:12", "E5:12", "D5:12", "C5:12", "B4:24", "C5:24",
             "G4:24", "F4:24", "E4:72", "fim"]
vit_tri = ["C3:36", "G2:36", "C3:36", "E3:36", "F2:48", "G2:48", "G2:48", "C3:72", "fim"]
vit_ruido = ["inst:51"] + rep(["R3:2", "-:10"], 20) + ["inst:54", "R1:30", "-:90", "fim"]   # chimbal e prato no fim

# ---- A VITORIA SE CORROMPE ----------------------------------------------------------
# A fanfarra toca 1 vez. Do quadro VIT_LIMPA em diante, cada nota tem uma chance
# crescente de sair com defeito (desafinada, gaguejando, falhando, com outro timbre; no
# ruido, chiado no lugar do silencio). No fim, tudo desmorona como uma fita parando e corta.
# Cada nota ou pausa mantem a duracao original, entao os 4 canais continuam no ritmo.
# O sorteio usa sementes fixas: rodar o script de novo gera os mesmos bytes.
# Total: 360 (fanfarra) + VIT_FIM = 450 quadros = 7,5 segundos.
import random

VIT_LIMPA = 60             # quadros iniciais sem nenhum defeito (1 segundo)
VIT_RAMPA = 240            # em quantos quadros a chance de defeito chega ao maximo
VIT_CHANCE_MAX = 0.9
VIT_FIM = 90               # duracao do desmoronamento final (1,5 segundo)
NOMES_NOTA = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def nome_nota(m):
    return "%s%d" % (NOMES_NOTA[m % 12], m // 12 - 1)


def nota_cabe(m, canal):
    return 0 <= m + (12 if canal == 2 else 0) - NOTA0_MIDI < NUM_NOTAS


def duracao(eventos):
    return sum(int(e.split(":")[1]) for e in eventos if e != "fim" and not e.startswith(("inst", "dec")))


def vit_chance(t):
    return min(VIT_CHANCE_MAX, max(0.0, (t - VIT_LIMPA) / VIT_RAMPA))


def gagueja(nome, d):
    """a nota vira pedacos de 2 quadros com 1 de silencio, somando os mesmos d quadros"""
    out = []
    while d >= 3:
        out += ["%s:2" % nome, "-:1"]
        d -= 3
    if d:
        out.append("%s:%d" % (nome, d))
    return out


def corrompe(eventos, canal, inicio, semente):
    rnd = random.Random(semente)
    out, t, inst = [], inicio, 0
    for ev in eventos:
        if ev.startswith(("inst", "dec")):
            if ev.startswith("inst"):
                inst = int(ev.split(":")[1])
            out.append(ev)
            continue
        nome, d = ev.split(":")
        d = int(d)
        chance = vit_chance(t)
        t += d
        if rnd.random() >= chance:
            out.append(ev)
            continue
        if canal == 3:                                   # ruido: periodo errado e chiado
            vol = min(15, 2 + int(chance * 10))
            per = rnd.randrange(16)
            out += ["inst:%d" % (0x30 | vol), "R%d:%d" % (per, d), "inst:%d" % inst]
            continue
        if nome == "-":                                  # pausa nos pulsos/triangulo: fica
            out.append(ev)
            continue
        m = midi(nome)
        tipo = rnd.choice(["desafina", "desafina", "gagueja", "falha"] + (["timbre"] if canal < 2 else []))
        if tipo == "desafina":
            m2 = m + rnd.choice([1, -1, 6, -6, 12, -12, 13])
            out.append("%s:%d" % (nome_nota(m2) if nota_cabe(m2, canal) else nome, d))
        elif tipo == "gagueja":
            out += gagueja(nome, d)
        elif tipo == "falha":
            out.append("-:%d" % d)
        else:                                            # timbre: outro duty, mesmo volume
            out += ["inst:%d" % ((rnd.randrange(4) << 6) | (inst & 15)), ev, "inst:%d" % inst]
    return out


def desmorona(canal, inicio_midi, duty, vol, semente):
    """o final: escala descendo e ficando mais lenta (fita parando); no ruido, chiado forte"""
    rnd = random.Random(semente)
    out, t = [], 0
    if canal == 3:
        for i in range(30):
            out += ["inst:%d" % (0x30 | max(1, 12 - i // 3)), "R%d:2" % rnd.randrange(16)]
            t += 2
    else:
        if canal < 2:
            out.append("dec:0")
        m, d, k = inicio_midi, 2, 0
        while t + d <= VIT_FIM - 30 and nota_cabe(m, canal):
            if canal < 2:
                out.append("inst:%d" % ((duty << 6) | max(1, vol - k // 4)))
            out.append("%s:%d" % (nome_nota(m), d))
            t += d
            m -= 1
            k += 1
            if k % 6 == 0:
                d += 1
    return out + ["-:%d" % (VIT_FIM - t), "fim"]


def vit_corrompida(base, canal, semente, inicio_midi, duty=0, vol=0):
    limpo = [e for e in base if e != "fim"]
    return corrompe(limpo, canal, 0, semente) + desmorona(canal, inicio_midi, duty, vol, semente + 2)


vit_c_melodia = vit_corrompida(vit_melodia, 0, 10, midi("C6"), duty=2, vol=8)
vit_c_fundo = vit_corrompida(vit_fundo, 1, 20, midi("F#5"), duty=1, vol=5)
vit_c_tri = vit_corrompida(vit_tri, 2, 30, midi("C4"))
vit_c_ruido = vit_corrompida(vit_ruido, 3, 40, 0)

# ---- MUSICA 4: TELA INICIAL (repete) ---------------------------------------------
# Lenta, em Re menor, com um monitor cardiaco de hospital fazendo "bip" por baixo. No ultimo
# compasso o bip vira o som continuo do monitor (alguem morrendo) e a musica recomeca.
# 1 compasso = 128 quadros, 8 compassos = 17 segundos.
tit_melodia = ["inst:69", "dec:10",                                # duty 25%, volume 5
               "D5:64", "F5:64", "E5:64", "A4:64", "A#4:64", "A4:64", "G4:64", "A4:64",
               "D5:64", "F5:64", "G5:64", "A5:64", "A#5:96", "A5:32", "-:128"]
tit_monitor = ["inst:132", "dec:0"] + rep(["A6:4", "-:60"], 14) + ["dec:40", "A6:128"]   # duty 50%, volume 4
tit_baixo = ["D2:128", "A1:128", "A#1:128", "A1:128", "D2:128", "G2:128", "A1:128", "-:128"]
tit_vento = ["inst:50"] + rep(["R11:128"], 7) + ["-:128"]           # chiado de vento ($32 = volume 2)

MUSICAS = [
    ("MUS_HOSPITAL", "hospital", [hosp_melodia, hosp_fundo, hosp_tri, hosp_ruido]),
    ("MUS_PERSEGUE", "perseguicao", [pers_lead, pers_trem, pers_tri, pers_ruido]),
    ("MUS_MORTE", "morte", [morte_melodia, morte_fundo, morte_tri, morte_ruido]),
    ("MUS_VITORIA", "vitoria", [vit_c_melodia, vit_c_fundo, vit_c_tri, vit_c_ruido]),
    ("MUS_TITULO", "titulo", [tit_melodia, tit_monitor, tit_baixo, tit_vento]),
]


# -----------------------------------------------------------------------------
#  OS EFEITOS SONOROS
# -----------------------------------------------------------------------------
# MACHADO: "vuuush" do golpe. Ruido que sobe e desce de volume, ficando mais grave. 9 quadros.
sfx_machado_ruido = [(4, 5), (7, 4), (9, 3), (8, 3), (6, 4), (4, 5), (3, 6), (2, 7), (1, 8)]

# INIMIGO: inimigo acertado. Um grito que cai (o periodo aumenta = mais grave) e some,
# com um "crack" de ruido por baixo. 14 quadros.
sfx_inimigo_pulso = [(2, 10 - round(i * 9 / 13), 0x60 + i * 0x14) for i in range(14)]
sfx_inimigo_ruido = [(12, 10), (10, 11), (8, 12), (6, 12), (4, 13), (3, 13), (2, 14), (1, 14)]

# DANO: o personagem apanhou. "Bonk-bonk" grave e aspero (duty 25%, 2 notas que descem),
# com uma pancada grave de ruido por baixo. 16 quadros.
sfx_dano_pulso = ([(1, 12 - i, 0x180) for i in range(6)] +          # 1a nota (~290 Hz)
                  [(1, 9 - i // 2, 0x240) for i in range(10)])      # 2a nota, mais grave (~194 Hz), sumindo
sfx_dano_ruido = [(12, 13), (10, 14), (8, 14), (6, 15), (4, 15), (2, 15)]


def arpejo(notas, duty, vol0, quadros_nota, cauda):
    """notas subindo, cada uma quadros_nota quadros; a ultima dura mais (cauda) e some devagar"""
    f = []
    for i, n in enumerate(notas):
        ult = i == len(notas) - 1
        for k in range(quadros_nota + (cauda if ult else 0)):
            f.append((duty, max(1, vol0 - k // (6 if ult else 2)), periodo(midi(n) - NOTA0_MIDI)))
    return f


# CHAVE: pegou uma chave. Arpejo de La menor subindo (La, Do, Mi, La), com o timbre da
# caixinha de musica da valsa do hospital (duty 25%). 46 quadros.
sfx_chave_pulso = arpejo(["A5", "C6", "E6", "A6"], 1, 9, 5, 26)

# PEGA_MACHADO: pegou o machado. "Clunk" grave da mao no cabo, depois um "shiiing" agudo e
# fino (duty 12,5%) que sobe e fica tremendo, com chiado metalico de ruido. 33 quadros.
sfx_pega_pulso = [(1, 8, 0x2A0), (1, 7, 0x2A0), (1, 5, 0x2A0)] + [
    (0, 10 - min(9, i // 3), 0x0A0 - i * 6 if i < 10 else 0x03C + (2 if i % 2 else -2)) for i in range(30)]
sfx_pega_ruido = [(9, 10), (7, 11), (4, 12)] + [(max(1, 4 - i // 6), 1) for i in range(24)]

# PORTA_ABRE: rangido da porta com desenho abrindo. Grave e fino (duty 12,5%), subindo devagar
# e tremendo. 20 quadros = PORTA_QUADROS (portas.s), o tempo que a porta fica aberta.
sfx_porta_pulso = [(0, 6 if i < 14 else 6 - (i - 13), 0x350 - i * 9 + (0x18 if i % 2 else -0x18)) for i in range(20)]
sfx_porta_ruido = [(2, 9)] * 6 + [(1, 9)] * 6

# TRANCADA: "tum-tum" seco de porta que nao abre (falta a chave). 14 quadros.
_thud_p = [(2, 9, 0x500), (2, 6, 0x540), (2, 3, 0x580), (2, 1, 0x5C0)]
_thud_r = [(10, 14), (6, 15), (3, 15), (1, 15)]
sfx_tranca_pulso = _thud_p + [(2, 0, 0x500)] * 3 + _thud_p + [(2, 0, 0x500)] * 3
sfx_tranca_ruido = _thud_r + [(0, 15)] * 3 + _thud_r + [(0, 15)] * 3

# GRITO: o zumbi aparece. Guincho agudo que sobe e cai, tremendo rapido, com chiado. 30 quadros.
sfx_grito_pulso = [(0, 12 if i < 16 else 12 - (i - 15) * 11 // 14,
                    (0x070 - i * 3 if i < 10 else 0x052 + (i - 10) * 4) + (0x0C if i % 2 else -0x0C))
                   for i in range(30)]
sfx_grito_ruido = [(max(1, 7 - i // 4), 1) for i in range(26)]

# START: comecou a partida. Sino "dim-dom" descendo uma oitava (La 5 -> La 4). 40 quadros.
sfx_start_pulso = ([(1, max(1, 11 - i // 2), periodo(midi("A5") - NOTA0_MIDI)) for i in range(10)] +
                   [(1, max(1, 10 - i // 3), periodo(midi("A4") - NOTA0_MIDI)) for i in range(30)])

# MASCARADO: susto quando a nevoa revela um mascarado pela 1a vez. Estouro de ruido bem alto e
# um acorde aspero (tritono alternando a cada quadro). 36 quadros.
sfx_susto_pulso = [(1, max(1, 14 - i // 3), (0x0E0 if i % 2 else 0x09F)) for i in range(36)]
sfx_susto_ruido = [(15, 4), (14, 5), (13, 6)] + [(max(1, 12 - i // 2), 7 + i // 6) for i in range(22)]

# PORTA_NORMAL: passou por uma porta sem desenho. 2 passos abafados e um sopro grave de ar.
# Baixinho de proposito, porque toca em toda troca de sala. 18 quadros.
_passo = [(6, 12), (4, 13), (2, 13), (1, 14)]
sfx_passa_ruido = _passo + [(0, 14)] * 4 + _passo + [(2, 10), (2, 10), (1, 11), (1, 11), (1, 12), (1, 12)]
sfx_passa_pulso = [(2, 0, 0x600)] * 8 + [(2, max(1, 4 - i // 3), 0x600 + i * 0x20) for i in range(10)]

EFEITOS = [
    ("SFX_MACHADO", "machado", None, sfx_machado_ruido),
    ("SFX_INIMIGO", "inimigo", sfx_inimigo_pulso, sfx_inimigo_ruido),
    ("SFX_DANO", "dano", sfx_dano_pulso, sfx_dano_ruido),
    ("SFX_CHAVE", "chave", sfx_chave_pulso, None),
    ("SFX_PEGA_MACHADO", "pega_machado", sfx_pega_pulso, sfx_pega_ruido),
    ("SFX_PORTA_ABRE", "porta_abre", sfx_porta_pulso, sfx_porta_ruido),
    ("SFX_TRANCADA", "trancada", sfx_tranca_pulso, sfx_tranca_ruido),
    ("SFX_GRITO", "grito", sfx_grito_pulso, sfx_grito_ruido),
    ("SFX_START", "start", sfx_start_pulso, None),
    ("SFX_MASCARADO", "mascarado", sfx_susto_pulso, sfx_susto_ruido),
    ("SFX_PORTA_NORMAL", "porta_normal", sfx_passa_pulso, sfx_passa_ruido),
]


def compila_sfx(pulso, ruido):
    bp = br = None
    if pulso:
        bp = []
        for duty, vol, per in pulso:
            assert 0 <= vol <= 15 and 8 <= per <= 0x7FF
            v = (duty << 6) | 0x30 | vol
            assert v != 0xFF
            bp += [v, per & 0xFF, per >> 8]
        bp.append(0xFF)
    if ruido:
        br = []
        for vol, per in ruido:
            br += [0x30 | vol, per]
        br.append(0xFF)
    return bp, br


def gera_asm_sfx():
    L = ["", "; ---- EFEITOS SONOROS (formato em musica.s). Ponteiro 0 = nao usa o canal ----"]
    for i, (const, _, _, _) in enumerate(EFEITOS):
        L.append("%s = %d" % (const, i))
    nomes_p = ["mus_sfx_%s_p" % a if pl else "0" for _, a, pl, _ in EFEITOS]
    nomes_r = ["mus_sfx_%s_r" % a if rd else "0" for _, a, _, rd in EFEITOS]
    for tab, nomes in (("sfx_tab_p", nomes_p), ("sfx_tab_r", nomes_r)):
        L.append(tab + "_lo: .byte " + ", ".join("<" + n for n in nomes))
        L.append(tab + "_hi: .byte " + ", ".join(">" + n for n in nomes))
    for const, apelido, pl, rd in EFEITOS:
        bp, br = compila_sfx(pl, rd)
        for suf, b in (("p", bp), ("r", br)):
            if b:
                L.append("mus_sfx_%s_%s:" % (apelido, suf))
                for k in range(0, len(b), 15):
                    L.append("    .byte " + ", ".join("$%02X" % x for x in b[k:k + 15]))
    return "\n".join(L)


def toca_sfx(pulso, ruido, arquivo, taxa=44100):
    quadros = max(len(pulso or []), len(ruido or [])) + int(0.4 * FPS)
    fase, lfsr, acc, ant, hp = 0.0, 1, 0.0, 0.0, 0.0
    amostras, acc_q = [], 0.0
    for f in range(quadros):
        pq = pulso[f] if pulso and f < len(pulso) else None
        rq = ruido[f] if ruido and f < len(ruido) else None
        acc_q += taxa / FPS
        n = int(acc_q); acc_q -= n
        for _ in range(n):
            p = 0
            if pq:
                fase = (fase + CPU / (16 * (pq[2] + 1)) / taxa) % 1.0
                p = pq[1] * DUTY[pq[0]][int(fase * 8)]
            nz = 0
            if rq:
                acc += CPU / taxa
                while acc >= NOISE_PER[rq[1]]:
                    acc -= NOISE_PER[rq[1]]
                    bit = (lfsr ^ (lfsr >> 1)) & 1
                    lfsr = (lfsr >> 1) | (bit << 14)
                if not (lfsr & 1):
                    nz = rq[0]
            pul = 95.88 / (8128.0 / p + 100) if p else 0.0
            tnd = 159.79 / (1.0 / (nz / 12241.0) + 100) if nz else 0.0
            x = pul + tnd
            hp = 0.996 * (hp + x - ant); ant = x
            amostras.append(max(-32767, min(32767, int(hp * 52000))))
    with wave.open(arquivo, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(taxa)
        w.writeframes(struct.pack("<%dh" % len(amostras), *amostras))


# -----------------------------------------------------------------------------
#  CONVERTE PARA BYTES (formato do motor, ver src/musica.s)
# -----------------------------------------------------------------------------
CMD_FIM, CMD_PAUSA, CMD_INST, CMD_DEC, CMD_PARA = 0xFF, 0xFE, 0xFD, 0xFC, 0xFB


def compila(eventos, canal):
    out, total = [], 0
    for ev in eventos:
        if ev == "fim":
            out.append(CMD_PARA)
            continue
        nome, val = ev.split(":")
        val = int(val)
        if nome == "inst":
            out += [CMD_INST, val]
            continue
        if nome == "dec":
            out += [CMD_DEC, val]
            continue
        assert 1 <= val <= 255, "duracao fora de 1..255: " + ev
        total += val
        if nome == "-":
            out += [CMD_PAUSA, val]
        elif canal == 3:
            assert nome.startswith("R"), "no ruido use R0..R15: " + ev
            out += [int(nome[1:]), val]
        else:
            m = midi(nome) + (12 if canal == 2 else 0)   # triangulo soa 1 oitava abaixo do pulso
            i = m - NOTA0_MIDI
            assert 0 <= i < NUM_NOTAS, "nota fora da tabela: " + ev
            out += [i, val]
    assert total > 0, "canal sem nenhuma nota ou pausa (o motor travaria)"
    return out + [CMD_FIM], total


def gera_asm(compiladas):
    L = ["; =============================================================================",
         ";  musica_dados.s - GERADO por tools/musica/compor.py. NAO edite a mao:",
         ";  mude o compor.py e rode  python3 tools/musica/compor.py",
         "; =============================================================================",
         ""]
    for i, (const, _, _) in enumerate(MUSICAS):
        L.append("%s = %d" % (const, i))
    L.append("MUS_QTD = %d" % len(MUSICAS))
    L.append("; duracao de cada musica em quadros (1 volta). vitoria.s espera MUS_VITORIA_QUADROS")
    for const, _, canais in MUSICAS:
        L.append("%s_QUADROS = %d" % (const, duracao(canais[0])))
    L += ["", '.segment "RODATA"', "",
          "; periodo de cada nota (indice 0 = C2). Pulso: CPU / (16 * f) - 1. O triangulo",
          "; usa a mesma tabela e soa 1 oitava abaixo."]
    per = [periodo(i) for i in range(NUM_NOTAS)]
    for nome, f in (("mus_per_lo", lambda p: p & 0xFF), ("mus_per_hi", lambda p: p >> 8)):
        L.append(nome + ":")
        for k in range(0, NUM_NOTAS, 12):
            L.append("    .byte " + ", ".join("$%02X" % f(p) for p in per[k:k + 12]))
    L += ["", "; canais de cada musica: pulso1, pulso2, triangulo, ruido"]
    rot = [["mus_%s_%d" % (apelido, c) for c in range(4)] for _, apelido, _ in MUSICAS]
    L.append("mus_tab_lo:")
    for r in rot:
        L.append("    .byte " + ", ".join("<" + x for x in r))
    L.append("mus_tab_hi:")
    for r in rot:
        L.append("    .byte " + ", ".join(">" + x for x in r))
    for (const, apelido, _), canais in zip(MUSICAS, compiladas):
        L += ["", "; ---- %s ----" % const]
        for c, dados in enumerate(canais):
            L.append("mus_%s_%d:" % (apelido, c))
            for k in range(0, len(dados), 16):
                L.append("    .byte " + ", ".join("$%02X" % b for b in dados[k:k + 16]))
    L.append(gera_asm_sfx())
    L += ["", '.segment "CODE"', ""]
    return "\n".join(L)


# -----------------------------------------------------------------------------
#  SIMULA O MOTOR + O CHIP DE SOM, PARA O WAV
# -----------------------------------------------------------------------------
DUTY = [[0, 1, 0, 0, 0, 0, 0, 0], [0, 1, 1, 0, 0, 0, 0, 0], [0, 1, 1, 1, 1, 0, 0, 0], [1, 0, 0, 1, 1, 1, 1, 1]]
TRI = list(range(15, -1, -1)) + list(range(16))
NOISE_PER = [4, 8, 16, 32, 64, 96, 128, 160, 202, 254, 380, 508, 762, 1016, 2034, 4068]


def toca(canais, segundos, arquivo, taxa=44100):
    per = [periodo(i) for i in range(NUM_NOTAS)]
    ch = [dict(pos=0, timer=1, inst=0, vol=0, dec=0, dcnt=0, on=False, per=0, fase=0.0) for _ in range(4)]
    ruido = dict(lfsr=1, acc=0.0, env=0, envdiv=0, decai=False)
    amostras = []
    por_quadro = taxa / FPS
    acc_quadro = 0.0
    hp = 0.0
    ant = 0.0
    total_q = int(segundos * FPS)
    for _ in range(total_q):
        # --- motor (igual ao musica_update) ---
        for c in range(4):
            s, d = ch[c], canais[c]
            s["timer"] -= 1
            if s["timer"] == 0:
                while True:
                    b = d[s["pos"]]; s["pos"] += 1
                    if b == CMD_FIM:
                        s["pos"] = 0
                    elif b == CMD_PARA:
                        s["pos"] -= 1; s["timer"] = 255; s["on"] = False; s["vol"] = 0
                        break
                    elif b == CMD_INST:
                        s["inst"] = d[s["pos"]]; s["pos"] += 1
                    elif b == CMD_DEC:
                        s["dec"] = d[s["pos"]]; s["pos"] += 1
                    else:
                        dur = d[s["pos"]]; s["pos"] += 1
                        s["timer"] = dur
                        if b == CMD_PAUSA:
                            s["on"] = False; s["vol"] = 0
                        else:
                            s["on"] = True
                            if c < 2:
                                s["vol"] = s["inst"] & 15; s["dcnt"] = s["dec"]; s["per"] = per[b]
                            elif c == 2:
                                s["per"] = per[b]
                            else:
                                s["per"] = b
                                ruido["decai"] = not (s["inst"] & 0x10)
                                ruido["env"] = 15 if ruido["decai"] else s["inst"] & 15
                                ruido["envdiv"] = 0
                        break
            elif c < 2 and s["dec"]:
                s["dcnt"] -= 1
                if s["dcnt"] == 0:
                    s["dcnt"] = s["dec"]
                    if s["vol"] >= 2:
                        s["vol"] -= 1
        # --- chip de som, por ~735 amostras ---
        acc_quadro += por_quadro
        n = int(acc_quadro); acc_quadro -= n
        for _ in range(n):
            p = [0, 0]
            for c in range(2):
                s = ch[c]
                if s["on"] and s["per"] >= 8:
                    s["fase"] = (s["fase"] + CPU / (16 * (s["per"] + 1)) / taxa) % 1.0
                    p[c] = s["vol"] * DUTY[s["inst"] >> 6][int(s["fase"] * 8)]
            t = 0
            s = ch[2]
            if s["on"]:
                s["fase"] = (s["fase"] + CPU / (32 * (s["per"] + 1)) / taxa) % 1.0
            t = TRI[int(s["fase"] * 32)]
            nz = 0
            s = ch[3]
            if s["on"]:
                ruido["acc"] += CPU / taxa
                passo = NOISE_PER[s["per"] & 15]
                while ruido["acc"] >= passo:
                    ruido["acc"] -= passo
                    bit = (ruido["lfsr"] ^ (ruido["lfsr"] >> 1)) & 1
                    ruido["lfsr"] = (ruido["lfsr"] >> 1) | (bit << 14)
                if not (ruido["lfsr"] & 1):
                    nz = ruido["env"]
            pul = 95.88 / (8128.0 / (p[0] + p[1]) + 100) if p[0] + p[1] else 0.0
            tn = t / 8227.0 + nz / 12241.0
            tnd = 159.79 / (1.0 / tn + 100) if tn else 0.0
            x = pul + tnd
            hp = 0.996 * (hp + x - ant); ant = x          # tira o nivel DC (como o filtro do NES)
            amostras.append(max(-32767, min(32767, int(hp * 52000))))
        # envelope do ruido (240 vezes por segundo = 4 por quadro)
        if ch[3]["on"] and ruido["decai"]:
            taxa_env = (ch[3]["inst"] & 15) + 1
            for _ in range(4):
                ruido["envdiv"] += 1
                if ruido["envdiv"] >= taxa_env:
                    ruido["envdiv"] = 0
                    if ruido["env"] > 0:
                        ruido["env"] -= 1
    with wave.open(arquivo, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(taxa)
        w.writeframes(struct.pack("<%dh" % len(amostras), *amostras))


if __name__ == "__main__":
    compiladas = []
    for const, apelido, canais in MUSICAS:
        res = [compila(ev, c) for c, ev in enumerate(canais)]
        tamanhos = [t for _, t in res]
        assert len(set(tamanhos)) == 1, "%s: os canais tem tamanhos diferentes (quadros): %s" % (const, tamanhos)
        compiladas.append([b for b, _ in res])
        print("%-13s %5d quadros (%.1f s), %d bytes" % (const, tamanhos[0], tamanhos[0] / FPS, sum(len(b) for b, _ in res)))
    with open(os.path.join(RAIZ, "src", "musica_dados.s"), "w") as f:
        f.write(gera_asm(compiladas))
    os.makedirs(os.path.join(RAIZ, "build", "musica"), exist_ok=True)
    for (const, apelido, canais), dados in zip(MUSICAS, compiladas):
        tam = sum(int(e.split(":")[1]) for e in canais[0] if not e.startswith(("inst", "dec", "fim")))
        arq = os.path.join(RAIZ, "build", "musica", apelido + ".wav")
        if "fim" in canais[0]:
            toca(dados, tam / FPS + 1, arq)               # vinheta: 1 vez e 1 segundo de silencio
        else:
            toca(dados, 2 * tam / FPS, arq)               # 2 voltas, para ouvir a repeticao
        print("  ->", os.path.relpath(arq, RAIZ))
    for const, apelido, pl, rd in EFEITOS:
        arq = os.path.join(RAIZ, "build", "musica", "efeito_" + apelido + ".wav")
        toca_sfx(pl, rd, arq)
        print("%-13s %5d quadros  -> %s" % (const, max(len(pl or []), len(rd or [])), os.path.relpath(arq, RAIZ)))
