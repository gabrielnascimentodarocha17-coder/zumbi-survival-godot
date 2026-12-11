class_name Crafting
extends RefCounted

## Crafting (Fase 2, item 5). Combina materiais do inventário em itens
## úteis. Receitas fixas, sem addon: GLoot / inventory-system foram
## reavaliados (ver RELATORIO.md) e seguem pesados demais para 3
## receitas — este arquivo tem ~60 linhas e resolve.
##
## RECEITAS (registradas; ver RELATORIO.md da fase):
##   Bandagem:    pano 1 + álcool 1   -> bandagem, cura +50 vida ao usar
##                (o curativo pronto cura +40; gastar os materiais
##                vale a pena: +10 a mais por unidade).
##   Tocha:       madeira 1 + pano 1  -> tocha, acende ao usar e ilumina
##                por 120 s (luz quente OmniLight3D no jogador).
##   Kit de reparo: metal 1 + madeira 1 -> kit, repara o taco em +15 de
##                durabilidade ao usar (máx. 30; só com taco equipado).
##
## EQUILÍBRIO: os materiais são finitos no mundo (3 panos, 3 álcoois,
## 4 madeiras, 3 metais por partida, sem respawn). Máx. por partida:
## 3 bandagens OU 3 tochas OU 3 kits — na prática uma mistura, porque
## o pano é disputado por bandagem e tocha e a madeira por tocha e kit.
## O coquetel molotov do plano original NÃO entra: não há arma de fogo
## no jogo (ver RELATORIO.md). Respawn de itens fica fora do escopo.

## id -> {nome, ingredientes {tipo: qtd}, resultado, descricao}.
const RECIPES := {
	"bandagem": {
		"nome": "Bandagem",
		"ingredientes": {"pano": 1, "alcool": 1},
		"resultado": "bandagem",
		"descricao": "Cura +50 de vida ao usar. Melhor que o curativo (+40).",
	},
	"tocha": {
		"nome": "Tocha",
		"ingredientes": {"madeira": 1, "pano": 1},
		"resultado": "tocha",
		"descricao": "Acende ao usar e ilumina ao redor por 120 s.",
	},
	"kit_reparo": {
		"nome": "Kit de reparo",
		"ingredientes": {"metal": 1, "madeira": 1},
		"resultado": "kit_reparo",
		"descricao": "Repara o taco em +15 de durabilidade ao usar.",
	},
}

## Ordem fixa das receitas no menu de crafting.
const RECIPE_ORDER := ["bandagem", "tocha", "kit_reparo"]


static func recipe_ids() -> Array[String]:
	var out: Array[String] = []
	for id in RECIPE_ORDER:
		out.append(id)
	return out


static func recipe_name(recipe_id: String) -> String:
	if RECIPES.has(recipe_id):
		return String((RECIPES[recipe_id] as Dictionary)["nome"])
	return recipe_id


static func recipe_result(recipe_id: String) -> String:
	if RECIPES.has(recipe_id):
		return String((RECIPES[recipe_id] as Dictionary)["resultado"])
	return ""


static func recipe_description(recipe_id: String) -> String:
	if RECIPES.has(recipe_id):
		return String((RECIPES[recipe_id] as Dictionary)["descricao"])
	return ""


static func recipe_ingredients(recipe_id: String) -> Dictionary:
	if RECIPES.has(recipe_id):
		return (RECIPES[recipe_id] as Dictionary)["ingredientes"]
	return {}


## Ingredientes que faltam (nomes legíveis): vazio = dá para criar.
static func missing(inv: Inventory, recipe_id: String) -> Array[String]:
	var out: Array[String] = []
	for item_type in recipe_ingredients(recipe_id):
		var need: int = int(recipe_ingredients(recipe_id)[item_type])
		if inv.count(item_type) < need:
			out.append(Inventory.item_name(item_type))
	return out


static func can_craft(inv: Inventory, recipe_id: String) -> bool:
	if inv == null or not RECIPES.has(recipe_id):
		return false
	return missing(inv, recipe_id).is_empty()


## Cria o item: consome os materiais e adiciona o resultado. Sem
## materiais suficientes, NÃO cria nada e NÃO consome nada.
static func craft(inv: Inventory, recipe_id: String) -> bool:
	if not can_craft(inv, recipe_id):
		return false
	for item_type in recipe_ingredients(recipe_id):
		inv.remove(item_type, int(recipe_ingredients(recipe_id)[item_type]))
	inv.add(recipe_result(recipe_id))
	return true
