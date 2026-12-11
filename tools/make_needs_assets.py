"""Prepara os sons de fome/sede/vida (Fase 2, item 2) a partir de fontes
CC0 baixadas do OpenGameArt.org (sem login, sem conta):

- audio/eat.wav   <- "7 eating crunches" (tito), crunch.3.ogg, 0,85 s, CC0
  https://opengameart.org/content/7-eating-crunches
- audio/drink.wav <- "100 CC0 SFX" (rubberduck), splash_01.ogg, 0,74 s, CC0
  https://opengameart.org/content/100-cc0-sfx
- audio/heal.wav  <- "100 CC0 SFX" (rubberduck), bell_02.ogg, 0,53 s, CC0
  https://opengameart.org/content/100-cc0-sfx

Cada OGG e' decodificado com ffmpeg para PCM float, normalizado para
pico 0,80 e salvo como WAV mono 16-bit 44,1 kHz (mesmo formato dos
outros efeitos do jogo). Os zips originais ficam fora do projeto, em
/tmp (ver RELATORIO.md da fase).

Rodar: python3 tools/make_needs_assets.py
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")

# caminho da fonte (OGG baixado) -> arquivo de saida no projeto.
SOURCES = {
    "eat.wav": "/tmp/crunch/crunch.3.ogg",
    "drink.wav": "/tmp/sfx100/splash_01.ogg",
    "heal.wav": "/tmp/sfx100/bell_02.ogg",
}


def decode_ogg(path):
    """Decodifica OGG/qualquer formato com ffmpeg -> float32 mono 44,1 kHz."""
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
    for out_name, src in SOURCES.items():
        if not os.path.exists(src):
            raise SystemExit("fonte ausente: %s (baixe de novo, ver docstring)" % src)
        samples = decode_ogg(src)
        peak = float(np.max(np.abs(samples)))
        if peak > 0:
            samples = samples / peak * 0.80
        write_wav(os.path.join(OUT, out_name), samples)


if __name__ == "__main__":
    main()
