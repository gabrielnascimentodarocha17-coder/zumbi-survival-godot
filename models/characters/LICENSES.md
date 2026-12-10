# Licenças — Personagens do jogo zumbi (Fase 1)

Toda a arte destes arquivos foi obtida de fontes gratuitas e livres, ou criada
neste projeto. Nada aqui exige pagamento, e nada foi baixado de site com login.

## Base dos personagens — Vitruvian (CC0)

- **O quê:** malha humana realista (corpo, rosto, olhos, mãos, pés) usada como base
  dos três personagens; rig Mixamo (`mixamo_vitruvian`) e pesos de skinning
  (`weights/mixamo.npz`) vindos do mesmo pacote.
- **Fonte:** https://github.com/seenbuklee/CharMorph-Vitruvian
  (release v1.6.1, `character.zip`)
- **Licença:** **CC0 1.0 Universal (domínio público)** — declarado no `config.yaml`
  do pacote (`license: CC0`) e no README do repositório. Baseado no "Antonia
  Polygon" modificado, relicenciado com a permissão do autor original.
- **Por que é livre:** CC0 permite uso comercial, modificação e redistribuição
  sem atribuição obrigatória. Os morphs de gênero (Ultra Masculine / Ultra
  Feminine / Muscular) são presets do próprio pacote.

## Ferramenta de importação — CharMorph (GPLv3, ferramenta, não é asset)

- **O quê:** addon de Blender usado apenas para importar a base Vitruvian e os
  pesos de skinning. Nenhum código ou arquivo do CharMorph é distribuído no jogo.
- **Fonte:** https://github.com/seenbuklee/CharMorph (v0.4.2)
- **Licença:** GPLv3 (ferramenta de build; não contamina os assets gerados).

## Animações — CMU Motion Capture Database (livre)

- **O quê:** capturas de movimento (BVH) retargetadas para o rig Mixamo:
  andar, correr, parado, soco/luta (base do ataque) — ver `README.md` para o
  mapeamento exato de cada clipe.
- **Fonte:** Carnegie Mellon Graphics Lab — http://mocap.cs.cmu.edu
  Conversão BVH por Bruce Hahne, espelho em
  https://github.com/una-dinosauria/cmu-mocap
- **Licença:** os dados são **gratuitos para uso em pesquisa e projetos
  comerciais em todo o mundo**, sem restrições (declaração do CMU e do
  conversor no README do espelho). Nenhuma atribuição obrigatória.
- **Arquivos usados:** `35_01.bvh`, `35_04.bvh` (andar), `16_15.bvh` / `07_01.bvh`
  (correr), `13_17.bvh` (boxe), `143_23.bvh` (socos) — detalhes no README.

## Roupa, cabelo e texturas — criação própria (este projeto)

- **O quê:** jaqueta, calça e botas do jogador; roupas rasgadas/sujas dos zumbis;
  cabelos em malha (caps); texturas PBR de tecido geradas com Material Maker.
- **Licença:** criadas neste projeto para o jogo do Gabriel (sem licença de
  terceiro envolvida). Fontes guardadas junto ao staging quando aplicável
  (grafos `.ptex` do Material Maker).

## Mixamo — NÃO usado por download direto

- O site mixamo.com exige login Adobe; este ambiente não tem navegador com
  login, então **nenhum arquivo foi baixado do mixamo.com**.
- O que vem do Mixamo aqui é apenas a **nomenclatura do esqueleto**
  (`mixamorig:Hips`, `mixamorig:LeftArm`, …) e os pesos de skinning, ambos
  vindos do pacote **Vitruvian CC0** (acima) — não do site Mixamo.
- Se o Gabriel quiser animações Mixamo no futuro, o agente principal precisará
  baixar os FBX com login Adobe (personagem + Walk/Run/Zombie Walk/Attack) e
  retargetar para este mesmo rig — o esqueleto já é compatível.

## Modelos avaliados e NÃO usados

- **Antonia** (CharMorph, CC-BY 3.0, Olaf Delgado-Friedrichs) —
  https://github.com/seenbuklee/CharMorph-Antonia — base feminina de reserva;
  não entrou nos arquivos finais (Vitruvian é superior e CC0).
- **Reom** (CharMorph, CC-BY, ComplexAce/Hope) —
  https://github.com/seenbuklee/CharMorph-Reom — base masculina de reserva;
  não entrou nos arquivos finais.
- **MB-Lab 1.8.1** (addon Blender, código aberto) —
  https://github.com/animate1978/MB-Lab — avaliado como gerador alternativo;
  não foi usado (sem roupas e com menos qualidade que o Vitruvian).
