extends SceneTree

## Screenshot da transição menu -> jogo, quadro a quadro. Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_transition.gd
## Aperta JOGAR no frame 30 e fotografa a cada 8 frames até o 130.
## Salva /tmp/trans_<tag>_fNNN.png e sai. Prova que não há quadro marrom.

var _frames := 0
var _tag := "trans"
var _pressed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/menu.tscn")

func _snap() -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/trans_%s_f%03d.png" % [_tag, _frames])
	print("TRANS f=%d cena=%s" % [_frames, current_scene.name if current_scene != null else "null"])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 30 and not _pressed:
		_pressed = true
		var menu: Node = current_scene
		menu.play_button.emit_signal("pressed")
		print("TRANS apertou JOGAR f=30")
	if _pressed and _frames >= 34 and _frames <= 130 and (_frames - 34) % 8 == 0:
		_snap()
	if _frames >= 130:
		print("TRANS_DONE tag=%s" % _tag)
		quit(0)
		return true
	return false
