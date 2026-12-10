extends SceneTree

## Teste headless da Fase 1. Roda com:
##   godot --headless --fixed-fps 60 --path . -s tools/test_fase1.gd
## Cada item imprime PASS/FAIL com números. Sai com código 0 se tudo passar.

var _results: Array = []
var _phase := 0
var _frames := 0
var _game: Node = null
var _player: Player = null
var _hud: Hud = null
var _start_pos := Vector3.ZERO
var _start_dist := 0.0
var _zombie: Zombie = null
var _pole_side := Vector3(0.9636, 0, 0.2675)
var _max_pole_y := 0.0

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/game.tscn")
	if packed == null:
		_check("cena carrega sem erros", false, "PackedScene nulo")
		_finish()
		return
	_game = packed.instantiate()
	root.add_child(_game)
	_player = _game.get_node("Player")
	_hud = _game.get_node("HUD")

func _check(name: String, ok: bool, detail: String = "") -> void:
	_results.append([name, ok, detail])
	print(("PASS" if ok else "FAIL") + " | " + name + (" | " + detail if detail != "" else ""))

func _finish() -> void:
	var passed := 0
	for r in _results:
		if r[1]:
			passed += 1
	print("TESTS: %d/%d PASS" % [passed, _results.size()])
	quit(0 if passed == _results.size() else 1)

func _process(_delta: float) -> bool:
	_frames += 1
	match _phase:
		0:
			if _frames >= 5:
				_check("cena carrega sem erros", _game != null and _player != null and _hud != null,
					"player=%s hud=%s" % [str(_player != null), str(_hud != null)])
				var spawn_count: int = _game.zombies.size()
				_check("6 zumbis spawnados", spawn_count == 6, "spawnados=%d" % spawn_count)
				_check("HUD contador = 6", _hud.zombie_label.text == "Zumbis: 6",
					"texto='%s'" % _hud.zombie_label.text)
				_phase = 1
				_frames = 0
				_start_pos = _player.global_position
				Input.action_press("move_up")
		1:
			if _frames >= 30:
				Input.action_release("move_up")
				var moved := _player.global_position.distance_to(_start_pos)
				_check("jogador move com input simulado", moved > 1.5,
					"deslocamento=%.2f m em 0.5 s (esperado ~2.5 m)" % moved)
				_phase = 2
				_frames = 0
		2:
			if _frames >= 30:
				var cam: Camera3D = _game.get_node("CameraRig/Camera3D")
				var want: Vector3 = _player.global_position + Vector3(4.8, 6.4, 4.8)
				var err := cam.global_position.distance_to(want)
				_check("câmera segue o jogador", err < 2.0,
					"erro=%.2f m (cam=%s alvo=%s)" % [err, str(cam.global_position), str(want)])
				var rig: Node3D = _game.get_node("CameraRig")
				var cam_dist: float = (rig.get("offset") as Vector3).length()
				_check("câmera próxima (jogador ~2,5x maior na tela)", cam_dist > 8.0 and cam_dist < 11.0,
					"distância=%.2f m (antes 23,3 m)" % cam_dist)
				var env: Environment = _game.get_node("WorldEnvironment").environment
				_check("névoa leve (densidade reduzida)", env.fog_density <= 0.004,
					"fog_density=%.4f (antes 0,008)" % env.fog_density)
				var clear := RenderingServer.get_default_clear_color()
				_check("cor de fundo é preta (sem quadro marrom na transição)",
					clear.r < 0.01 and clear.g < 0.01 and clear.b < 0.01,
					"clear_color=%s (antes marrom 0,23/0,18/0,15)" % str(clear))
				_check("4 carros são GLBs com colisão do tamanho real", _check_cars(),
					"sedãs 4,56 m, hatch 4,06 m, picape 4,76 m (antes: caixa 4,4 m p/ todos)")
				_check("paredes/chão usam material PBR texturizado", _check_textured_walls(),
					"albedo+normal+ORM Poly Haven, uv1_scale por trecho (antes: cor chapada)")
				_phase = 3
				_frames = 0
				_zombie = _game.zombies[0]
				_zombie.global_position = _player.global_position + Vector3(10, 0, 0)
				_zombie.velocity = Vector3.ZERO
				_start_dist = _zombie.global_position.distance_to(_player.global_position)
		3:
			if _frames >= 60:
				var dist := _zombie.global_position.distance_to(_player.global_position)
				_check("zumbi se aproxima do jogador", dist < _start_dist - 1.0,
					"dist %.2f -> %.2f m em 1.0 s (esperado ~2.2 m)" % [_start_dist, dist])
				_phase = 4
				_frames = 0
				_player.global_position = Vector3(38, 0, 0)
				_player.velocity = Vector3.ZERO
				Input.action_press("move_right")
		4:
			if _frames >= 60:
				Input.action_release("move_right")
				var x := _player.global_position.x
				_check("colisão impede atravessar parede", x < 39.9,
					"player.x=%.2f (muro em x=40.0, sem colisão iria a ~41.5)" % x)
				_phase = 5
				_frames = 0
		5:
			# Poste caído 1: centro (-16,0,4.5), rot 1.3. Empurra
			# perpendicular a ele por 1,5 s: tem que parar na borda
			# (lado -0,63 m) e NUNCA subir (max_y ~ 0, poste = 0,43 m).
			if _frames == 1:
				_player.global_position = Vector3(-16, 0, 4.5) - _pole_side * 3.0
				_player.velocity = Vector3.ZERO
				Input.action_press("move_right", 0.49)
				Input.action_press("move_down", 0.87)
				_max_pole_y = _player.global_position.y
			_max_pole_y = maxf(_max_pole_y, _player.global_position.y)
			if _frames >= 90:
				Input.action_release("move_right")
				Input.action_release("move_down")
				var side: float = (_player.global_position - Vector3(-16, 0, 4.5)).dot(_pole_side)
				_check("poste caído bloqueia o jogador (não atravessa nem sobe)",
					side < -0.5 and _max_pole_y < 0.1,
					"lado=%.2f (borda -0,63; >0 = cruzou) max_y=%.3f (topo do poste 0,43)" % [side, _max_pole_y])
				_phase = 6
				_frames = 0
		6:
			if _frames >= 3:
				var hp_before: int = _player.health
				_player.take_damage(10)
				_check("HUD atualiza vida ao receber dano", int(_hud.health_bar.value) == hp_before - 10,
					"vida %d -> %d, barra=%d" % [hp_before, _player.health, int(_hud.health_bar.value)])
				_phase = 7
				_frames = 0
		7:
			if _frames >= 3:
				_player.take_damage(999)
				_check("morte mostra tela de reinício", _hud.death_screen.visible,
					"death_screen.visible=%s" % str(_hud.death_screen.visible))
				_finish()
				return true
	return false

