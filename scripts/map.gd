extends Node3D

## Mapa pós-apocalíptico ~80x80 m, construído proceduralmente.
## Tudo com StaticBody3D + colisão: jogador e zumbis não atravessam
## paredes/carros nem saem do mapa.
##
## Versão 1.0.3 — polimento:
## - Personagens v3 (braços corrigidos no Blender: jogador com braços
##   ao lado do corpo, zumbis com braços para frente — ver
##   ~/workspace/zumbi-work/arms103/).
## - Carros v2 (rodas com sulco, caixa de roda, vidros com reflexo,
##   faróis com emissão, ferrugem mais fina).
## - Chão preenchido: 90 props (capim, arbusto, sucata, pneus) via
##   MultiMesh — ver _build_ground_props().
## - Carros: 4 GLBs (sedã verde-água, hatch vermelho, picape azul,
##   sedã bege batido) com textura PBR 512 px e colisão do tamanho real
##   de cada carro (sedãs 4,56 m, hatch 4,06 m, picape 4,76 m).
## - Paredes/chão: texturas PBR CC0 Poly Haven 1024 px (tijolo, tijolo
##   escuro, concreto sujo, asfalto rachado, terra, terra seca, entulho)
##   com correção de UV do BoxMesh (o motor empacota as 6 faces numa
##   grade 3x2, então uv1_scale = (3*L/tile, 2*H/tile) — sem isso o
##   tijolo sai 3x mais largo e 2x mais alto).
## - Peças GLB de ruína (topo quebrado, moldura de janela, pilha de
##   entulho, parede caída) via MultiMeshInstance3D (~9 draw calls
##   no total, em vez de ~100 instâncias soltas).
## - Poste caído: colisão alta (topo 1,0 m) sobre o poste — ver _fallen_pole.

const MAP_HALF := 40.0
const WALL_THICK := 0.4
const TEX_SCENERY := "res://textures/scenery/"
const TEX_VEHICLES := "res://textures/vehicles/"
const TEX_GROUND := "res://textures/ground_props/"
## Altura da colisão do poste caído (topo). O poste visual tem 0,32 m
## de diâmetro e a caixa antiga (topo 0,43 m) deixava o jogador subir
## por cima dele no celular (vídeo 45 s, ~35 s): ver _fallen_pole.
const POLE_COLLISION_HEIGHT := 1.0

var _mats := {}
## Tile real (metros por repetição da textura) por material.
var _tiles := {
	"ground": 4.0, "road": 4.0, "road_patch": 4.0, "grass_dead": 4.0,
	"dirt": 4.0, "concrete": 2.0, "concrete_dark": 2.0,
	"brick": 1.6, "brick_dark": 1.6, "rubble": 1.0,
}

## Peças GLB do cenário, coletadas durante a construção e instanciadas
## no fim via MultiMesh (1 draw call por tipo).
var _tops_a: Array[Transform3D] = []
var _tops_b: Array[Transform3D] = []
var _tops_c: Array[Transform3D] = []
var _tops_concrete: Array[Transform3D] = []
var _frames: Array[Transform3D] = []
var _piles: Array[Transform3D] = []
var _collapsed: Array[Transform3D] = []
## Props de chão (1.0.3): arbusto seco, capim, sucata e pneus — ver
## _build_ground_props(). 90 instâncias via MultiMesh (+4 draw calls).
var _bushes: Array[Transform3D] = []
var _grass: Array[Transform3D] = []
var _scraps: Array[Transform3D] = []
var _tires: Array[Transform3D] = []

func _ready() -> void:
	_make_materials()
	_build_ground()
	_build_boundary()
	_build_ruins()
	_build_cars()
	_build_dead_trees()
	_build_fallen_poles()
	_build_fences()
	_build_rubble()
	_build_ground_props()
	_build_scenery_pieces()

func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

