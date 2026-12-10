extends SceneTree

## Screenshots das animacoes corrigidas (1.0.3): jogador correndo com os
## bracos ao lado do corpo, zumbi em shamble com bracos para frente, e
## ataque visivel. Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_anim.gd -- <tag>
## Salva /tmp/anim_<tag>_run_fNN.png (corrida), _atk_fNN.png (ataque) e sai.

var _frames := 0
var _tag := "anim"
var _game: Node = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/game.tscn")

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/anim_%s_%s_f%03d.png" % [_tag, tag, _frames])
	var p: Node = _game.get_node("Player")
	var z: Node = _game.zombies[0]
	print("ANIM %s f=%d player_anim=%s zumbi_anim=%s zumbi_estado=%d" % [
		tag, _frames, p.current_anim_name(), z.current_anim_name(), z.state])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		_game = current_scene
	if _frames == 5 and _game != null:
		Input.action_press("move_up")
		# Zumbi perto, mas fora do alcance de ataque, para a foto da corrida.
		var z: Node3D = _game.zombies[0]
		z.global_position = _game.get_node("Player").global_position + Vector3(4.0, 0, 2.5)
		z.velocity = Vector3.ZERO
	if _frames == 20:
		_snap("run")
	if _frames == 32:
		_snap("run")
	if _frames == 44:
		_snap("run")
		# Agora o ataque: zumbi a 1,2 m do jogador.
		var z2: Node3D = _game.zombies[0]
		z2.global_position = _game.get_node("Player").global_position + Vector3(1.2, 0, 0)
		z2.velocity = Vector3.ZERO
	if _frames == 60:
		_snap("atk")
	if _frames == 72:
		_snap("atk")
	if _frames == 84:
		_snap("atk")
		print("ANIM_DONE tag=%s" % _tag)
		quit(0)
		return true
	return false
