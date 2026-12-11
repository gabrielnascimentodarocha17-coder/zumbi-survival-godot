extends SceneTree

## Prova em vídeo da câmera em terceira pessoa (Fase 3, 1.2.0).
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_camera120.gd
## Salva um PNG a cada 6 frames em /tmp/cam120/frame_%03d.png e sai.
## Depois: ffmpeg -framerate 10 -i /tmp/cam120/frame_%03d.png -c:v libx264
##   -pix_fmt yuv420p camera-1.2.0.mp4
## Roteiro (7 s a 60 fps):
##   1. jogador anda para frente enquanto a câmera gira (arrastar);
##   2. anda em outra direção com a câmera girada (relativo à câmera);
##   3. jogador de costas para a parede leste: câmera encurta (oclusão);
##   4. menu: órbita em terceira pessoa por trás do jogador parado.

var _frames := 0
var _shot := 0
var _game: Node = null
var _rig: Node = null

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	DirAccess.make_dir_recursive_absolute("/tmp/cam120")
	var packed: PackedScene = load("res://scenes/game.tscn")
	_game = packed.instantiate()
	root.add_child(_game)
	_rig = _game.get_node("CameraRig")

func _snap() -> void:
	_shot += 1
	var img := root.get_texture().get_image()
	img.save_png("/tmp/cam120/frame_%03d.png" % _shot)
	var cam: Camera3D = root.get_camera_3d()
	if _game != null:
		print("SHOT cam120 #%d frame=%d cam=%s player=%s yaw=%.2f dist=%.2f" % [
			_shot, _frames,
			str(cam.global_position if cam != null else null),
			str(_game.get_node("Player").global_position),
			_rig.yaw, _rig.current_distance()])
	else:
		print("SHOT cam120 #%d frame=%d MENU cam=%s" % [_shot, _frames,
			str(cam.global_position if cam != null else null)])

func _process(_delta: float) -> bool:
	_frames += 1
	# Afasta os zumbis para o vídeo não virar briga no meio da prova.
	if _frames == 2:
		for z in _game.zombies:
			z.global_position = _game.get_node("Player").global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
	# 1. Anda para frente girando a câmera (arrastar contínuo).
	if _frames == 10:
		Input.action_press("move_up")
	if _frames >= 10 and _frames < 90:
		_rig.drag_by(Vector2(2.5, 0))
	# 2. Gira mais e anda em outra direção (câmera já a ~-115°).
	if _frames == 90:
		Input.action_release("move_up")
		_rig.drag_by(Vector2(-300, 40))
	if _frames == 95:
		Input.action_press("move_up")
	if _frames == 150:
		Input.action_release("move_up")
	# 3. De costas para a parede leste: a câmera encurta (oclusão).
	if _frames == 155:
		var p = _game.get_node("Player")
		p.global_position = Vector3(38, 0, 0)
		p.velocity = Vector3.ZERO
		_rig.set_yaw_pitch(PI / 2.0, 18.0)
		print("PAREDE dist=%.2f cam=%s" % [_rig.current_distance(), str(_game.get_node("CameraRig/Camera3D").global_position)])
	if _frames == 200:
		_rig.set_yaw_pitch(PI / 2.0, 30.0)
	# 4. Menu: órbita em terceira pessoa por trás do jogador parado.
	# (Troca manual de cena: change_scene_to_file não tira da raiz
	# o jogo instanciado à mão por este script, então o menu nunca
	# aparecia — ver 1ª gravação, frames 234-420 ainda no jogo.)
	if _frames == 230:
		_game.queue_free()
		_game = null
		_rig = null
		var menu_packed: PackedScene = load("res://scenes/menu.tscn")
		var menu = menu_packed.instantiate()
		root.add_child(menu)
		print("MENU scene=%s" % str(root.get_camera_3d() != null))
	if _frames % 6 == 0 and _frames <= 420:
		_snap()
	if _frames == 420:
		print("SHOT_DONE cam120 shots=%d" % _shot)
		quit(0)
		return true
	return false