## Material PBR (albedo + normal + ORM). metallic/roughness ficam em 1,0
## para o ORM mandar; normal_enabled é obrigatório (sem ele o normal
## é ignorado em silêncio). uv1_scale = ONE: o UV das peças GLB já
## vem na escala do tile; para BoxMesh, usar _flat_mat/_wall_mat.
func _pbr(albedo: String, normal: String, orm: String, tint := Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(albedo)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(normal)
	m.normal_scale = 1.0
	m.orm_texture = load(orm)
	m.metallic = 1.0
	m.roughness = 1.0
	return m

## Clone do material base com uv1_scale para uma peça CHATA (chão/rua):
## a face de cima tem U = tamanho em X e V = tamanho em Z.
## NOTA: duplicate() do Godot 4.7 NÃO copia orm_texture — reatribuir.
func _flat_mat(key: String, size_x: float, size_z: float) -> StandardMaterial3D:
	var base := _mats[key] as StandardMaterial3D
	var m := base.duplicate() as StandardMaterial3D
	m.orm_texture = base.orm_texture
	var tile: float = _tiles[key]
	m.uv1_scale = Vector3(3.0 * size_x / tile, 2.0 * size_z / tile, 1.0)
	return m

## Clone do material base com uv1_scale para um trecho de PAREDE:
## as faces laterais têm U = comprimento do trecho e V = altura.
## NOTA: duplicate() do Godot 4.7 NÃO copia orm_texture — reatribuir.
func _wall_mat(key: String, length: float, height: float) -> StandardMaterial3D:
	var base := _mats[key] as StandardMaterial3D
	var m := base.duplicate() as StandardMaterial3D
	m.orm_texture = base.orm_texture
	var tile: float = _tiles[key]
	m.uv1_scale = Vector3(3.0 * length / tile, 2.0 * height / tile, 1.0)
	return m

func _make_materials() -> void:
	_mats["ground"] = _pbr(TEX_SCENERY + "dry_ground_albedo.jpg",
		TEX_SCENERY + "dry_ground_normal.png", TEX_SCENERY + "dry_ground_orm.png")
	_mats["road"] = _pbr(TEX_SCENERY + "asphalt_cracked_albedo.jpg",
		TEX_SCENERY + "asphalt_cracked_normal.png", TEX_SCENERY + "asphalt_cracked_orm.png")
	_mats["road_patch"] = _pbr(TEX_SCENERY + "asphalt_cracked_albedo.jpg",
		TEX_SCENERY + "asphalt_cracked_normal.png", TEX_SCENERY + "asphalt_cracked_orm.png",
		Color(0.75, 0.75, 0.75))
	_mats["grass_dead"] = _pbr(TEX_SCENERY + "dry_ground_albedo.jpg",
		TEX_SCENERY + "dry_ground_normal.png", TEX_SCENERY + "dry_ground_orm.png")
	_mats["dirt"] = _pbr(TEX_SCENERY + "dirt_albedo.jpg",
		TEX_SCENERY + "dirt_normal.png", TEX_SCENERY + "dirt_orm.png")
	_mats["concrete"] = _pbr(TEX_SCENERY + "concrete_dirty_albedo.jpg",
		TEX_SCENERY + "concrete_dirty_normal.png", TEX_SCENERY + "concrete_dirty_orm.png")
	_mats["concrete_dark"] = _pbr(TEX_SCENERY + "concrete_dirty_albedo.jpg",
		TEX_SCENERY + "concrete_dirty_normal.png", TEX_SCENERY + "concrete_dirty_orm.png",
		Color(0.7, 0.7, 0.7))
	_mats["brick"] = _pbr(TEX_SCENERY + "brick_albedo.jpg",
		TEX_SCENERY + "brick_normal.png", TEX_SCENERY + "brick_orm.png")
	_mats["brick_dark"] = _pbr(TEX_SCENERY + "brick_dark_albedo.jpg",
		TEX_SCENERY + "brick_dark_normal.png", TEX_SCENERY + "brick_dark_orm.png")
	_mats["rubble"] = _pbr(TEX_SCENERY + "rubble_albedo.jpg",
		TEX_SCENERY + "rubble_normal.png", TEX_SCENERY + "rubble_orm.png")
	# Props de chão (1.0.3): texturas PBR procedurais 512 px. O capim
	# é feito de planos sem espessura: o material compartilhado precisa
	# de cull desligado, senão metade das lâminas some dependendo do
	# ângulo (o arbusto usa o mesmo material; cull off não o prejudica).
	_mats["dry_straw"] = _pbr(TEX_GROUND + "dry_straw_albedo.png",
		TEX_GROUND + "dry_straw_normal.png", TEX_GROUND + "dry_straw_orm.png")
	_mats["dry_straw"].cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["rust"] = _pbr(TEX_GROUND + "rust_albedo.png",
		TEX_GROUND + "rust_normal.png", TEX_GROUND + "rust_orm.png")
	_mats["rubber"] = _pbr(TEX_GROUND + "rubber_albedo.png",
		TEX_GROUND + "rubber_normal.png", TEX_GROUND + "rubber_orm.png")
	_mats["wood_dead"] = _mat(Color(0.36, 0.29, 0.2))
	_mats["trunk"] = _mat(Color(0.28, 0.22, 0.16))

## Caixa estática com colisão. size em metros, pos = centro.
func _box(parent: Node, size: Vector3, pos: Vector3, mat: StandardMaterial3D, rot_y: float = 0.0, collide: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)
	if collide:
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
	return body

## Colisão sem visual (ex.: sob pilhas de entulho, seguindo peças GLB).
func _collision_box(parent: Node, size: Vector3, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	shape.shape = box_shape
	body.add_child(shape)
	return body

## Mesh visual sem colisão, filho de um corpo existente.
func _visual_box(parent: Node3D, size: Vector3, pos: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	parent.add_child(mesh)
	return mesh

func _visual_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	mesh.mesh = cyl
	mesh.material_override = mat
	mesh.position = pos
	mesh.rotation = rot
	parent.add_child(mesh)
	return mesh

## Primeiro MeshInstance3D dentro de um nó (ex.: GLB instanciado).
func _find_mesh_instance(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh_instance(c)
		if r != null:
			return r
	return null

## Mesh de um GLB (para MultiMesh). A instância temporária é liberada;
## a mesh sobrevive porque o MultiMesh segura a referência.
func _glb_mesh(path: String) -> Mesh:
	var packed: PackedScene = load(path)
	var inst: Node = packed.instantiate()
	var mi := _find_mesh_instance(inst)
	var mesh: Mesh = mi.mesh
	inst.free()
	return mesh

func _multimesh(mesh: Mesh, transforms: Array[Transform3D], mat: StandardMaterial3D) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	add_child(mmi)

# ---------------------------------------------------------------- chão

func _build_ground() -> void:
	_box(self, Vector3(80, 0.5, 80), Vector3(0, -0.25, 0), _flat_mat("ground", 80, 80))
	# Ruas de asfalto quebrado (visuais, levemente acima do chão).
	_visual_box(self, Vector3(80, 0.04, 9), Vector3(0, 0.02, 0), _flat_mat("road", 80, 9))
	_visual_box(self, Vector3(9, 0.04, 80), Vector3(0, 0.02, 0), _flat_mat("road", 9, 80))
	_visual_box(self, Vector3(80, 0.04, 6), Vector3(0, 0.02, -24), _flat_mat("road", 80, 6))
	_visual_box(self, Vector3(6, 0.04, 80), Vector3(24, 0.02, 0), _flat_mat("road", 6, 80))
	# Remendos e rachaduras do asfalto.
	_visual_box(self, Vector3(6, 0.05, 3), Vector3(-14, 0.03, 2), _flat_mat("road_patch", 6, 3))
	_visual_box(self, Vector3(3, 0.05, 5), Vector3(8, 0.03, -2), _flat_mat("road_patch", 3, 5))
	_visual_box(self, Vector3(4, 0.05, 2.5), Vector3(24, 0.03, 14), _flat_mat("road_patch", 4, 2.5))
	_visual_box(self, Vector3(5, 0.05, 2), Vector3(-4, 0.03, -24), _flat_mat("road_patch", 5, 2))
	# Manchas de mato morto e terra.
	_visual_box(self, Vector3(10, 0.05, 8), Vector3(-32, 0.03, 8), _flat_mat("grass_dead", 10, 8))
	_visual_box(self, Vector3(8, 0.05, 10), Vector3(14, 0.03, 30), _flat_mat("grass_dead", 8, 10))
	_visual_box(self, Vector3(12, 0.05, 7), Vector3(34, 0.03, -28), _flat_mat("grass_dead", 12, 7))
	_visual_box(self, Vector3(9, 0.05, 9), Vector3(-14, 0.03, -34), _flat_mat("dirt", 9, 9))
	_visual_box(self, Vector3(7, 0.05, 7), Vector3(32, 0.03, 32), _flat_mat("dirt", 7, 7))

func _build_boundary() -> void:
	var h := 3.0
	_box(self, Vector3(81, h, 1), Vector3(0, h / 2, -40.5), _wall_mat("concrete_dark", 81, h))
	_box(self, Vector3(81, h, 1), Vector3(0, h / 2, 40.5), _wall_mat("concrete_dark", 81, h))
	_box(self, Vector3(1, h, 81), Vector3(-40.5, h / 2, 0), _wall_mat("concrete_dark", 81, h))
	_box(self, Vector3(1, h, 81), Vector3(40.5, h / 2, 0), _wall_mat("concrete_dark", 81, h))
	# Destroços sobre o muro para não parecer parede lisa de arena.
	_box(self, Vector3(3, 0.7, 1.2), Vector3(-18, 3.3, -40.5), _wall_mat("rubble", 3, 0.7), 0.15)
	_box(self, Vector3(2.5, 0.6, 1.2), Vector3(22, 3.2, 40.5), _wall_mat("rubble", 2.5, 0.6), -0.2)
	_box(self, Vector3(2, 0.8, 1.2), Vector3(-40.5, 3.3, 12), _wall_mat("rubble", 2, 0.8), 0.0)

# ---------------------------------------------------------------- ruínas

func _build_ruins() -> void:
	_ruin(Vector3(-26, 0, -14), Vector2(12, 9), 4.5, "brick", "south")
	_ruin(Vector3(24, 0, -26), Vector2(10, 8), 5.5, "concrete", "west")
	_ruin(Vector3(-24, 0, 18), Vector2(11, 8), 3.8, "brick_dark", "north")
	_ruin(Vector3(26, 0, 16), Vector2(9, 10), 4.8, "concrete", "west")
	_ruin(Vector3(-8, 0, -32), Vector2(8, 7), 3.2, "brick", "north")

## Prédio em ruína: 4 paredes sem teto, alturas diferentes por parede,
## janelas vazias, porta, entulho dentro. door_side = parede com a porta.
## mat_key: "brick" | "brick_dark" | "concrete".
func _ruin(center: Vector3, size: Vector2, h_base: float, mat_key: String, door_side: String) -> void:
	var w := size.x
	var d := size.y
	var hw := w / 2.0
	var hd := d / 2.0
	# Parede norte (z = cz - hd), direção +x
	_ruin_wall(center + Vector3(-hw, 0, -hd), Vector3(1, 0, 0), w, h_base * 0.9, mat_key, door_side == "north", "north")
	# Parede sul (z = cz + hd), direção +x
	_ruin_wall(center + Vector3(-hw, 0, hd), Vector3(1, 0, 0), w, h_base, mat_key, door_side == "south", "south")
	# Parede oeste (x = cx - hw), direção +z
	_ruin_wall(center + Vector3(-hw, 0, -hd), Vector3(0, 0, 1), d, h_base * 0.7, mat_key, door_side == "west", "west")
	# Parede leste (x = cx + hw), direção +z
	_ruin_wall(center + Vector3(hw, 0, -hd), Vector3(0, 0, 1), d, h_base * 1.15, mat_key, door_side == "east", "east")
	# Pilha de entulho dentro da ruína (no lugar das 4 caixas cinza).
	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(center.x * 31.0 + center.z * 17.0)) + 7
	var rx := rng.randf_range(-hw + 2.0, hw - 2.0)
	var rz := rng.randf_range(-hd + 2.0, hd - 2.0)
	var s := rng.randf_range(0.9, 1.3)
	var rot := rng.randf_range(0, TAU)
	var pile_pos := center + Vector3(rx, 0, rz)
	_piles.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), pile_pos))
	_collision_box(self, Vector3(1.0 * s, 0.4, 1.0 * s), pile_pos + Vector3(0, 0.2, 0), rot)
	# Viga caída dentro.
	_box(self, Vector3(3.2, 0.35, 0.35), center + Vector3(1, 0.4, 0.5), _mats["wood_dead"], 0.6)
	# Parede caída encostada por fora, na parede oposta à porta
	# (se a porta é lateral, usa a norte) — nunca cobre a porta.
	var collapse_north := door_side != "north"
	var wall_z := center.z - hd if collapse_north else center.z + hd
	var lean := 0.44 if collapse_north else -0.44
	var cpos := Vector3(center.x - hw + w * 0.6, -0.05,
		wall_z - 0.75 if collapse_north else wall_z + 0.75)
	_collapsed.append(Transform3D(Basis(Vector3.RIGHT, lean), cpos))
	var cbody := StaticBody3D.new()
	cbody.position = cpos
	cbody.rotation = Vector3(lean, 0, 0)
	add_child(cbody)
	var cshape := CollisionShape3D.new()
	var cbox := BoxShape3D.new()
	cbox.size = Vector3(2.4, 1.15, 0.35)
	cshape.shape = cbox
	cshape.position = Vector3(0, 0.55, 0)
	cbody.add_child(cshape)

