extends SceneTree

## Screenshots de fome/sede/vida (Fase 2, item 2) para revisão visual.
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_fome_sede.gd
## Salva /tmp/shot_fome_<tag>.png e sai.
## - wide: vista normal, barras FOME/SEDE cheias abaixo da VIDA
## - uso: após comer 1 lata pelo botão USAR (toast + fome restaurada)
## - baixa: fome 15 / sede 10, barras vermelhas piscando
## - morte: morte por fome, tela de morte com a causa

var _frames := 0
var _game: Node = null

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_fome_%s.png" % tag)
	print("SHOT fome %s frame=%d" % [tag, _frames])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 10:
		_snap("wide")
	if _frames == 12:
		var p = _game.get_node("Player")
		p.inventory.add("lata_comida")
		p.inventory.add("garrafa_agua")
		p.inventory.add("curativo")
		p.hunger = 40.0
		p.thirst = 45.0
		_game.get_node("HUD").set_inventory(p.inventory)
		_game.get_node("HUD").set_hunger(40.0, 100.0)
		_game.get_node("HUD").set_thirst(45.0, 100.0)
	if _frames == 20:
		# Comer pelo botão USAR da linha da lata (caminho de toque).
		var hud = _game.get_node("HUD")
		for row in hud.inventory_rows.get_children():
			var kids: Array[Node] = row.get_children()
			if kids.size() >= 3 and kids[1] is Label and (kids[1] as Label).text.contains("Lata de comida"):
				(kids[2] as Button).pressed.emit()
	if _frames == 30:
		_snap("uso")
	if _frames == 32:
		var p = _game.get_node("Player")
		p.hunger = 15.0
		p.thirst = 10.0
		_game.get_node("HUD").set_hunger(15.0, 100.0)
		_game.get_node("HUD").set_thirst(10.0, 100.0)
	if _frames == 62:
		# ~0,5 s depois: o pisca já trocou para o vermelho vivo.
		_snap("baixa")
	if _frames == 64:
		var p = _game.get_node("Player")
		for z in _game.zombies:
			z.global_position = p.global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		p.health = 2
		p.hunger = 0.0
		p.thirst = 100.0
		p.health_changed.emit(2, 100)
	if _frames == 160:
		_snap("morte")
		print("SHOT_DONE fome morto=%s causa='%s'" % [
			str(_game.get_node("Player").dead),
			_game.get_node("HUD").death_cause_text()])
		quit(0)
		return true
	return false

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
