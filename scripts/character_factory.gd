class_name CharacterFactory
extends RefCounted

## Carrega o modelo .glb do personagem se existir em res://models/characters/.
## Se não existir, monta um placeholder TEMPORÁRIO (cápsula + etiqueta
## "PLACEHOLDER — NÃO ENTREGAR") para o jogo rodar sem travar.
## O APK final NUNCA pode sair com placeholder ativo.
## Modelos reais chegam em ~/workspace/zumbi-assets-staging/characters/
## (outro agente) e devem ser copiados para res://models/characters/.

static var using_placeholder: bool = true

const GLB_PATHS := {
	"player": "res://models/characters/player.glb",
	"zombie_male": "res://models/characters/zombie_male.glb",
	"zombie_female": "res://models/characters/zombie_female.glb",
}

static func build_character(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	var glb_path: String = GLB_PATHS.get(kind, "")
	if glb_path != "" and ResourceLoader.exists(glb_path):
		var scene: PackedScene = load(glb_path)
		if scene != null:
			var inst: Node = scene.instantiate()
			root.add_child(inst)
			using_placeholder = false
			return root
	# ---- Placeholder temporário ----
	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.38
	capsule.height = 1.5
	body.mesh = capsule
	body.position = Vector3(0, 0.95, 0)
	var mat := StandardMaterial3D.new()
	match kind:
		"player":
			mat.albedo_color = Color(0.25, 0.55, 0.75)
		"zombie_male":
			mat.albedo_color = Color(0.45, 0.62, 0.32)
		"zombie_female":
			mat.albedo_color = Color(0.55, 0.42, 0.62)
		_:
			mat.albedo_color = Color(0.7, 0.7, 0.7)
	mat.roughness = 0.85
	body.material_override = mat
	root.add_child(body)
	# Cabeça — placeholder precisa ao menos sugerir um corpo humanoide.
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.24
	sphere.height = 0.48
	head.mesh = sphere
	head.position = Vector3(0, 1.95, 0)
	var head_mat := StandardMaterial3D.new()
	if kind.begins_with("zombie"):
		head_mat.albedo_color = Color(0.55, 0.68, 0.42)
	else:
		head_mat.albedo_color = Color(0.85, 0.68, 0.52)
	head_mat.roughness = 0.9
	head.material_override = head_mat
	root.add_child(head)
	# Aviso visível no mundo 3D — placeholder jamais passa despercebido.
	var tag := Label3D.new()
	tag.text = "PLACEHOLDER"
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.modulate = Color(1.0, 0.15, 0.15)
	tag.outline_size = 12
	tag.outline_modulate = Color(0, 0, 0)
	tag.pixel_size = 0.008
	tag.position = Vector3(0, 2.45, 0)
	root.add_child(tag)
	return root

## Procura um AnimationPlayer dentro do modelo carregado (só existe com .glb real).
static func find_anim_player(node: Node) -> AnimationPlayer:
	for child in node.get_children():
		if child is AnimationPlayer:
			return child
		var found := find_anim_player(child)
		if found != null:
			return found
	return null

## Procura o Skeleton3D do modelo (para o BoneAttachment3D do taco).
static func find_skeleton(node: Node) -> Skeleton3D:
	for child in node.get_children():
		if child is Skeleton3D:
			return child
		var found := find_skeleton(child)
		if found != null:
			return found
	return null