## Parede com janelas vazias e (opcional) porta. Sem teto, topo quebrado.
## side: "north" | "south" | "west" | "east" (lado de fora p/ molduras).
func _ruin_wall(start: Vector3, dir: Vector3, length: float, height: float, mat_key: String, has_door: bool, side: String) -> void:
	var door_a := -1.0
	var door_b := -1.0
	if has_door:
		door_a = length * 0.5 - 0.75
		door_b = length * 0.5 + 0.75
	var win_a := Vector2(length * 0.24 - 0.9, length * 0.24 + 0.9)
	var win_b := Vector2(length * 0.76 - 0.9, length * 0.76 + 0.9)
	# Intervalos sólidos (sem porta nem janelas) -> parede cheia do chão ao topo.
	var solid := _subtract_intervals(Vector2(0, length), [Vector2(door_a, door_b), win_a, win_b])
	for seg in solid:
		_seg_box(start, dir, seg.x, seg.y, 0.0, height, mat_key)
	# Peitoril (0..0.9) e verga (2.1..topo) sob/acima de cada janela.
	for win in [win_a, win_b]:
		_seg_box(start, dir, win.x, win.y, 0.0, 0.9, mat_key)
		_seg_box(start, dir, win.x, win.y, 2.1, height, mat_key)
	# Verga acima da porta (2.2..topo).
	if has_door:
		_seg_box(start, dir, door_a, door_b, 2.2, height, mat_key)
	# Topo quebrado: pedaço de parede torto no alto de um trecho.
	_seg_box(start, dir, length * 0.08, length * 0.22, height, height + 0.55, mat_key)
	# Peças GLB: topos quebrados (35% e 70% do comprimento; nunca na
	# faixa 8-22% do pedaço torto) e molduras nas janelas (24% e 76%).
	var along_x := absf(dir.x) > 0.5
	var top_rot := 0.0 if along_x else PI / 2.0
	for f in [0.35, 0.70]:
		var frac: float = f
		var tpos: Vector3 = start + dir * (frac * length) + Vector3(0, height, 0)
		var tt := Transform3D(Basis(Vector3.UP, top_rot), tpos)
		match mat_key:
			"brick":
				# Alterna as variantes a/c por parede (determinístico).
				if int(absf(start.x * 7.0 + start.z * 13.0)) % 2 == 0:
					_tops_a.append(tt)
				else:
					_tops_c.append(tt)
			"brick_dark":
				_tops_b.append(tt)
			"concrete":
				_tops_concrete.append(tt)
	var outward := Vector3.ZERO
	var frame_rot := 0.0
	match side:
		"north":
			outward = Vector3(0, 0, -1)
			frame_rot = 0.0
		"south":
			outward = Vector3(0, 0, 1)
			frame_rot = PI
		"west":
			outward = Vector3(-1, 0, 0)
			frame_rot = PI / 2.0
		"east":
			outward = Vector3(1, 0, 0)
			frame_rot = -PI / 2.0
	for f in [0.24, 0.76]:
		var frac2: float = f
		# Moldura no plano da face externa (centro da parede ± 0,2 m),
		# y = 0,9 (nível do peitoril), centrada na janela.
		var fpos: Vector3 = start + dir * (frac2 * length) + outward * 0.2 + Vector3(0, 0.9, 0)
		_frames.append(Transform3D(Basis(Vector3.UP, frame_rot), fpos))

