extends SceneTree

## Screenshot do jogo num ponto dado (p/ revisar ruínas e carros).
## Uso: xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_spots.gd -- <tag> <x> <z>
## Salva /tmp/shot_spot_<tag>_f40.png e sai.

var _frames := 0
var _tag := "spot"
var _pos := Vector3.ZERO
var _game: Node = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	if args.size() > 2:
		_pos = Vector3(float(args[1]), 0, float(args[2]))
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 5 and _game != null:
		var p: Node3D = _game.get_node("Player")
		p.global_position = _pos
		p.velocity = Vector3.ZERO
		var z: Node3D = _game.zombies[0]
		z.global_position = _pos + Vector3(3.0, 0, 2.0)
		z.velocity = Vector3.ZERO
	if _frames == 40:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/shot_spot_%s_f40.png" % _tag)
		print("SHOT_DONE tag=%s pos=%s" % [_tag, str(_pos)])
		quit(0)
		return true
	return false