## Os 4 carros: StaticBody3D com o nome certo, colisão em caixa do
## tamanho real e mesh visual do GLB (não BoxMesh), com AABB do
## comprimento certo e ORM atribuído ao material.
func _check_cars() -> bool:
	var want := {
		"Car_sedan_teal": [Vector3(4.56, 1.7, 1.91), 4.56],
		"Car_hatch_red": [Vector3(4.06, 1.7, 1.91), 4.06],
		"Car_pickup_blue": [Vector3(4.76, 1.7, 1.91), 4.76],
		"Car_sedan_crashed": [Vector3(4.56, 1.7, 1.91), 4.56],
	}
	var map: Node = _game.get_node("Map")
	for car_name in want.keys():
		var body := map.get_node_or_null(car_name) as StaticBody3D
		if body == null:
			print("CAR FAIL %s: nó ausente" % car_name)
			return false
		var exp_size: Vector3 = want[car_name][0]
		var exp_len: float = want[car_name][1]
		var shape := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			print("CAR FAIL %s: sem CollisionShape3D de caixa" % car_name)
			return false
		if (shape.shape as BoxShape3D).size.distance_to(exp_size) > 0.01:
			print("CAR FAIL %s: colisão=%s esperado=%s" % [car_name, str((shape.shape as BoxShape3D).size), str(exp_size)])
			return false
		var mi := _find_mesh(body)
		if mi == null or mi.mesh is BoxMesh:
			print("CAR FAIL %s: sem mesh de GLB (é caixa ou ausente)" % car_name)
			return false
		if absf(mi.mesh.get_aabb().size.x - exp_len) > 0.15:
			print("CAR FAIL %s: AABB.x=%.2f esperado=%.2f" % [car_name, mi.mesh.get_aabb().size.x, exp_len])
			return false
		var mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if mat == null or mat.orm_texture == null:
			print("CAR FAIL %s: material sem ORM (AO assado não atribuído)" % car_name)
			return false
	return true

func _find_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _find_mesh(c)
		if r != null:
			return r
	return null

## Varre o mapa: trechos de parede/chão precisam ter material PBR com
## textura (albedo+normal+ORM) e uv1_scale ajustado por trecho (> 1).
func _check_textured_walls() -> bool:
	var map: Node = _game.get_node("Map")
	var textured := 0
	var scaled := 0
	var stack: Array[Node] = [map]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mat := mi.material_override as StandardMaterial3D
			if mat != null and mat.albedo_texture != null and mat.normal_texture != null and mat.orm_texture != null:
				textured += 1
				if mat.uv1_scale.x > 1.0 or mat.uv1_scale.y > 1.0:
					scaled += 1
	print("WALLS texturizados=%d com_uv_por_trecho=%d" % [textured, scaled])
	return textured >= 50 and scaled >= 50