func _subtract_intervals(base: Vector2, cuts: Array) -> Array:
	var result: Array[Vector2] = [base]
	for cut in cuts:
		if cut.x < 0.0 and cut.y < 0.0:
			continue
		var next: Array[Vector2] = []
		for seg in result:
			if cut.y <= seg.x or cut.x >= seg.y:
				next.append(seg)
			else:
				if cut.x > seg.x:
					next.append(Vector2(seg.x, cut.x))
				if cut.y < seg.y:
					next.append(Vector2(cut.y, seg.y))
		result = next
	return result

## Trecho de parede ao longo de `dir`, de `a` até `b`, de y0 até y1.
## O material é clonado com uv1_scale do tamanho do trecho, para o
## tijolo/concreto não ficar esticado.
func _seg_box(start: Vector3, dir: Vector3, a: float, b: float, y0: float, y1: float, mat_key: String) -> void:
	if b - a < 0.05 or y1 - y0 < 0.05:
		return
	var mid := (a + b) / 2.0
	var center := start + dir * mid + Vector3(0, (y0 + y1) / 2.0, 0)
	var size: Vector3
	if absf(dir.x) > 0.5:
		size = Vector3(b - a, y1 - y0, WALL_THICK)
	else:
		size = Vector3(WALL_THICK, y1 - y0, b - a)
	_box(self, size, center, _wall_mat(mat_key, b - a, y1 - y0))

