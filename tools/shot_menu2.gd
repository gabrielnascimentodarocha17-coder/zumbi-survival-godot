extends SceneTree

## Screenshot do menu em 1280x720 para revisao visual (1.0.3).
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_menu2.gd -- <tag>
## Salva /tmp/menu2_<tag>_f040.png e /tmp/menu2_<tag>_f120.png (dois
## angulos da orbita da camera, reproduziveis: mesmo frame = mesmo
## angulo, porque o _angle avanca 0,05/s com fixed-fps 60).

var _frames := 0
var _tag := "menu2"

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/menu.tscn")

func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/menu2_%s_%s.png" % [_tag, tag])
	print("MENU2 %s frame=%d" % [tag, _frames])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 40:
		_snap("f040")
	if _frames == 120:
		_snap("f120")
		print("MENU2_DONE tag=%s" % _tag)
		quit(0)
		return true
	return false
