extends SceneTree

## Transição menu -> jogo, quadro a quadro (1.0.3 integração).
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_transition2.gd -- <tag>
## Aperta JOGAR no frame 30 e fotografa TODOS os frames de 28 a 150.
## Para cada frame imprime: média RGB, média da coluna x=0..2 (borda
## esquerda) e nº de pixels não-pretos na borda esquerda — para medir a
## duração do preto e caçar o risquinho branco da borda esquerda.
## Salva /tmp/trans2_<tag>_fNNN.png e sai.

var _frames := 0
var _tag := "trans2"
var _pressed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/menu.tscn")

func _stats(img: Image) -> Array:
	var w := img.get_width()
	var h := img.get_height()
	var sum_r := 0.0
	var sum_g := 0.0
	var sum_b := 0.0
	var edge_sum := 0.0
	var edge_bright := 0
	var n := 0
	for y in range(0, h, 4):
		for x in range(0, w, 4):
			var c := img.get_pixel(x, y)
			sum_r += c.r
			sum_g += c.g
			sum_b += c.b
			n += 1
		for x in range(0, 3):
			var c2 := img.get_pixel(x, y)
			var lum := (c2.r + c2.g + c2.b) / 3.0
			edge_sum += lum
			if lum > 0.25:
				edge_bright += 1
	var rows := h / 4
	return [sum_r / n, sum_g / n, sum_b / n, edge_sum / (rows * 3), edge_bright]

func _snap() -> void:
	var img := root.get_texture().get_image()
	var s := _stats(img)
	img.save_png("/tmp/trans2_%s_f%03d.png" % [_tag, _frames])
	print("TRANS2 f=%d cena=%s media=%.3f,%.3f,%.3f borda_esq=%.3f px_claros=%d" % [
		_frames, current_scene.name if current_scene != null else "null",
		s[0], s[1], s[2], s[3], s[4]])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 30 and not _pressed:
		_pressed = true
		var menu: Node = current_scene
		menu.play_button.emit_signal("pressed")
		print("TRANS2 apertou JOGAR f=30")
	if _frames >= 28 and _frames <= 150:
		_snap()
	if _frames >= 150:
		print("TRANS2_DONE tag=%s" % _tag)
		quit(0)
		return true
	return false