## Instancia as peças GLB do cenário via MultiMesh (~9 draw calls).
func _build_scenery_pieces() -> void:
	_multimesh(_glb_mesh("res://models/scenery/wall_top_broken_a.glb"), _tops_a, _mats["brick"])
	_multimesh(_glb_mesh("res://models/scenery/wall_top_broken_c.glb"), _tops_c, _mats["brick"])
	_multimesh(_glb_mesh("res://models/scenery/wall_top_broken_b.glb"), _tops_b, _mats["brick_dark"])
	_multimesh(_glb_mesh("res://models/scenery/wall_top_broken_a.glb"), _tops_concrete, _mats["concrete"])
	_multimesh(_glb_mesh("res://models/scenery/window_frame.glb"), _frames, _mats["concrete"])
	_multimesh(_glb_mesh("res://models/scenery/rubble_pile.glb"), _piles, _mats["rubble"])
	_multimesh(_glb_mesh("res://models/scenery/collapsed_wall.glb"), _collapsed, _mats["brick"])

# ---------------------------------------------------------------- carros

func _build_cars() -> void:
	_car_glb(Vector3(-6, 0, 0.5), 0.2, "res://models/vehicles/sedan_teal.glb",
		Vector3(4.56, 1.7, 1.91), "res://textures/vehicles/sedan_teal_orm.png", "Car_sedan_teal")
	_car_glb(Vector3(10, 0, 2.5), -0.15, "res://models/vehicles/hatch_red.glb",
		Vector3(4.06, 1.7, 1.91), "res://textures/vehicles/hatch_red_orm.png", "Car_hatch_red")
	_car_glb(Vector3(2, 0, -24), 1.57, "res://models/vehicles/pickup_blue.glb",
		Vector3(4.76, 1.7, 1.91), "res://textures/vehicles/pickup_blue_orm.png", "Car_pickup_blue")
	_car_glb(Vector3(-20, 0, 6), 0.6, "res://models/vehicles/sedan_crashed_beige.glb",
		Vector3(4.56, 1.7, 1.91), "res://textures/vehicles/sedan_crashed_beige_orm.png", "Car_sedan_crashed")

