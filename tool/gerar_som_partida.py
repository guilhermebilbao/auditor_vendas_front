#!/usr/bin/env python3
"""Sintetiza o som da partida do medidor do Painel (spec 39).

Som original, gerado só por este script, sem gravações de terceiros. A curva
de giro segue a do ponteiro (`posicaoPartida` em lib/widgets/partida.dart):

    0,00-0,15 s  motor de arranque girando o motor
    0,15-0,20 s  o motor pega
    0,20-0,90 s  acelera até perto do corte de giro
    0,90-1,00 s  segura no alto, batendo no corte
    1,00-2,20 s  o giro cai devagar até a marcha lenta e o som some

Uso (no macOS, a conversão para AAC usa o afconvert do sistema):

    python3 tool/gerar_som_partida.py
"""

import array
import math
import os
import random
import subprocess
import tempfile
import wave

TAXA = 44100
DURACAO = 2.2
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(RAIZ, "assets", "sons", "partida.m4a")

GIRO_PARTIDA = 260.0
GIRO_LENTA = 850.0
GIRO_ALTO = 6300.0
CILINDROS = 4


def suave(x):
    """easeInOutCubic, como Curves.easeInOutCubic do Flutter."""
    x = min(max(x, 0.0), 1.0)
    return 4 * x ** 3 if x < 0.5 else 1 - (-2 * x + 2) ** 3 / 2


def acelera(x):
    """Sobe acelerando e chega ao alto sem tranco (easeInOut, como no app)."""
    x = min(max(x, 0.0), 1.0)
    return x * x * (3 - 2 * x) if x > 0.5 else 2 * x * x


def giro(t):
    """Rotação do motor (rpm) no instante t."""
    if t < 0.15:
        return GIRO_PARTIDA * (1 + 0.15 * math.sin(2 * math.pi * 9 * t))
    if t < 0.20:
        x = (t - 0.15) / 0.05
        return GIRO_PARTIDA + (1100 - GIRO_PARTIDA) * x
    if t < 0.90:
        return 1100 + (GIRO_ALTO - 1100) * acelera((t - 0.20) / 0.70)
    if t < 1.00:
        return GIRO_ALTO + 120 * math.sin(2 * math.pi * 30 * t)
    return GIRO_ALTO + (GIRO_LENTA - GIRO_ALTO) * suave((t - 1.00) / 1.20)


def carga(t):
    """Acelerador: cheio na subida, aliviado na descida."""
    if t < 0.15:
        return 0.35
    if t < 1.00:
        return 1.0
    return 0.45 - 0.2 * suave((t - 1.00) / 1.20)


def volume(t):
    entrada = min(t / 0.01, 1.0)
    saida = 1.0 if t < 1.75 else max(0.0, 1 - (t - 1.75) / 0.45) ** 1.6
    return entrada * saida


def sintetizar():
    rnd = random.Random(39)
    n = int(TAXA * DURACAO)
    fase = 0.0  # em ciclos de explosão
    fase_arranque = 0.0
    ruido_lp = 0.0
    corpo_lp = 0.0
    graves_hp = 0.0
    anterior = 0.0
    irregular = [1.0 + rnd.uniform(-0.18, 0.18) for _ in range(CILINDROS)]
    amostras = []
    for i in range(n):
        t = i / TAXA
        rpm = giro(t)
        explosoes = rpm / 60.0 * CILINDROS / 2  # explosões por segundo
        fase += explosoes / TAXA
        ciclo = fase % 1.0
        cilindro = int(fase) % CILINDROS
        c = carga(t)

        # Pulso de escape: harmônicos da frequência de explosão, mais brilho
        # com o acelerador cheio.
        brilho = 0.55 + 0.35 * c
        som = 0.0
        for k in range(1, 14):
            som += (brilho ** (k - 1)) / k ** 0.6 * math.sin(
                2 * math.pi * k * fase + 0.7 * k
            )
        # Meia ordem (o virabrequim): dá o ronco.
        som += 0.45 * math.sin(math.pi * fase)
        som *= irregular[cilindro] * (0.55 + 0.45 * c)

        # Ruído pulsado do escape e da admissão.
        branco = rnd.uniform(-1, 1)
        corte_ruido = min(0.9, 0.08 + rpm / 9000)
        ruido_lp += corte_ruido * (branco - ruido_lp)
        pulso = (0.5 + 0.5 * math.cos(2 * math.pi * ciclo)) ** 3
        som += (0.9 + 1.2 * c) * ruido_lp * pulso

        # Motor de arranque: o zumbido e o "rrr" das compressões.
        if t < 0.22:
            fase_arranque += (210 + 60 * t / 0.22) / TAXA
            dente = 2 * (fase_arranque % 1.0) - 1
            peso = 1.0 if t < 0.15 else max(0.0, 1 - (t - 0.15) / 0.07)
            som += 0.35 * peso * dente

        # Distorção suave e passa-baixa que abre com o giro.
        som = math.tanh(1.6 * som)
        corte = min(0.95, 0.12 + rpm / 11000)
        corpo_lp += corte * (som - corpo_lp)
        # Tira o subgrave que o alto-falante do celular não toca.
        graves_hp = 0.995 * (graves_hp + corpo_lp - anterior)
        anterior = corpo_lp
        amostras.append(graves_hp * volume(t))

    pico = max(abs(a) for a in amostras) or 1.0
    alvo = 10 ** (-3 / 20)  # -3 dBFS
    return [a / pico * alvo for a in amostras]


def gravar_wav(amostras, caminho):
    dados = array.array("h", (int(max(-1, min(1, a)) * 32767) for a in amostras))
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(TAXA)
        w.writeframes(dados.tobytes())


def main():
    os.makedirs(os.path.dirname(SAIDA), exist_ok=True)
    with tempfile.TemporaryDirectory() as pasta:
        wav = os.path.join(pasta, "partida.wav")
        gravar_wav(sintetizar(), wav)
        subprocess.run(
            ["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", wav, SAIDA],
            check=True,
        )
    print(f"gerado: {SAIDA} ({os.path.getsize(SAIDA)} bytes)")


if __name__ == "__main__":
    main()
