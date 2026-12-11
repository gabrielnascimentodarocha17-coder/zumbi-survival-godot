extends SceneTree

## Prova visual Fase 3 — animacoes (antes/depois).
## Cenario proprio (palco): chao + luz + Player/Zombie REAIS (mesmo codigo
## do jogo), camera frontal ou lateral, seguindo o jogador.
## Uso:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_fase3.gd -- <tag> <modo> <vista>
##   modos: run walk swing zattack batgrip clip
##   vistas: front side
##   clip: 4o arg = nome do clip (ex.: Run) e 5o arg = caminho do GLB
## Saida: /tmp/fase3_<tag>/f%04d.png a 30 fps + medicoes no stdout.

const BAT_LEN := 0.86

var _frames := 0
var _tag := "x"
var _mode := "run"
var _view := "front"
var _clip := "Run"
var _clip_glb := ""
var _player: Player = null
var _zombie: Zombie = null
var _cam: Camera3D = null
var _cam_offset := Vector3.ZERO
var _cam_target := Vector3.ZERO
var _outdir := ""
var _captured := 0
var _swing_done := false
var _bare_inst: Node3D = null
var _bare_anim: AnimationPlayer = null
var _bare_skel: Skeleton3D = null

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_tag = args[0]
	if args.size() > 1:
		_mode = args[1]
	if args.size() > 2:
		_view = args[2]
	if args.size() > 3:
		_clip = args[3]
	if args.size() > 4:
		_clip_glb = args[4]
	root.size = Vector2i(1280, 720)
	_outdir = "/tmp/fase3_" + _tag
	DirAccess.make_dir_recursive_absolute(_outdir)
	_build_stage()
	if _mode == "clip" or _mode == "walk":
		_build_bare()
	else:
		_build_actors()

func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.62, 0.68, 0.72)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.87, 0.9)
	e.ambient_light_energy = 0.9
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	root.add_child(sun)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 0.2, 80)
	shape.shape = box
	shape.position = Vector3(0, -0.1, 0)
	floor_body.add_child(shape)
	root.add_child(floor_body)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.52, 0.38)
	mat.roughness = 1.0
	ground.material_override = mat
	root.add_child(ground)
	# grade leve no chao para ler o deslocamento (1 m por quadrado)
	var grid := MeshInstance3D.new()
	var grid_mesh := ImmediateMesh.new()
	var grid_mat := StandardMaterial3D.new()
	grid_mat.albedo_color = Color(0.9, 0.9, 0.9)
	grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_mesh.surface_begin(Mesh.PRIMITIVE_LINES, grid_mat)
	for i in range(-10, 11):
		grid_mesh.surface_add_vertex(Vector3(i, 0.01, -10))
		grid_mesh.surface_add_vertex(Vector3(i, 0.01, 10))
		grid_mesh.surface_add_vertex(Vector3(-10, 0.01, i))
		grid_mesh.surface_add_vertex(Vector3(10, 0.01, i))
	grid_mesh.surface_end()
	grid.mesh = grid_mesh
	root.add_child(grid)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	root.add_child(_cam)

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null:
			return r
	return null

func _build_bare() -> void:
	var path := _clip_glb if _clip_glb != "" else "res://models/characters/player.glb"
	var packed: PackedScene = load(path)
	_bare_inst = packed.instantiate()
	root.add_child(_bare_inst)
	_bare_skel = _find_skeleton(_bare_inst)
	_bare_anim = _find_anim_player(_bare_inst)
	if _bare_anim != null:
		_bare_anim.play(_clip)
		_bare_anim.speed_scale = 1.0
		print("BARE clip=%s len=%.3f anims=%s" % [_clip, _bare_anim.get_animation(_clip).length if _bare_anim.has_animation(_clip) else -1.0, str(_bare_anim.get_animation_list())])
	# vista: de frente (camera em -Z, boneco olhando para -Z) ou de lado
	if _view == "front":
		_cam_offset = Vector3(0, 1.3, -3.2)
		_cam_target = Vector3(0, 1.0, 0)
	elif _view == "prof":
		# perfil de verdade: camera em +X, boneco sem girar (olha para -Z)
		_cam_offset = Vector3(3.2, 1.3, 0)
		_cam_target = Vector3(0, 1.0, 0)
	else:
		_cam_offset = Vector3(3.2, 1.3, 0)
		_cam_target = Vector3(0, 1.0, 0)
		# boneco de perfil: gira 90 graus para olhar para +X
		_bare_inst.rotation.y = -PI / 2.0

func _build_actors() -> void:
	_player = Player.new()
	_player.position = Vector3.ZERO
	# O Player do jogo nao cria a propria colisao (vem do game.tscn);
	# aqui criamos a capsula igual a do zumbi.
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.95, 0)
	_player.add_child(shape)
	root.add_child(_player)
	_player.health = 100