## Carro abandonado (GLB): 1 mesh, 1 material, 1 draw call.
## A colisão é uma caixa do tamanho REAL do carro (a caixa antiga de
## 4,4 m não servia: a picape tem 4,76 m e o hatch 4,06 m).
## O GLB já traz albedo+normal+metallicRoughness embutidos; o ORM
## externo só acrescenta o canal R (AO assado).
func _car_glb(pos: Vector3, rot_y: float, glb_path: String, col_size: Vector3, orm_path: String, node_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	body.rotation.y = rot_y
	add_child(body)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = col_size
	shape.shape = box_shape
	shape.position = Vector3(0, col_size.y / 2.0, 0)
	body.add_child(shape)
	var inst: Node = (load(glb_path) as PackedScene).instantiate()
	body.add_child(inst)
	var mi := _find_mesh_instance(inst)
	if mi != null:
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat != null:
			mat.orm_texture = load(orm_path) as Texture2D

# ---------------------------------------------------------------- vegetação e postes

func _build_dead_trees() -> void:
	_dead_tree(Vector3(-14, 0, -8), 4.2, 0.12)
	_dead_tree(Vector3(14, 0, 10), 3.6, -0.08)
	_dead_tree(Vector3(-34, 0, 8), 4.8, 0.2)
	_dead_tree(Vector3(8, 0, 28), 3.2, -0.15)
	_dead_tree(Vector3(34, 0, -10), 4.4, 0.1)
	_dead_tree(Vector3(-8, 0, 34), 3.8, -0.2)

## Árvore morta: tronco inclinado + galhos secos, sem folhas.
func _dead_tree(pos: Vector3, height: float, tilt: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	add_child(body)
	var shape := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = 0.3
	cyl_shape.height = height
	shape.shape = cyl_shape
	shape.position = Vector3(0, height / 2.0, 0)
	body.add_child(shape)
	_visual_cyl(body, 0.22, height, Vector3(0, height / 2.0, 0), _mats["trunk"], Vector3(0, 0, tilt))
	_visual_cyl(body, 0.09, 1.8, Vector3(0.5, height - 0.4, 0.2), _mats["wood_dead"], Vector3(0, 0, 0.9))
	_visual_cyl(body, 0.08, 1.5, Vector3(-0.45, height - 0.8, -0.1), _mats["wood_dead"], Vector3(0.2, 0, -0.8))
	_visual_cyl(body, 0.07, 1.2, Vector3(0.1, height - 0.2, 0.5), _mats["wood_dead"], Vector3(0.8, 0, 0.3))

func _build_fallen_poles() -> void:
	_fallen_pole(Vector3(-16, 0, 4.5), 1.3)
	_fallen_pole(Vector3(18, 0, -4), 0.4)
	_fallen_pole(Vector3(6, 0, 28), 2.2)

## Poste caído: tronco deitado no chão + travessa.
## DIAGNÓSTICO (vídeo 45 s do Gabriel, ~35 s: o jogador termina EM CIMA
## do poste, na travessa): a caixa antiga era 7,0x0,5x0,5 com o topo a
## 0,43 m — só 0,05 m acima do centro da meia-esfera inferior da
## cápsula do jogador (0,38 m). No teste headless a aproximação
## perpendicular PARA na borda (lado -0,63 m) e a oblíqua contorna a
## ponta; mas no celular, com joystick analógico e FPS variável, o
## jogador subia por cima. CORREÇÃO: a colisão continua com a pegada
## exata do poste (7,0 x 0,5 m no chão) mas o topo sobe para 1,0 m —
## a parte cilíndrica da cápsula encontra uma face vertical e o jogador
## é bloqueado de verdade, contornando o poste pelas pontas (que seguem
## abertas). A travessa, que só tinha visual (o jogador atravessava a
## tábua), ganhou a sua própria caixa (0,3 x 1,0 x 2,2 m) no lugar dela.
func _fallen_pole(pos: Vector3, rot_y: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.18, 0)
	body.rotation.y = rot_y
	add_child(body)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(7.0, POLE_COLLISION_HEIGHT, 0.5)
	shape.shape = box_shape
	shape.position = Vector3(0, POLE_COLLISION_HEIGHT / 2.0 - 0.18, 0)
	body.add_child(shape)
	var cross := CollisionShape3D.new()
	var cross_shape := BoxShape3D.new()
	cross_shape.size = Vector3(0.3, POLE_COLLISION_HEIGHT, 2.2)
	cross.shape = cross_shape
	cross.position = Vector3(2.6, POLE_COLLISION_HEIGHT / 2.0 - 0.18, 0)
	body.add_child(cross)
	_visual_cyl(body, 0.16, 7.0, Vector3(0, 0, 0), _mats["wood_dead"], Vector3(0, 0, PI / 2))
	_visual_box(body, Vector3(0.25, 0.25, 2.2), Vector3(2.6, 0.1, 0), _mats["wood_dead"])

# ---------------------------------------------------------------- cercas e entulho

func _build_fences() -> void:
	_fence_run(Vector3(-38, 0, 12), Vector3(1, 0, 0), 8.0)
	_fence_run(Vector3(-12, 0, 20), Vector3(0, 0, 1), 10.0)
	_fence_run(Vector3(10, 0, -34), Vector3(1, 0, 0), 10.0)

## Cerca quebrada: postes + 2 ripas, com trechos faltando.
func _fence_run(start: Vector3, dir: Vector3, length: float) -> void:
	var segments := int(length / 2.0)
	for i in segments:
		var p := start + dir * (i * 2.0)
		_box(self, Vector3(0.14, 1.15, 0.14), p + Vector3(0, 0.57, 0), _mats["wood_dead"])
		# Trecho 2 de cada 3 está quebrado (sem ripas).
		if i % 3 == 2:
			continue
		var mid := p + dir * 1.0
		var size: Vector3
		if absf(dir.x) > 0.5:
			size = Vector3(2.0, 0.09, 0.06)
		else:
			size = Vector3(0.06, 0.09, 2.0)
		_box(self, size, mid + Vector3(0, 0.95, 0), _mats["wood_dead"])
		_box(self, size, mid + Vector3(0, 0.45, 0), _mats["wood_dead"])

func _build_rubble() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var spots: Array[Vector3] = [
		Vector3(-4, 0, 12), Vector3(16, 0, -8), Vector3(-30, 0, -2),
		Vector3(6, 0, -14), Vector3(30, 0, 6), Vector3(-16, 0, 28),
		Vector3(12, 0, 34), Vector3(-36, 0, -28), Vector3(36, 0, 24),
		Vector3(0, 0, -36),
	]
	for spot in spots:
		# 1 pilha GLB por ponto (antes: 3 caixas cinza), com caixa de
		# colisão baixa para manter o bloqueio do jogador.
		var s := rng.randf_range(0.8, 1.3)
		var rot := rng.randf_range(0, TAU)
		var pos := spot + Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.5, 0.5))
		_piles.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), pos))
		_collision_box(self, Vector3(1.0 * s, 0.4, 1.0 * s), pos + Vector3(0, 0.2, 0), rot)

