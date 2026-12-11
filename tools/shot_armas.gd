extends SceneTree

## Provas visuais das armas (Fase 2, item 4) para revisao.
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_armas.gd
## Salva /tmp/shot_armas_<tag>.png e os quadros do balanco
## /tmp/shot_armas_swing_<n>.png, e sai.
## - taco_mundo: taco no chao perto do jogador, botao COLETAR visivel
## - equipado: jogador com o taco na mao, ATACAR + "TACO — 30/30"
## - golpe: quadros do balanco (21 por golpe, 3 golpes)
## - morto: zumbi tombado no chao, contador "Zumbis: 5"

var _frames := 0
var _game: Node = null
var _swing_n := 0


func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_armas_%s.png" % tag)
	print("SHOT armas %s frame=%d" % [tag, _frames])


func _snap_swing() -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_armas_swing_%03d.png" % _swing_n)
	_swing_n += 1


func _place_zombie_in_front() -> void:
	var z = _game.zombies[0]
	var p = _game.get_node("Player")
	z.global_position = p.global_position + p.facing_dir() * 1.5
	z.velocity = Vector3.ZERO
	print("ZUMBI colocado a 1,5 m na frente: vida=%d" % z.health)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 10:
		for z in _game.zombies:
			z.global_position = _game.get_node("Player").global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		var taco: Node = null
		for item in _game.items:
			if item.item_type == "taco_beisebol":
				taco = item
				break
		_game.get_node("Player").global_position = taco.global_position + Vector3(1.0, 0, 0)
		_game.get_node("Player").velocity = Vector3.ZERO
	if _frames == 30:
		_snap("taco_mundo")
	if _frames == 32:
		_game.try_collect()
		print("COLETOU taco: equipado=%s" % str(_game.get_node("Player").weapon_equipped))
	if _frames == 50:
		_snap("equipado")
		var p = _game.get_node("Player")
		print("EQUIPADO taco na mao: pivot=%s tilt=%s" % [str(p.get("_bat_pivot") != null), str(p.get("_bat_tilt") != null)])
	if _frames == 52:
		_place_zombie_in_front()
	# Golpe 1: quadros 55..75 (0,35 s de balanco)
	if _frames == 55:
		_game.try_attack()
	if _frames >= 55 and _frames <= 75:
		_snap_swing()
	if _frames == 92:
		_game.try_attack()
	if _frames >= 92 and _frames <= 112:
		_snap_swing()
	if _frames == 115:
		var z = _game.zombies[0]
		print("DEPOIS 2 golpes: zumbi vida=%d (esperado 32)" % z.health)
		_snap("dois_golpes")
	# Golpe 3 (mata): quadros 130..150, queda 151..175
	if _frames == 130:
		_game.try_attack()
	if _frames >= 130 and _frames <= 150:
		_snap_swing()
	if _frames == 155:
		var z = _game.zombies[0]
		print("DEPOIS 3 golpes: vivo=%s vida=%d contador='%s'" % [str(z.alive), z.health, _game.get_node("HUD").zombie_label.text])
	if _frames == 175:
		_snap("morto")
		print("SHOT_DONE armas swing_frames=%d" % _swing_n)
		quit(0)
		return true
	return false


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
