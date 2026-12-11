# Atribuição — ícones do inventário

Ícones em SVG, de [game-icons.net](https://game-icons.net), repositório
[game-icons/icons](https://github.com/game-icons/icons), licença
**CC-BY 3.0** (uso livre, inclusive comercial, com atribuição — é o que
esta página faz). Os SVGs originais têm fundo preto; o script
`tools/make_pickup_assets.py` remove o fundo e deixa o ícone branco
sobre transparente — o HUD tinge cada ícone com a cor do item.

| Item no jogo | Ícone | Autor |
|---|---|---|
| Lata de comida | opened-food-can | Delapouite |
| Garrafa de água | water-bottle | Delapouite |
| Tábua de madeira | planks | Delapouite |
| Sucata de metal | metal-bar | Lorc |
| Pano | rolled-cloth | Delapouite |
| Álcool | health-potion | Delapouite |
| Curativo | bandage-roll | Lorc |

Som de coleta (`audio/pickup.wav`): "Coin01", do pack "Level up, power
up, Coin get (13 Sounds)", [OpenGameArt.org](https://opengameart.org),
licença **CC0** (domínio público). Original em AIFF guardado em
`~/workspace/zumbi-assets-staging/itens-coleta/audio-src/Coin01.aif`;
o WAV do jogo é o mesmo som cortado para 0,5 s e normalizado
(ver `tools/make_pickup_assets.py`).

## Ícones dos itens de crafting (Fase 2, item 5)

Os 3 ícones abaixo são desenhos próprios, simples, feitos para este
jogo (CC0, sem fonte externa — não são do game-icons.net):

| Item no jogo | Ícone | Origem |
|---|---|---|
| Bandagem | bandagem.svg | desenho próprio (faixa diagonal) |
| Tocha | tocha.svg | desenho próprio (chama + cabo) |
| Kit de reparo | kit_reparo.svg | desenho próprio (chave de boca) |

Som de crafting (`audio/craft.wav`): "100 CC0 SFX" (rubberduck),
[OpenGameArt.org](https://opengameart.org/content/100-cc0-sfx),
licença **CC0** — metal_03.ogg + tools_05.ogg em sequência (~1,0 s).
Originais em `~/workspace/zumbi-assets-staging/crafting/audio-src/`
(ver `tools/make_craft_assets.py`).