# ---------------------------------------------------------------- props de chão (1.0.3)

## Zonas de exclusão dos props (tudo em metros, x/z — medido no mapa):
## ruas, ruínas (+1,5 m), carros, árvores, postes, entulho, cercas,
## spawns e o limite do mapa. Ver README em
## ~/workspace/zumbi-assets-staging/ground-props/README.md.
const _GROUND_RUINS := [
	Vector4(-33.5, -20.0, -18.5, -8.0),   # R1 (-26,-14)
	Vector4(17.5, -31.5, 30.5, -20.5),   # R2 (24,-26)
	Vector4(-31.0, 12.5, -17.0, 23.5),   # R3 (-24,18)
	Vector4(20.0, 9.5, 32.0, 22.5),     # R4 (26,16)
	Vector4(-13.5, -37.0, -2.5, -27.0),  # R5 (-8,-32)
]
const _GROUND_CARS := [
	[Vector2(-6, 0.5), 3.0], [Vector2(10, 2.5), 3.0],
	[Vector2(2, -24), 3.0], [Vector2(-20, 6), 3.0],
]
const _GROUND_TREES := [
	[Vector2(-14, -8), 1.5], [Vector2(14, 10), 1.5], [Vector2(-34, 8), 1.5],
	[Vector2(8, 28), 1.5], [Vector2(34, -10), 1.5], [Vector2(-8, 34), 1.5],
]
const _GROUND_POLES := [
	[Vector2(-16, 4.5), 4.0], [Vector2(18, -4), 4.0], [Vector2(6, 28), 4.0],
]
const _GROUND_RUBBLE := [
	[Vector2(-4, 12), 2.0], [Vector2(16, -8), 2.0], [Vector2(-30, -2), 2.0],
	[Vector2(6, -14), 2.0], [Vector2(30, 6), 2.0], [Vector2(-16, 28), 2.0],
	[Vector2(12, 34), 2.0], [Vector2(-36, -28), 2.0], [Vector2(36, 24), 2.0],
	[Vector2(0, -36), 2.0],
]
const _GROUND_SPAWNS := [
	[Vector2(-33, -30), 4.0], [Vector2(33, -30), 4.0], [Vector2(-33, 30), 4.0],
	[Vector2(33, 30), 4.0], [Vector2(0, -34), 4.0], [Vector2(0, 34), 4.0],
	[Vector2(0, 0), 5.0],
]
## Cercas: [início, direção, comprimento] — raio 1,5 m ao longo do trecho.
const _GROUND_FENCES := [
	[Vector2(-38, 12), Vector2(1, 0), 8.0],
	[Vector2(-12, 20), Vector2(0, 1), 10.0],
	[Vector2(10, -34), Vector2(1, 0), 10.0],
]
## Manchas de mato morto: metade do capim cresce perto delas.
const _GROUND_GRASS_PATCHES := [Vector2(-32, 8), Vector2(14, 30), Vector2(34, -28)]

## true se o ponto é livre para um item coletável: fora de ruínas,
## carros, árvores, postes, entulho, cercas, spawns de zumbi e do
## limite do mapa, e a 1,5 m de qualquer sucata/pneu com colisão.
## DIFERENTE de _prop_blocked: as RUAS são permitidas — a rua é
## transitável e o item fica bem visível sobre o asfalto.
func is_free_for_item(p: Vector2) -> bool:
	if absf(p.x) > 38.0 or absf(p.y) > 38.0:
		return false
	for r in _GROUND_RUINS:
		if p.x >= r.x and p.x <= r.z and p.y >= r.y and p.y <= r.w:
			return false
	for zone in _GROUND_CARS + _GROUND_TREES + _GROUND_POLES + _GROUND_RUBBLE + _GROUND_SPAWNS:
		if p.distance_to(zone[0]) < zone[1]:
			return false
	for f in _GROUND_FENCES:
		var a: Vector2 = f[0]
		var b: Vector2 = f[0] + f[1] * f[2]
		if _point_segment_dist(p, a, b) < 1.5:
			return false
	for t in _scraps:
		if Vector2(t.origin.x, t.origin.z).distance_to(p) < 1.5:
			return false
	for t in _tires:
		if Vector2(t.origin.x, t.origin.z).distance_to(p) < 1.5:
			return false
	return true

## true se o ponto cai numa zona de exclusão (rua, ruína, carro,
## árvore, poste, entulho, cerca, spawn) ou fora do limite ±38 m.
func _prop_blocked(p: Vector2) -> bool:
	if absf(p.x) > 38.0 or absf(p.y) > 38.0:
		return true
	if absf(p.y) < 5.5 or absf(p.x) < 5.5:
		return true
	if absf(p.y + 24.0) < 4.0 or absf(p.x - 24.0) < 4.0:
		return true
	for r in _GROUND_RUINS:
		if p.x >= r.x and p.x <= r.z and p.y >= r.y and p.y <= r.w:
			return true
	for zone in _GROUND_CARS + _GROUND_TREES + _GROUND_POLES + _GROUND_RUBBLE + _GROUND_SPAWNS:
		if p.distance_to(zone[0]) < zone[1]:
			return true
	for f in _GROUND_FENCES:
		var a: Vector2 = f[0]
		var b: Vector2 = f[0] + f[1] * f[2]
		if _point_segment_dist(p, a, b) < 1.5:
			return true
	return false

