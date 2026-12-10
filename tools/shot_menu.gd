extends SceneTree

## Screenshot do menu para revisão visual. Roda com Xvfb:
##   xvfb-run -a godot --path . -s tools/shot_menu.gd
## Salva /tmp/menu_shot.png e sai.

var _frames := 0

func _initialize() -> void:
	root.size = Vector2i(640, 360)
	change_scene_to_file("res://scenes/menu.tscn")

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 40:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/menu_shot.png")
		print("SHOT salvo: /tmp/menu_shot.png (%dx%d)" % [img.get_width(), img.get_height()])
		quit(0)
		return true
	return false
