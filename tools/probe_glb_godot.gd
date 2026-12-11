extends SceneTree
## Probe: le um GLB de personagem no Godot e imprime a orientacao-mundo
## (coluna Y da base global) dos ossos da coluna + posicao dos pes,
## no frame 0 do clip. Uso: godot --headless --path. -s tools/probe_glb_godot.gd -- <glb> <clip>
## Saida: linhas "GODOT <osso> Ydir=(...)" e "GODOT PE esq=(...) dir=(...)".
var _skel: Skeleton3D = null
var _player: AnimationPlayer = null
var _clip := "Run"
var _frames := 0

func _initialize() -> void:
	print("PROBE START")
	var args: Array = OS.get_cmdline_user_args()
	var glb_path: String = args[0] if args.size() > 0 else "res://models/characters/player.glb"
	_clip = args[1] if args.size() > 1 else "Run"
	var res: Resource = load(glb_path)
	if res == null:
		print("GODOT ERRO: nao carregou ", glb_path)
		quit(1)
		return
	var inst: Node = res.instantiate()
	root.add_child(inst)
	for n in _all_nodes(inst):
		if n is Skeleton3D and _skel == null:
			_skel = n
		if n is AnimationPlayer and _player == null:
			_player = n
	if _skel == null or _player == null:
		print("GODOT ERRO: sem skeleton/player em ", glb_path)
		quit(1)
		return
	if _player.get_animation(_clip) == null:
		print("GODOT ERRO: clip ", _clip, " ausente; clips: ", _player.get_animation_list())
		quit(1)
		return
	_player.play(_clip)
	_player.seek(0.0, true)

func _process(_delta: float) -> bool:
	_frames += 1
	print("PROBE FRAME ", _frames)
	if _frames < 2:
		return false
	for bone_name in ["mixamorig_Hips", "mixamorig_Spine", "mixamorig_Spine1", "mixamorig_Spine2", "mixamorig_LeftArm", "mixamorig_LeftUpLeg", "mixamorig_RightUpLeg"]:
		var idx: int = _skel.find_bone(bone_name)
		if idx < 0:
			continue
		var gp: Transform3D = _skel.get_bone_global_pose(idx)
		var yd: Vector3 = gp.basis.y.normalized()
		print("GODOT %s Ydir=(%+.2f,%+.2f,%+.2f) pos=(%+.2f,%+.2f,%+.2f)" % [bone_name, yd.x, yd.y, yd.z, gp.origin.x, gp.origin.y, gp.origin.z])
	for bone_name in ["mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftHand", "mixamorig_RightHand"]:
		var idx: int = _skel.find_bone(bone_name)
		if idx < 0:
			continue
		var gp: Transform3D = _skel.get_bone_global_pose(idx)
		print("GODOT %s pos=(%+.3f,%+.3f,%+.3f)" % [bone_name, gp.origin.x, gp.origin.y, gp.origin.z])
	quit(0)
	return true

func _all_nodes(n: Node) -> Array:
	var out: Array = [n]
	for c in n.get_children():
		out += _all_nodes(c)
	return out