func _setup_actors() -> void:
	# Roda no frame 2: _ready() do Player/Zombie ja rodou (nao roda
	# durante _initialize()).
	if _mode == "run" or _mode == "batgrip" or _mode == "swing" or _mode == "zattack":
		_player.equip_weapon()
	if _mode == "swing" or _mode == "zattack":
		var dist := 1.5 if _mode == "swing" else 1.3
		var dir := Vector3.ZERO
		if _view == "front":
			dir = Vector3(0, 0, -1)
			_player.set("_facing_yaw", PI)
		else:
			dir = Vector3(1, 0, 0)
			_player.set("_facing_yaw", -PI / 2.0)
		_zombie = Zombie.create(_player, "zombie_male", dir * dist)
		root.add_child(_zombie)
		if _mode == "swing":
			# zumbi parado (nao persegue), so para receber o golpe
			_zombie.target = null
	if _mode == "run" or _mode == "batgrip":
		if _view == "front":
			_player.move_input = Vector2(0.707, -0.707) # corre para -Z (de frente p/ camera)
			_cam_offset = Vector3(0, 1.3, -3.2)
		else:
			_player.move_input = Vector2(0.707, 0.707) # corre para +X (perfil)
			_cam_offset = Vector3(0, 1.3, 3.2)
		if _mode == "batgrip" and _view == "side":
			_cam_offset = Vector3(0, 1.1, 2.2)
		if _mode == "batgrip" and _view == "front":
			_cam_offset = Vector3(0, 1.1, -2.2)
	if _mode == "swing" or _mode == "zattack":
		if _view == "front":
			_cam_offset = Vector3(0, 1.3, -3.2)
			_cam_target = Vector3(0, 1.0, -0.75)
		else:
			_cam_offset = Vector3(0.7, 1.3, 3.2)
			_cam_target = Vector3(0.7, 1.0, 0)

func _bat_tip() -> Vector3:
	if _player == null:
		return Vector3.ZERO
	var tilt: Node3D = _player.get("_bat_tilt")
	if tilt == null:
		return Vector3.ZERO
	for c in tilt.get_children():
		if c is Node3D:
			return (c as Node3D).global_transform * Vector3(0, BAT_LEN, 0)
	return Vector3.ZERO

func _bat_angle_deg() -> float:
	# angulo do taco vs vertical (0 = apontando para baixo, 180 = para cima)
	if _player == null:
		return -1.0
	var tilt: Node3D = _player.get("_bat_tilt")
	if tilt == null:
		return -1.0
	for c in tilt.get_children():
		if c is Node3D:
			var dir: Vector3 = ((c as Node3D).global_transform * Vector3(0, 1, 0) - (c as Node3D).global_transform.origin).normalized()
			return rad_to_deg(acos(clampf(dir.dot(Vector3.DOWN), -1.0, 1.0)))
	return -1.0

func _snap() -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/f%04d.png" % [_outdir, _captured])
	_captured += 1

func _measure(tag: String) -> void:
	if _player != null:
		var tip := _bat_tip()
		var ang := _bat_angle_deg()
		var hip := Vector3.ZERO
		var skel := _find_skeleton(_player)
		if skel != null:
			hip = skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
		print("MED %s f=%d anim=%s scale=%.2f pos=%s bat_tip=%s bat_vs_down=%.1fdeg bat_altura=%.2f hip_y=%.2f %s" % [
			tag, _frames, _player.current_anim_name(), _player.anim_speed_scale(),
			str(_player.global_position), str(tip), ang, tip.y, hip.y,
			("zumbi anim=%s estado=%d vida=%d dist=%.2f" % [_zombie.current_anim_name(), _zombie.state, _zombie.health, _zombie.global_position.distance_to(_player.global_position)]) if _zombie != null else ""])
	elif _bare_anim != null:
		print("MED %s f=%d clip=%s t=%.2f" % [tag, _frames, _bare_anim.current_animation, _bare_anim.current_animation_position])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2 and _player != null and _mode != "clip" and _mode != "walk":
		_setup_actors()
	# camera segue o jogador (ou fica fixa no palco)
	if _cam != null:
		if _player != null and (_mode == "run" or _mode == "batgrip"):
			_cam.global_position = _player.global_position + _cam_offset
			_cam.look_at(_player.global_position + Vector3(0, 1.0, 0))
		elif _player != null and (_mode == "swing" or _mode == "zattack"):
			_cam.global_position = _cam_offset
			_cam.look_at(_cam_target)
		else:
			_cam.global_position = _cam_offset
			_cam.look_at(_cam_target)
	# acoes por modo
	if _mode == "swing" and _frames == 30 and not _swing_done:
		_swing_done = true
		_player.try_attack()
		print("SWING disparado f=%d" % _frames)
	# captura: 30 fps (1 sim, 1 nao), por ~3 s (run/walk/clip) ou 2,5 s (swing) ou 4 s (zattack)
	var total := 180
	if _mode == "swing":
		total = 150
	elif _mode == "zattack":
		total = 240
	if _frames % 2 == 0 and _frames <= total:
		_snap()
		if _frames % 30 == 0:
			_measure(_mode)
	if _frames >= total + 2:
		_measure(_mode + "_fim")
		print("SHOT_DONE tag=%s modo=%s vista=%s frames=%d dir=%s" % [_tag, _mode, _view, _captured, _outdir])
		quit(0)
		return true
	return false
