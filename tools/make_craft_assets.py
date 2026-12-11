"""Prepara o som de crafting (Fase 2, item 5) a partir de fontes CC0
baixadas do OpenGameArt.org (sem login, sem conta):

- audio/craft.wav <- "100 CC0 SFX" (rubberduck), CC0 1.0
  https://opengameart.org/content/100-cc0-sfx
  = metal_03.ogg (0,35 s, batida de metal) + tools_05.ogg (0,57 s,
  ferramenta), em sequência com 0,05 s de intervalo: dois golpes de
  trabalho, ~1,0 s no total. Os OGGs originais ficam fora do projeto,
  em ~/workspace/zumbi-assets-staging/crafting/audio-src/.

O mesmo pack já forneceu eat/drink/heal no item 2 (CC0, gravação
real com microfone de celular — não é som sintetizado nem gerado
por IA). Cada trecho é normalizado para pico 0,80 e o WAV final é
mono 16-bit 44,1 kHz, mesmo formato dos outros efeitos do jogo.

Rodar: python3 tools/make_craft_assets.py
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")
SRC_DIR = "/home/hatch/workspace/zumbi-assets-staging/crafting/audio-src"

# (fonte, pausa antes em segundos) — dois golpes em sequência.
PARTS = [
    (os.path.join(SRC_DIR, "metal_03.ogg"), 0.0),
    (os.path.join(SRC_DIR, "tools_05.ogg"), 0.05),
]


def decode(path):
    """Decodifica qualquer formato com ffmpeg -> float32 mono 44,1 kHz."""
    cmd = ["ffmpeg", "-v", "error", "-i", path,
           "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def write_wav(path, samples):
    samples = np.clip(samples, -1.0, 1.0)
    pcm = (samples * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    print("wrote %s (%d samples, %.2fs, pico %.2f)" % (
        path, len(samples), len(samples) / SR, float(np.max(np.abs(samples)))))


def main():
    os.makedirs(OUT, exist_ok=True)
    total = 0.0
    for src, _gap in PARTS:
        total += decode(src).shape[0] / SR + _gap
    out = np.zeros(int(total * SR), dtype=np.float32)
    pos = 0
    for src, gap in PARTS:
        if not os.path.exists(src):
            raise SystemExit("fonte ausente: %s (ver docstring)" % src)
        pos += int(gap * SR)
        samples = decode(src)
        peak = float(np.max(np.abs(samples)))
        if peak > 0:
            samples = samples / peak * 0.80
        out[pos:pos + len(samples)] += samples
        pos += len(samples)
    write_wav(os.path.join(OUT, "craft.wav"), out)


if __name__ == "__main__":
    main()
