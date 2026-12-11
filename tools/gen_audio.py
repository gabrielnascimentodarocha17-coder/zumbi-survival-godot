"""Gera os sons do menu do jogo zumbi (sintetizados, sem sample externo):
- audio/click.wav: clique curto de UI (transiente + seno que decai), 44.1kHz mono 16-bit
- audio/ambient.wav: drone ambiente sombrio em loop (2 senos graves + vento filtrado),
  8 s, 44.1kHz mono 16-bit. O loop e' feito no Godot (AudioStreamWAV loop forward).
- audio/pickup.wav: NAO e' gerado aqui. E' o "Coin01" CC0 do OpenGameArt
  (pack "Level up, power up, Coin get"), cortado/normalizado por
  tools/make_pickup_assets.py. Rodar este script NAO toca no pickup.wav.
Rodar: python3 tools/gen_audio.py
"""
import math
import os
import struct
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")


def write_wav(path, samples):
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote %s (%d samples, %.2fs)" % (path, len(samples), len(samples) / SR))


def click():
    dur = 0.09
    t = np.arange(int(SR * dur)) / SR
    # corpo: seno 1500 Hz com decaimento rapido
    body = np.sin(2 * np.pi * 1500 * t) * np.exp(-t * 90.0)
    # transiente: ruido curto no inicio
    rng = np.random.default_rng(7)
    noise = rng.standard_normal(len(t)) * np.exp(-t * 400.0) * 0.5
    # leve grave para dar "peso" de botao
    thock = np.sin(2 * np.pi * 220 * t) * np.exp(-t * 120.0) * 0.6
    out = (body * 0.5 + noise * 0.6 + thock) * 0.9
    write_wav(os.path.join(OUT, "click.wav"), out)


def ambient():
    dur = 8.0
    n = int(SR * dur)
    t = np.arange(n) / SR
    # drone grave: 55 Hz + 82.5 Hz desafinados, LFO lento de amplitude
    lfo = 0.75 + 0.25 * np.sin(2 * np.pi * 0.11 * t)
    drone = (np.sin(2 * np.pi * 55.0 * t) * 0.5
             + np.sin(2 * np.pi * 82.4 * t) * 0.35
             + np.sin(2 * np.pi * 110.3 * t) * 0.15) * lfo
    # vento: ruido branco com passe-baixo simples (media movel) e LFO
    rng = np.random.default_rng(21)
    noise = rng.standard_normal(n)
    kernel = np.ones(400) / 400.0
    wind = np.convolve(noise, kernel, mode="same")
    wind = wind / (np.max(np.abs(wind)) + 1e-9) * 0.12
    wind *= 0.6 + 0.4 * np.sin(2 * np.pi * 0.07 * t + 1.3)
    out = drone * 0.5 + wind
    # crossfade das bordas para o loop nao estalar
    fade = int(SR * 0.4)
    ramp = np.linspace(0, 1, fade)
    out[:fade] *= ramp
    out[-fade:] *= ramp[::-1]
    write_wav(os.path.join(OUT, "ambient.wav"), out)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    click()
    ambient()
