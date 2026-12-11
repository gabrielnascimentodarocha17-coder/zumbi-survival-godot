class_name PickupSpawner
extends Node

## Spawna os itens coletáveis da Fase 2 pelo mapa.
##
## 24 itens, posições FIXAS (não aleatórias): o mapa é igual em toda
## partida e os testes headless são determinísticos. A variação por
## partida ficou fora desta entrega (ver RELATORIO.md): com posições
## fixas o jogador decora os pontos, mas a aleatoriedade exigiria
## validar cada sorteio contra as zonas de exclusão em runtime — o
## validador já existe (Map.is_free_for_item), então é trabalho pequeno
## para a próxima fase, não desta.
##
## Posições escolhidas à mão, fora de ruínas, carros, árvores, postes,
## entulho, cercas e spawns de zumbi (ver Map.is_free_for_item); podem
## ficar sobre as ruas — a rua é transitável e o item fica visível.
## Tipos em ciclo para variar o mapa: 4 latas, 4 garrafas, 4 madeiras,
## 3 metais, 3 panos, 3 álcoois, 3 curativos.

const SPAWNS: Array = [
	["lata_comida", Vector2(-2, 8)],
	["garrafa_agua", Vector2(6, 8)],
	["madeira", Vector2(-10, -2)],
	["metal", Vector2(14, -2)],
	["pano", Vector2(-2, -12)],
	["alcool", Vector2(8, -12)],
	["curativo", Vector2(-12, 12)],
	["lata_comida", Vector2(16, 14)],
	["garrafa_agua", Vector2(-28, 2)],
	["madeira", Vector2(28, -12)],
	["metal", Vector2(-34, -24)],
	["pano", Vector2(34, -24)],
	["alcool", Vector2(-28, 30)],
	["curativo", Vector2(28, 30)],
	["lata_comida", Vector2(0, -18)],
	["garrafa_agua", Vector2(-18, -28)],
	["madeira", Vector2(18, -18)],
	["metal", Vector2(-6, 20)],
	["pano", Vector2(12, 24)],
	["alcool", Vector2(-36, 16)],
	["curativo", Vector2(36, 2)],
	["lata_comida", Vector2(-18, -36)],
	["garrafa_agua", Vector2(20, 34)],
	["madeira", Vector2(6, 36)],
]

var items: Array[PickupItem] = []


## Fase 2 — armas: 2 tacos de beisebol em pontos fixos do mapa,
## spawnados pelo mesmo sistema de pickup (proximidade 2,0 m + botão
## COLETAR). Posições validadas por Map.is_free_for_item() como as
## demais: (-4,16) perto da rua central, (24,2) no pátio leste.
## O taco é a ÚNICA arma da 1.1.0 — arma de fogo ficou fora (ver
## RELATORIO.md da fase). Se os 2 tacos quebrarem, não há mais arma
## na partida (durabilidade 30 golpes cada).
const WEAPON_SPAWNS: Array = [
	["taco_beisebol", Vector2(-4, 16)],
	["taco_beisebol", Vector2(24, 2)],
]


func spawn_all(parent: Node3D, map: Node, player: Node3D) -> Array[PickupItem]:
	items.clear()
	for spec in SPAWNS:
		var item_type: String = spec[0]
		var p: Vector2 = spec[1]
		if not map.is_free_for_item(p):
			push_warning("PickupSpawner: posição bloqueada, item pulado: %s %s" % [item_type, str(p)])
			continue
		var item := PickupItem.create(item_type, Vector3(p.x, 0, p.y), player)
		parent.add_child(item)
		items.append(item)
	for spec in WEAPON_SPAWNS:
		var item_type: String = spec[0]
		var p: Vector2 = spec[1]
		if not map.is_free_for_item(p):
			push_warning("PickupSpawner: posição bloqueada, arma pulada: %s %s" % [item_type, str(p)])
			continue
		var item := PickupItem.create(item_type, Vector3(p.x, 0, p.y), player)
		parent.add_child(item)
		items.append(item)
	print("PICKUPS spawnados=%d (esperado %d, incluindo %d tacos)" % [items.size(), SPAWNS.size() + WEAPON_SPAWNS.size(), WEAPON_SPAWNS.size()])
	return items
