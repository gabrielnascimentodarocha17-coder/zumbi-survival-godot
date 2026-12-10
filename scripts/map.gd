extends Node3D

## Mapa pós-apocalíptico ~80x80 m, construído proceduralmente.
## Tudo com StaticBody3D + colisão: jogador e zumbis não atravessam
## paredes/carros nem saem do mapa. Materiais com cores variadas.

const MAP_HALF := 40.0
const WALL_THICK := 0.4

var _mats := {}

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

func _mat(color: Color, roughness: float = 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	return m

func _make_materials() -> void:
	_mats["ground"] = _mat(Color(0.23, 0.24, 0.19))
	_mats["road"] = _mat(Color(0.13, 0.13, 0.13))
	_mats["road_patch"] = _mat(Color(0.19, 0.18, 0.16))
	_mats["grass_dead"] = _mat(Color(0.42, 0.38, 0.22))
	_mats["dirt"] = _mat(Color(0.32, 0.26, 0.19))
	_mats["concrete"] = _mat(Color(0.48, 0.46, 0.42))
	_mats["concrete_dark"] = _mat(Color(0.33, 0.31, 0.29))
	_mats["brick"] = _mat(Color(0.55, 0.32, 0.23))
	_mats["brick_dark"] = _mat(Color(0.42, 0.26, 0.2))
	_mats["rust"] = _mat(Color(0.45, 0.24, 0.11), 0.95)
	_mats["metal"] = _mat(Color(0.35, 0.36, 0.38), 0.6)
	_mats["glass_dark"] = _mat(Color(0.07, 0.09, 0.11), 0.25)
	_mats["wood_dead"] = _mat(Color(0.36, 0.29, 0.2))
	_mats["trunk"] = _mat(Color(0.28, 0.22, 0.16))
	_mats["car_teal"] = _mat(Color(0.14, 0.42, 0.46), 0.55)
	_mats["car_red"] = _mat(Color(0.5, 0.18, 0.12), 0.6)
	_mats["car_beige"] = _mat(Color(0.58, 0.52, 0.42), 0.6)
	_mats["car_blue"] = _mat(Color(0.18, 0.28, 0.52), 0.55)
	_mats["tire"] = _mat(Color(0.08, 0.08, 0.08), 1.0)
	_mats["rubble"] = _mat(Color(0.4, 0.38, 0.35))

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

# ---------------------------------------------------------------- chão

func _build_ground() -> void:
	_box(self, Vector3(80, 0.5, 80), Vector3(0, -0.25, 0), _mats["ground"])
	# Ruas de asfalto quebrado (visuais, levemente acima do chão).
	_visual_box(self, Vector3(80, 0.04, 9), Vector3(0, 0.02, 0), _mats["road"])
	_visual_box(self, Vector3(9, 0.04, 80), Vector3(0, 0.02, 0), _mats["road"])
	_visual_box(self, Vector3(80, 0.04, 6), Vector3(0, 0.02, -24), _mats["road"])
	_visual_box(self, Vector3(6, 0.04, 80), Vector3(24, 0.02, 0), _mats["road"])
	# Remendos e rachaduras do asfalto.
	_visual_box(self, Vector3(6, 0.05, 3), Vector3(-14, 0.03, 2), _mats["road_patch"])
	_visual_box(self, Vector3(3, 0.05, 5), Vector3(8, 0.03, -2), _mats["road_patch"])
	_visual_box(self, Vector3(4, 0.05, 2.5), Vector3(24, 0.03, 14), _mats["road_patch"])
	_visual_box(self, Vector3(5, 0.05, 2), Vector3(-4, 0.03, -24), _mats["road_patch"])
	# Manchas de mato morto e terra.
	_visual_box(self, Vector3(10, 0.05, 8), Vector3(-32, 0.03, 8), _mats["grass_dead"])
	_visual_box(self, Vector3(8, 0.05, 10), Vector3(14, 0.03, 30), _mats["grass_dead"])
	_visual_box(self, Vector3(12, 0.05, 7), Vector3(34, 0.03, -28), _mats["grass_dead"])
	_visual_box(self, Vector3(9, 0.05, 9), Vector3(-14, 0.03, -34), _mats["dirt"])
	_visual_box(self, Vector3(7, 0.05, 7), Vector3(32, 0.03, 32), _mats["dirt"])

func _build_boundary() -> void:
	var h := 3.0
	_box(self, Vector3(81, h, 1), Vector3(0, h / 2, -40.5), _mats["concrete_dark"])
	_box(self, Vector3(81, h, 1), Vector3(0, h / 2, 40.5), _mats["concrete_dark"])
	_box(self, Vector3(1, h, 81), Vector3(-40.5, h / 2, 0), _mats["concrete_dark"])
	_box(self, Vector3(1, h, 81), Vector3(40.5, h / 2, 0), _mats["concrete_dark"])
	# Destroços sobre o muro para não parecer parede lisa de arena.
	_box(self, Vector3(3, 0.7, 1.2), Vector3(-18, 3.3, -40.5), _mats["rubble"], 0.15)
	_box(self, Vector3(2.5, 0.6, 1.2), Vector3(22, 3.2, 40.5), _mats["rubble"], -0.2)
	_box(self, Vector3(2, 0.8, 1.2), Vector3(-40.5, 3.3, 12), _mats["rubble"], 0.0)

# ---------------------------------------------------------------- ruínas

func _build_ruins() -> void:
	_ruin(Vector3(-26, 0, -14), Vector2(12, 9), 4.5, _mats["brick"], "south")
	_ruin(Vector3(24, 0, -26), Vector2(10, 8), 5.5, _mats["concrete"], "west")
	_ruin(Vector3(-24, 0, 18), Vector2(11, 8), 3.8, _mats["brick_dark"], "north")
	_ruin(Vector3(26, 0, 16), Vector2(9, 10), 4.8, _mats["concrete"], "west")
	_ruin(Vector3(-8, 0, -32), Vector2(8, 7), 3.2, _mats["brick"], "north")

## Prédio em ruína: 4 paredes sem teto, alturas diferentes por parede,
## janelas vazias, porta, entulho dentro. door_side = parede com a porta.
func _ruin(center: Vector3, size: Vector2, h_base: float, mat: StandardMaterial3D, door_side: String) -> void:
	var w := size.x
	var d := size.y
	var hw := w / 2.0
	var hd := d / 2.0
	# Parede norte (z = cz - hd), direção +x
	_ruin_wall(center + Vector3(-hw, 0, -hd), Vector3(1, 0, 0), w, h_base * 0.9, mat, door_side == "north")
	# Parede sul (z = cz + hd), direção +x
	_ruin_wall(center + Vector3(-hw, 0, hd), Vector3(1, 0, 0), w, h_base, mat, door_side == "south")
	# Parede oeste (x = cx - hw), direção +z
	_ruin_wall(center + Vector3(-hw, 0, -hd), Vector3(0, 0, 1), d, h_base * 0.7, mat, door_side == "west")
	# Parede leste (x = cx + hw), direção +z
	_ruin_wall(center + Vector3(hw, 0, -hd), Vector3(0, 0, 1), d, h_base * 1.15, mat, door_side == "east")
	# Entulho dentro da ruína.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(abs(center.x * 31.0 + center.z * 17.0)) + 7
	for i in 4:
		var rx := rng.randf_range(-hw + 1.5, hw - 1.5)
		var rz := rng.randf_range(-hd + 1.5, hd - 1.5)
		var s := rng.randf_range(0.5, 1.4)
		_box(self, Vector3(s, rng.randf_range(0.3, 0.8), s * 0.8),
			center + Vector3(rx, 0.3, rz), _mats["rubble"], rng.randf_range(0, 1.5))
	# Viga caída dentro.
	_box(self, Vector3(3.2, 0.35, 0.35), center + Vector3(1, 0.4, 0.5), _mats["wood_dead"], 0.6)

## Parede com janelas vazias e (opcional) porta. Sem teto, topo quebrado.
func _ruin_wall(start: Vector3, dir: Vector3, length: float, height: float, mat: StandardMaterial3D, has_door: bool) -> void:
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
		_seg_box(start, dir, seg.x, seg.y, 0.0, height, mat)
	# Peitoril (0..0.9) e verga (2.1..topo) sob/acima de cada janela.
	for win in [win_a, win_b]:
		_seg_box(start, dir, win.x, win.y, 0.0, 0.9, mat)
		_seg_box(start, dir, win.x, win.y, 2.1, height, mat)
	# Verga acima da porta (2.2..topo).
	if has_door:
		_seg_box(start, dir, door_a, door_b, 2.2, height, mat)
	# Topo quebrado: pedaço de parede torto no alto de um trecho.
	_seg_box(start, dir, length * 0.08, length * 0.22, height, height + 0.55, mat)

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
func _seg_box(start: Vector3, dir: Vector3, a: float, b: float, y0: float, y1: float, mat: StandardMaterial3D) -> void:
	if b - a < 0.05 or y1 - y0 < 0.05:
		return
	var mid := (a + b) / 2.0
	var center := start + dir * mid + Vector3(0, (y0 + y1) / 2.0, 0)
	var size: Vector3
	if absf(dir.x) > 0.5:
		size = Vector3(b - a, y1 - y0, WALL_THICK)
	else:
		size = Vector3(WALL_THICK, y1 - y0, b - a)
	_box(self, size, center, mat)

# ---------------------------------------------------------------- carros

func _build_cars() -> void:
	_car(Vector3(-6, 0, 0.5), 0.2, _mats["car_teal"])
	_car(Vector3(10, 0, 2.5), -0.15, _mats["car_red"])
	_car(Vector3(2, 0, -24), 1.57, _mats["car_blue"])
	_car(Vector3(-20, 0, 6), 0.6, _mats["car_beige"])

## Carro abandonado: corpo, cabine, janelas, 4 rodas, ferrugem.
## Um único StaticBody3D envolve o carro todo (colisão simples e firme).
func _car(pos: Vector3, rot_y: float, body_mat: StandardMaterial3D) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = rot_y
	add_child(body)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(4.4, 1.7, 1.9)
	shape.shape = box_shape
	shape.position = Vector3(0, 0.85, 0)
	body.add_child(shape)
	# Corpo.
	_visual_box(body, Vector3(4.4, 0.75, 1.9), Vector3(0, 0.62, 0), body_mat)
	# Cabine.
	_visual_box(body, Vector3(2.3, 0.65, 1.7), Vector3(-0.2, 1.3, 0), body_mat)
	# Janelas laterais, para-brisa e vidro traseiro.
	_visual_box(body, Vector3(2.0, 0.45, 0.06), Vector3(-0.2, 1.32, 0.87), _mats["glass_dark"])
	_visual_box(body, Vector3(2.0, 0.45, 0.06), Vector3(-0.2, 1.32, -0.87), _mats["glass_dark"])
	_visual_box(body, Vector3(0.06, 0.45, 1.6), Vector3(0.98, 1.32, 0), _mats["glass_dark"])
	_visual_box(body, Vector3(0.06, 0.45, 1.6), Vector3(-1.38, 1.32, 0), _mats["glass_dark"])
	# Rodas.
	for wx in [-1.45, 1.45]:
		for wz in [-0.85, 0.85]:
			_visual_cyl(body, 0.36, 0.25, Vector3(wx, 0.36, wz), _mats["tire"], Vector3(PI / 2, 0, 0))
	# Manchas de ferrugem no capô e na lateral.
	_visual_box(body, Vector3(0.9, 0.06, 1.2), Vector3(1.5, 1.0, 0), _mats["rust"])
	_visual_box(body, Vector3(1.2, 0.3, 0.05), Vector3(0.3, 0.7, 0.97), _mats["rust"])
	_visual_box(body, Vector3(0.8, 0.25, 0.05), Vector3(-0.9, 0.65, -0.97), _mats["rust"])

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
func _fallen_pole(pos: Vector3, rot_y: float) -> void:
	var body := StaticBody3D.new()
	body.position = pos + Vector3(0, 0.18, 0)
	body.rotation.y = rot_y
	add_child(body)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(7.0, 0.5, 0.5)
	shape.shape = box_shape
	body.add_child(shape)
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
		for i in 3:
			var s := rng.randf_range(0.4, 1.1)
			_box(self, Vector3(s, rng.randf_range(0.25, 0.6), s * 0.7),
				spot + Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1)),
				_mats["rubble"], rng.randf_range(0, 1.5))
