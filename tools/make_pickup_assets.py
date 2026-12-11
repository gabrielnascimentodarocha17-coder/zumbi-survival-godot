"""Prepara os icones do inventario (game-icons.net, CC-BY 3.0) e o som de
coleta (OpenGameArt, CC0) para o jogo. Reprodutivel: as fontes originais
ficam em ~/workspace/zumbi-assets-staging/itens-coleta/.

ICONES: os SVGs do game-icons.net vem com fundo preto (path M0 0h512v512H0z)
e icone branco. Este script remove o fundo e grava o SVG com icone branco
sobre transparente em assets/icons/<tipo>.svg — no HUD o TextureRect
tinge o icone com a cor do item (modulate). Autores (credito obrigatorio
CC-BY 3.0, ver assets/icons/ATTRIBUTION.md):
  lata_comida   <- Delapouite, opened-food-can
  garrafa_agua  <- Delapouite, water-bottle
  madeira      <- Delapouite, planks
  metal        <- Lorc, metal-bar
  pano         <- Delapouite, rolled-cloth
  alcool       <- Delapouite, health-potion
  curativo     <- Lorc, bandage-roll

SOM: audio/pickup.wav = "Coin01" do pack "Level up, power up, Coin get
(13 Sounds)" (OpenGameArt, CC0, autor nao identificado na pagina —
o pack declara CC0). O AIFF original tem 2,55 s mas a energia esta nos
primeiros 0,3 s; aqui ele e cortado para 0,5 s, normalizado e gravado
como WAV mono 44,1 kHz.

Rodar: python3 tools/make_pickup_assets.py
"""
import os
import re
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PROJ = os.path.dirname(HERE)
STAGING = "/home/hatch/workspace/zumbi-assets-staging/itens-coleta"
GI = "/tmp/gi-icons"

ICONS = {
    "lata_comida": ("delapouite", "opened-food-can"),
    "garrafa_agua": ("delapouite", "water-bottle"),
    "madeira": ("delapouite", "planks"),
    "metal": ("lorc", "metal-bar"),
    "pano": ("delapouite", "rolled-cloth"),
    "alcool": ("delapouite", "health-potion"),
    "curativo": ("lorc", "bandage-roll"),
}

BG = re.compile(r'<path d="M0 0h512v512H0z"/>')

def make_icons():
    out = os.path.join(PROJ, "assets", "icons")
    os.makedirs(out, exist_ok=True)
    for item_type, (author, name) in ICONS.items():
        src = os.path.join(GI, author, name + ".svg")
        if not os.path.exists(src):
            print("FALTA", src)
            sys.exit(1)
        svg = open(src, encoding="utf-8").read()
        cleaned, n = BG.subn("", svg, count=1)
        if n != 1:
            print("AVISO: fundo nao encontrado em", name)
        dst = os.path.join(out, item_type + ".svg")
        open(dst, "w", encoding="utf-8").write(cleaned)
        print("icone %s <- %s/%s (%d bytes)" % (item_type, author, name, len(cleaned)))

def make_sound():
    src = os.path.join(STAGING, "audio-src", "Coin01.aif")
    dst = os.path.join(PROJ, "audio", "pickup.wav")
    if not os.path.exists(src):
        print("FALTA", src)
        sys.exit(1)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src,
                    "-t", "0.5", "-ac", "1", "-ar", "44100",
                    "-af", "volume=4.0", dst], check=True)
    print("som pickup.wav <- Coin01.aif (0,5 s, mono 44,1 kHz)")

if __name__ == "__main__":
    make_icons()
    make_sound()
    print("PICKUP ASSETS OK")
