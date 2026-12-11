extends SceneTree

## Mede para onde o taco aponta de verdade na mao do jogador (Idle e
## no meio do balanco). Roda headless e sai.
##   godot --headless --fixed-fps 60 --path . -s tools/dump_bat.gd

var _frames := 0
var _game: Node = null
var _player: Player = null


func _bat_info(tag: String) -> void:
	var pivot: Node3D = _player.get("_bat_pivot")
	var tilt: Node3D = _player.get("_bat_tilt")
	if pivot == null:
		print("BAT %s: sem pivot" % tag)
		return
	# A ponta do barril: o GLB tem o barril em +Y local, 0,86 m.
	var bat: Node3D = null
	for c in tilt.get_children():
		if c is Node3D:
			bat = c
	if bat == null:
		print("BAT %s: sem mesh" % tag)
		return
	var tip: Vector3 = bat.global_transform * Vector3(0, 0.86, 0)
	var knob: Vector3 = bat.global_transform.origin
	var hand: Vector3 = pivot.global_transform.origin
	var dir := (tip - knob).normalized()
	var fwd := _player.facing_dir()
	print("BAT %s mao=%s knob=%s ponta=%s dir_barril=%s frente=%s dot=%.2f pivot_yaw=%.2f twist=%.2f" % [
		tag, str(hand), str(knob), str(tip),
		str(dir), str(fwd), dir.dot(fwd), pivot.rotation.y,
		_player.get("_swing_twist")])


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
		_player = _game.get_node("Player")
	if _frames == 5:
		_player.equip_weapon()
	if _frames == 10:
		_bat_info("descanso")
	if _frames == 12:
		_game.try_attack()
	if _frames == 17:
		_bat_info("balanco meio (0,08 s)")
	if _frames == 22:
		_bat_info("balanco golpe (0,17 s)")
	if _frames == 28:
		_bat_info("balanco fim (0,27 s)")
	if _frames == 35:
		_bat_info("depois")
		quit(0)
		return true
	return false


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")
