extends SceneTree

## Verifica GLBs de personagens (v3 original x corrigido): ossos, clips
## (nomes/duracoes), meshes, tris, materiais. Uso:
##   godot --headless --path . -s tools/verify_glb.gd -- <glb1> <glb2> ...
## Imprime uma linha por GLB. Roda fora do projeto? Nao -- precisa de
## um projeto Godot qualquer; usa res:// ou caminho absoluto via load().

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for path in args:
		_verify(path)
	print("VERIFY_DONE")
	quit(0)

func _verify(path: String) -> void:
	var packed: PackedScene = load(path)
	if packed == null:
		print("VERIFY %s ERRO: nao carregou" % path)
		return
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	var skel: Skeleton3D = null
	var anim: AnimationPlayer = null
	var meshes: Array[MeshInstance3D] = []
	_collect(inst, skel, anim, meshes)
	# _collect nao devolve por ref em GDScript: refaz a busca
	skel = _find_skeleton(inst)
	anim = _find_anim(inst)
	meshes = _find_meshes(inst)
	var tris := 0
	for mi in meshes:
		var m := mi.mesh
		for s in m.get_surface_count():
			tris += m.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	var clips: Array[String] = []
	if anim != null:
		for n in anim.get_animation_list():
			var a := anim.get_animation(n)
			clips.append("%s=%.3fs" % [n, a.length])
	print("VERIFY %s bones=%d meshes=%d tris=%d mats=%d clips=[%s]" % [
		path.get_file(),
		skel.get_bone_count() if skel != null else -1,
		meshes.size(), tris,
		_count_materials(meshes),
		", ".join(clips)])
	inst.free()

func _collect(n: Node, skel: Skeleton3D, anim: AnimationPlayer, meshes: Array[MeshInstance3D]) -> void:
	pass

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null:
			return r
	return null

func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_anim(c)
		if r != null:
			return r
	return null

func _find_meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_find_meshes(c))
	return out

func _count_materials(meshes: Array[MeshInstance3D]) -> int:
	var seen := {}
	for mi in meshes:
		for s in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(s)
			if mat != null:
				seen[mat.get_instance_id()] = true
	return seen.size()
