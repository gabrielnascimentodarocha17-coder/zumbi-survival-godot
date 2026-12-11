"""Prepara o som ambiente noturno (Fase 2, item 3) a partir de fonte
CC0 baixada do OpenGameArt.org (sem login, sem conta):

- audio/night_ambience.ogg <- "Crickets Ambient Noise - loopable"
  (Wolfgang_ / Ted Kerr), grilos de noite, CC0 1.0
  https://opengameart.org/content/crickets-ambient-noise-loopable
  Arquivo original: crickets.mp3, 18,5 s, estereo 44,1 kHz, 192 kbps.

O MP3 original e' bem baixinho (pico 0,033, RMS 0,003) e tem o
padding tipico de MP3 nas pontas. O script:
  1. decodifica para mono 44,1 kHz;
  2. normaliza o pico para 0,50 (o volume final no jogo e' baixo de
     proposito: o player toca a -12 dB na noite cheia);
  3. faz crossfade de 0,3 s da cauda sobre a cabeca e descarta a
     cauda, para o loop nao ter clique nem silencio na emenda;
  4. salva como OGG Vorbis (formato certo para ambiencia longa;
     WAV de 18 s mono seria ~1,6 MB, OGG fica ~200 KB).

A analise da fonte (feita antes de converter): nivel estavel nos
18,5 s (RMS 0,0027-0,0047 por segundo, sem fade nem buraco) e 68%
da energia acima de 3 kHz (o chiado agudo tipico de grilo) — e'
grilo de verdade, nao ruido.

O MP3 original fica fora do projeto, em /tmp/crickets.mp3 (ver
RELATORIO.md da fase).

Rodar: python3 tools/make_night_assets.py
"""
import os
import subprocess

import numpy as np

SR = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "audio")
SRC = "/tmp/crickets.mp3"
CROSSFADE_SEC = 0.3
TARGET_PEAK = 0.50


def decode(path):
    """Decodifica qualquer formato com ffmpeg -> float32 mono 44,1 kHz."""
    cmd = ["ffmpeg", "-v", "error", "-i", path,
           "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float32)


def make_loop(samples):
    """Crossfade cauda->cabeca e descarta a cauda (loop sem emenda)."""
    n = int(CROSSFADE_SEC * SR)
    fade_in = np.linspace(0.0, 1.0, n, dtype=np.float32)
    fade_out = np.linspace(1.0, 0.0, n, dtype=np.float32)
    out = samples[:-n].copy()
    out[:n] = samples[:n] * fade_in + samples[-n:] * fade_out
    return out


def main():
    if not os.path.exists(SRC):
        raise SystemExit("fonte ausente: %s (baixe de novo, ver docstring)" % SRC)
    samples = decode(SRC)
    peak = float(np.max(np.abs(samples)))
    print("fonte: %.2f s, pico %.3f, RMS %.4f" % (
        len(samples) / SR, peak, float(np.sqrt(np.mean(samples ** 2)))))
    samples = samples / peak * TARGET_PEAK
    looped = make_loop(samples)
    os.makedirs(OUT, exist_ok=True)
    tmp_wav = "/tmp/night_ambience_loop.wav"
    pcm = np.clip(looped, -1.0, 1.0)
    pcm16 = (pcm * 32767).astype(np.int16)
    import wave
    with wave.open(tmp_wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm16.tobytes())
    out_path = os.path.join(OUT, "night_ambience.ogg")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", tmp_wav,
                    "-c:a", "libvorbis", "-q:a", "4", out_path],
                   check=True)
    print("wrote %s (%.2f s, pico %.2f, %d bytes)" % (
        out_path, len(looped) / SR, float(np.max(np.abs(looped))),
        os.path.getsize(out_path)))


if __name__ == "__main__":
    main()
