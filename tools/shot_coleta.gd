extends SceneTree

## Screenshots da coleta (Fase 2, item 1) para revisão visual. Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_coleta.gd
## Salva /tmp/shot_coleta_<tag>.png e sai.
## - wide: vista normal do jogo (itens visíveis perto do spawn do jogador)
## - perto: jogador a 1,0 m de um item, botão COLETAR visível
## - inventario: depois de coletar 2 itens, mochila + toast no HUD

var _frames := 0
var _game: Node = null

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_coleta_%s.png" % tag)
	print("SHOT coleta %s frame=%d" % [tag, _frames])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 10:
		_snap("wide")
	if _frames == 12:
		# Jogador ao lado do primeiro item (lata, a 1,0 m).
		var item: Node3D = _game.items[0]
		_game.get_node("Player").global_position = item.global_position + Vector3(1.0, 0, 1.0)
		_game.get_node("Player").velocity = Vector3.ZERO
	if _frames == 40:
		_snap("perto")
	if _frames == 42:
		_game.try_collect()
	if _frames == 44:
		# Segundo item: teleporta e coleta pelo botão.
		var item2: Node3D = _game.items[0]
		_game.get_node("Player").global_position = item2.global_position + Vector3(1.0, 0, 1.0)
		_game.get_node("Player").velocity = Vector3.ZERO
	if _frames == 70:
		_game.get_node("HUD").collect_button.pressed.emit()
	if _frames == 80:
		_snap("inventario")
		print("SHOT_DONE coleta inv=%d itens=%d" % [_game.get_node("Player").inventory.total(), _game.items.size()])
		quit(0)
		return true
	return false

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