func _point_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)

## Tenta achar um ponto livre para um prop. near_bias: probabilidade
## de sortear perto de um dos patches (capim); 0 = campo aberto.
## Devolve Vector2.INF se não achar em 300 tentativas.
func _try_place_prop(rng: RandomNumberGenerator, placed_same: Array[Vector2],
		placed_collision: Array[Vector2], min_dist: float, is_collision: bool,
		near_patches: Array, near_bias: float) -> Vector2:
	for _attempt in 300:
		var p := Vector2.ZERO
		if not near_patches.is_empty() and rng.randf() < near_bias:
			var c: Vector2 = near_patches[rng.randi_range(0, near_patches.size() - 1)]
			var a := rng.randf_range(0, TAU)
			var r := rng.randf_range(0, 6.0)
			p = c + Vector2(cos(a), sin(a)) * r
		else:
			p = Vector2(rng.randf_range(-38, 38), rng.randf_range(-38, 38))
		if _prop_blocked(p):
			continue
		var ok := true
		for q in placed_same:
			if p.distance_to(q) < min_dist:
				ok = false
				break
		if not ok:
			continue
		if is_collision:
			# Sucata e pneus não podem formar parede: 4 m entre si.
			for q in placed_collision:
				if p.distance_to(q) < 4.0:
					ok = false
					break
			if not ok:
				continue
		return p
	return Vector2.INF

## Preenche o chão vazio do meio do mapa: 90 instâncias (24 arbustos +
## 48 tufos de capim + 10 sucatas + 8 pilhas de pneus) via MultiMesh
## (+4 draw calls). Seed fixa 2026: o mapa é igual em toda run.
## Colisão baixa só na sucata e no pneu (o jogador contorna, não sobe
## por cima — mesma lição do poste caído); arbusto e capim o jogador
## atravessa.
func _build_ground_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var placed_grass: Array[Vector2] = []
	var placed_bush: Array[Vector2] = []
	var placed_scrap: Array[Vector2] = []
	var placed_tire: Array[Vector2] = []
	var placed_collision: Array[Vector2] = []
	# Capim: 48 (metade perto das manchas de mato morto).
	for _i in 48:
		var p := _try_place_prop(rng, placed_grass, placed_collision, 3.0, false, _GROUND_GRASS_PATCHES, 0.5)
		if p == Vector2.INF:
			continue
		placed_grass.append(p)
		var s := rng.randf_range(0.8, 1.3)
		var rot := rng.randf_range(0, TAU)
		_grass.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
	# Arbusto seco: 24.
	for _i in 24:
		var p := _try_place_prop(rng, placed_bush, placed_collision, 5.0, false, [], 0.0)
		if p == Vector2.INF:
			continue
		placed_bush.append(p)
		var s := rng.randf_range(0.8, 1.3)
		var rot := rng.randf_range(0, TAU)
		_bushes.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
	# Sucata: 10, com colisão baixa 1,0x0,4x1,0 m. 8 m entre sucatas,
	# 4 m de qualquer outro prop com colisão.
	for _i in 10:
		var p := _try_place_prop(rng, placed_scrap, placed_collision, 8.0, true, [], 0.0)
		if p == Vector2.INF:
			continue
		placed_scrap.append(p)
		placed_collision.append(p)
		var s := rng.randf_range(0.9, 1.2)
		var rot := rng.randf_range(0, TAU)
		_scraps.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
		_collision_box(self, Vector3(1.0, 0.4, 1.0), Vector3(p.x, 0.2, p.y), rot)
	# Pneus: 8, com colisão baixa 1,5x0,5x1,0 m. 8 m entre pneus,
	# 4 m de qualquer outro prop com colisão.
	for _i in 8:
		var p := _try_place_prop(rng, placed_tire, placed_collision, 8.0, true, [], 0.0)
		if p == Vector2.INF:
			continue
		placed_tire.append(p)
		placed_collision.append(p)
		var s := rng.randf_range(0.9, 1.1)
		var rot := rng.randf_range(0, TAU)
		_tires.append(Transform3D(Basis(Vector3.UP, rot).scaled(Vector3(s, s, s)), Vector3(p.x, 0, p.y)))
		_collision_box(self, Vector3(1.5, 0.5, 1.0), Vector3(p.x, 0.25, p.y), rot)
	print("GROUND_PROPS capim=%d arbusto=%d sucata=%d pneus=%d colisoes=%d" % [
		_grass.size(), _bushes.size(), _scraps.size(), _tires.size(), placed_collision.size()])
	_multimesh(_glb_mesh("res://models/scenery/grass_tuft.glb"), _grass, _mats["dry_straw"])
	_multimesh(_glb_mesh("res://models/scenery/dry_bush.glb"), _bushes, _mats["dry_straw"])
	_multimesh(_glb_mesh("res://models/scenery/scrap_pile.glb"), _scraps, _mats["rust"])
	_multimesh(_glb_mesh("res://models/scenery/tire_stack.glb"), _tires, _mats["rubber"])
