extends SceneTree

## Screenshot do jogo (visão isométrica) para revisão visual. Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_game.gd
## Salva /tmp/shot_game_<tag>.png (tag via -- <tag>) e sai.
## Aproxima um zumbi do jogador no frame 5 para a foto mostrar os dois.

var _frames := 0
var _tag := "game"
var _game: Node = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_game_%s_%s.png" % [_tag, tag])
	var cam: Camera3D = root.get_camera_3d()
	print("SHOT %s frame=%d cam=%s player=%s" % [tag, _frames,
		str(cam.global_position if cam != null else null),
		str(_game.get_node("Player").global_position if _game != null else null)])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 5 and _game != null:
		# Um zumbi perto do jogador para a foto (não afeta o jogo real).
		var z: Node3D = _game.zombies[0]
		z.global_position = _game.get_node("Player").global_position + Vector3(3.0, 0, 2.0)
		z.velocity = Vector3.ZERO
	if _frames == 10:
		_snap("f10")
	if _frames == 40:
		_snap("f40")
		print("SHOT_DONE tag=%s" % _tag)
		quit(0)
		return true
	return false
