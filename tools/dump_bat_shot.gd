extends SceneTree

## Replica o cenario do shot_armas.gd e mede a ponta do taco em
## relacao ao zumbi, quadro a quadro do balanco. Roda headless e sai.
##   godot --headless --fixed-fps 60 --path . -s tools/dump_bat_shot.gd

var _frames := 0
var _game: Node = null
var _player: Player = null
var _z: Zombie = null


func _bat_info(tag: String) -> void:
	var pivot: Node3D = _player.get("_bat_pivot")
	var tilt: Node3D = _player.get("_bat_tilt")
	var bat: Node3D = null
	for c in tilt.get_children():
		if c is Node3D:
			bat = c
	var tip: Vector3 = bat.global_transform * Vector3(0, 0.86, 0)
	var knob: Vector3 = bat.global_transform.origin
	var dir := (tip - knob).normalized()
	var fwd := _player.facing_dir()
	var zpos: Vector3 = _z.global_position
	# Distancia do segmento do taco (knob->tip) ao centro do zumbi.
	var seg := tip - knob
	var t := clampf((zpos - knob).dot(seg) / seg.length_squared(), 0.0, 1.0)
	var closest: Vector3 = knob + seg * t
	var dseg := closest.distance_to(zpos)
	print("BAT %s ponta=%s dir=%s dot_frente=%.2f dist_ponta_zumbi=%.2f dist_segmento_zumbi=%.2f zumbi=%s" % [
		tag, str(tip), str(dir), dir.dot(fwd),
		tip.distance_to(zpos), dseg, str(zpos)])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
		_player = _game.get_node("Player")
	if _frames == 10:
		for z in _game.zombies:
			z.global_position = _player.global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		var taco: Node = null
		for item in _game.items:
			if item.item_type == "taco_beisebol":
				taco = item
				break
		_player.global_position = taco.global_position + Vector3(1.0, 0, 0)
		_player.velocity = Vector3.ZERO
	if _frames == 32:
		_game.try_collect()
	if _frames == 52:
		_z = _game.zombies[0]
		_z.global_position = _player.global_position + _player.facing_dir() * 1.5
		_z.velocity = Vector3.ZERO
		print("CENARIO jogador=%s frente=%s zumbi=%s" % [
			str(_player.global_position), str(_player.facing_dir()), str(_z.global_position)])
	if _frames == 55:
		_game.try_attack()
	if _frames == 60:
		_bat_info("0,08 s")
	if _frames == 65:
		_bat_info("0,17 s")
	if _frames == 70:
		_bat_info("0,25 s GOLPE")
	if _frames == 75:
		_bat_info("0,33 s")
		quit(0)
		return true
	return false


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
