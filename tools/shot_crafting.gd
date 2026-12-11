extends SceneTree

## Provas visuais do crafting (Fase 2, item 5) para revisao.
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_crafting.gd
## Salva /tmp/shot_crafting_<tag>.png e sai.
## - craft_menu: painel CRIAR ITENS aberto (jogo pausado), 3 receitas
##   com ingredientes e o que o jogador tem.
## - inventario: mochila com bandagem, tocha e kit de reparo criados.
## - cura: apos usar a bandagem (vida 50 -> 100, toast +50).
## - tocha_noite: tocha acesa as 23:00, luz quente ao redor do jogador.

var _frames := 0
var _game: Node = null


func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_crafting_%s.png" % tag)
	print("SHOT crafting %s frame=%d" % [tag, _frames])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 10:
		var p = _game.get_node("Player")
		for z in _game.zombies:
			z.global_position = p.global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		p.health = 50
		p.hunger = 50.0
		p.thirst = 50.0
		p.health_changed.emit(50, 100)
		p.inventory = Inventory.new()
		p.inventory.add("pano", 2)
		p.inventory.add("alcool", 2)
		p.inventory.add("madeira", 2)
		p.inventory.add("metal", 2)
		_game.get_node("HUD").set_inventory(p.inventory)
		print("SETUP inventario pano=2 alcool=2 madeira=2 metal=2 vida=50")
	if _frames == 30:
		_game.get_node("HUD").open_craft()
		print("MENU aberto pausado=%s" % str(paused))
	if _frames == 50:
		_snap("menu")
	if _frames == 55:
		_game.get_node("HUD").close_craft()
		print("CRIAR bandagem=%s tocha=%s kit=%s" % [str(_game.try_craft("bandagem")), str(_game.try_craft("tocha")), str(_game.try_craft("kit_reparo"))])
	if _frames == 70:
		_snap("inventario")
		print("MOCHILA: %s" % _game.get_node("HUD").inventory_text())
	if _frames == 75:
		print("USAR bandagem=%s vida=%d" % [str(_game.try_use_item("bandagem")), _game.get_node("Player").health])
	if _frames == 90:
		_snap("cura")
	if _frames == 95:
		_game.day_night.set_time(23.0, 1)
		print("USAR tocha=%s acesa=%s luz=%.2f" % [str(_game.try_use_item("tocha")), str(_game.get_node("Player").torch_lit), _game.get_node("Player").torch_light_energy()])
	if _frames == 115:
		_snap("tocha_noite")
		print("SHOT_DONE crafting")
		quit(0)
		return true
	return false


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
