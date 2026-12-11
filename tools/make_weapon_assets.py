"""Prepara os sons de arma (Fase 2, item 4) a partir de fontes CC0
baixadas do SpritePilot.com (sem login, sem conta):

- audio/swing.wav <- "Sword swing" (0,43 s), assobio rapido no ar.
  https://spritepilot.com/free-game-assets/sound-effects/combat
- audio/hit.wav   <- "Kick" (0,24 s), impacto surdo e duro no corpo.
  Mesmo pack, mesmo link.
- audio/fall.wav  <- "Body fall" (0,79 s), corpo caindo na terra.
  Mesmo pack, mesmo link.

Todos CC0 1.0 (ver rodape da pagina do pack). Os WAVs originais
(48 kHz mono) ficam fora do projeto, em
~/workspace/zumbi-assets-staging/armas/audio-src/.

Cada arquivo e' decodificado com ffmpeg para PCM float, normalizado
para pico 0,80 e salvo como WAV mono 16-bit 44,1 kHz (mesmo formato
dos outros efeitos do jogo).

Rodar: python3 tools/make_weapon_assets.py
"""
import os
import subprocess
import wave

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")
SRC_DIR = "/home/hatch/workspace/zumbi-assets-staging/armas/audio-src"

# arquivo de saida no projeto -> fonte em audio-src.
SOURCES = {
    "swing.wav": os.path.join(SRC_DIR, "sword-swing.wav"),
    "hit.wav": os.path.join(SRC_DIR, "kick.wav"),
    "fall.wav": os.path.join(SRC_DIR, "body-fall.wav"),
}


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
    for out_name, src in SOURCES.items():
        if not os.path.exists(src):
            raise SystemExit("fonte ausente: %s (baixe de novo, ver docstring)" % src)
        samples = decode(src)
        peak = float(np.max(np.abs(samples)))
        if peak > 0:
            samples = samples / peak * 0.80
        write_wav(os.path.join(OUT, out_name), samples)


if __name__ == "__main__":
    main()
