class_name Inventory
extends RefCounted

## Inventário da Fase 2 (coleta de recursos). Contagem por tipo de item,
## guardada no jogador (Player.inventory). Sem save em disco ainda —
## a persistência entre sessões vem numa fase posterior.

## id -> {nome (pt-BR, sem emoji), cor (para o painel do HUD)}.
const ITEM_TYPES := {
	"lata_comida": {"nome": "Lata de comida", "cor": Color(0.85, 0.25, 0.15)},
	"garrafa_agua": {"nome": "Garrafa de água", "cor": Color(0.25, 0.55, 0.95)},
	"madeira": {"nome": "Tábua de madeira", "cor": Color(0.65, 0.45, 0.22)},
	"metal": {"nome": "Sucata de metal", "cor": Color(0.75, 0.40, 0.15)},
	"pano": {"nome": "Pano", "cor": Color(0.90, 0.85, 0.70)},
	"alcool": {"nome": "Álcool", "cor": Color(0.85, 0.60, 0.15)},
	"curativo": {"nome": "Curativo", "cor": Color(0.95, 0.95, 0.95)},
	## Fase 2 — crafting (item 5): itens CRIADOS, não coletados no
	## mundo. Aparecem na MOCHILA e têm botão USAR (ver main).
	"bandagem": {"nome": "Bandagem", "cor": Color(0.95, 0.90, 0.75)},
	"tocha": {"nome": "Tocha", "cor": Color(1.00, 0.60, 0.15)},
	"kit_reparo": {"nome": "Kit de reparo", "cor": Color(0.70, 0.75, 0.85)},
	## Fase 2 — armas: o taco é um item coletável, mas NÃO entra no
	## inventário (não aparece na MOCHILA nem tem botão USAR): ao
	## coletar ele equipa direto no jogador (ver main.try_collect).
	## O nome/cor aqui só servem para o botão COLETAR ("Taco de
	## beisebol") — por isso NÃO está em DISPLAY_ORDER.
	"taco_beisebol": {"nome": "Taco de beisebol", "cor": Color(0.65, 0.45, 0.20)},
}

## Ordem fixa das linhas no painel do HUD.
const DISPLAY_ORDER := ["lata_comida", "garrafa_agua", "madeira", "metal",
	"pano", "alcool", "curativo", "bandagem", "tocha", "kit_reparo"]

var _counts := {}


static func item_name(item_type: String) -> String:
	if ITEM_TYPES.has(item_type):
		return (ITEM_TYPES[item_type] as Dictionary)["nome"]
	return item_type


static func item_color(item_type: String) -> Color:
	if ITEM_TYPES.has(item_type):
		return (ITEM_TYPES[item_type] as Dictionary)["cor"]
	return Color.WHITE


func add(item_type: String, amount: int = 1) -> void:
	_counts[item_type] = count(item_type) + amount


## Fase 2 — uso de itens: tira unidades do inventário. Devolve false
## (sem tirar nada) se não há unidades suficientes.
func remove(item_type: String, amount: int = 1) -> bool:
	if count(item_type) < amount:
		return false
	_counts[item_type] = count(item_type) - amount
	return true


func count(item_type: String) -> int:
	return int(_counts.get(item_type, 0))


func total() -> int:
	var n := 0
	for k in _counts:
		n += int(_counts[k])
	return n


## Linhas "Nome: N" só dos tipos com pelo menos 1 unidade, na ordem fixa.
func lines() -> Array[String]:
	var out: Array[String] = []
	for t in DISPLAY_ORDER:
		var c := count(t)
		if c > 0:
			out.append("%s: %d" % [item_name(t), c])
	return out
