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
var _z2: Zombie = null
var _z2_start_pos := Vector3.ZERO
var _z2_start_dist := 0.0
var _hp_before_attack := 0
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
				_check("jogador move com input simulado", moved > 1.0,
					"deslocamento=%.2f m em 0.5 s (esperado ~1.5 m a 3,0 m/s)" % moved)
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
				# --- Cheques novos da 1.0.3 (polimento) ---
				_check("personagens v4 no jogo (52 ossos, clips 2,0/1,067/1,133 s)", _check_player_glb(),
					"player.glb v4 com pernas corrigidas no Blender (antes v3: pernas cruzadas)")
				_check("braços corrigidos de verdade (Idle: mãos ±0,20 m ao lado; shamble: mãos para frente)", _check_arm_fix(),
					"mãos do jogador a 0,20 m do corpo e 0,05 m abaixo do quadril; zumbi com as mãos 0,2-0,4 m para frente (antes: braços abertos a ±0,46 m, T-pose)")
				_check("pernas não cruzam a linha média (Walk/Run/Shamble, 1.0.4)", _check_legs_fix(),
					"pés do lado certo em 100% dos frames amostrados (antes v3: cruzados em 100% dos frames)")
				_check("carros v2 (sedã 3.692 tris, picape 3.964 tris)", _check_cars_v2(),
					"rodas com sulco, caixa de roda, vidros com reflexo (antes v1: ~2.4k tris)")
				var map_node: Node = _game.get_node("Map")
				var n_grass: int = (map_node.get("_grass") as Array).size()
				var n_bush: int = (map_node.get("_bushes") as Array).size()
				var n_scrap: int = (map_node.get("_scraps") as Array).size()
				var n_tire: int = (map_node.get("_tires") as Array).size()
				_check("chão com 90 props (48 capim + 24 arbusto + 10 sucata + 8 pneus)",
					n_grass == 48 and n_bush == 24 and n_scrap == 10 and n_tire == 8,
					"capim=%d arbusto=%d sucata=%d pneus=%d (antes: chão vazio)" % [n_grass, n_bush, n_scrap, n_tire])
				_check("névoa do fundo do menu mais leve (fog 0,0012, sem tocar o jogo)",
					_check_menu_fog(),
					"menu fog_density=0,0012 (antes 0,0025, lado direito lavado); jogo segue 0,0025")
				var menu_src := FileAccess.get_file_as_string("res://scripts/menu.gd")
				_check("transição pré-carrega a cena (load_threaded + fallback sincrono)",
					menu_src.contains("load_threaded_request") and menu_src.contains("change_scene_to_packed") and menu_src.contains("_use_sync_fallback"),
					"menu mostra 'Carregando...' durante o load; fade 0,25 s (antes: preto ~2 s)")
				_phase = 3
				_frames = 0
				_zombie = _game.zombies[0]
				# 6 m: dentro do raio de detecção (8 m). A 10 m o zumbi
				# agora VAGA (não persegue) — ver fase 4.
				_zombie.global_position = _player.global_position + Vector3(6, 0, 0)
				_zombie.velocity = Vector3.ZERO
				_start_dist = _zombie.global_position.distance_to(_player.global_position)
		3:
			if _frames >= 60:
				var dist := _zombie.global_position.distance_to(_player.global_position)
				_check("zumbi se aproxima do jogador", dist < _start_dist - 1.0,
					"dist %.2f -> %.2f m em 1.0 s (esperado ~2.2 m)" % [_start_dist, dist])
				_phase = 4
				_frames = 0
				# Detecção: zumbi[1] a 20 m (fora do raio de 8 m) e
				# zumbi[0] afastado para não atacar durante o teste.
				_z2 = _game.zombies[1]
				_zombie.global_position = _player.global_position + Vector3(25, 0, 0)
				_zombie.velocity = Vector3.ZERO
				_z2.global_position = _player.global_position + Vector3(20, 0, 0)
				_z2.velocity = Vector3.ZERO
				_z2_start_pos = _z2.global_position
				_z2_start_dist = _z2.global_position.distance_to(_player.global_position)
		4:
			if _frames >= 90:
				var dist2 := _z2.global_position.distance_to(_player.global_position)
				var moved2 := _z2.global_position.distance_to(_z2_start_pos)
				_check("zumbi longe (>12 m) não persegue (vaga)",
					_z2.state == Zombie.State.WANDER and dist2 >= _z2_start_dist - 1.2,
					"estado=%d dist %.2f -> %.2f m (começou a %.2f m)" % [_z2.state, _z2_start_dist, dist2, _z2_start_dist])
				_check("zumbi neutro vaga (não fica parado feito estátua)",
					moved2 > 0.15 and _z2.current_anim_name().to_lower().contains("shamble"),
					"deslocou %.2f m em 1.5 s, anim='%s'" % [moved2, _z2.current_anim_name()])
				_phase = 5
				_frames = 0
				_z2.global_position = _player.global_position + Vector3(6, 0, 0)
				_z2.velocity = Vector3.ZERO
				_z2_start_dist = 6.0
		5:
			if _frames >= 30:
				var dist3 := _z2.global_position.distance_to(_player.global_position)
				_check("zumbi perto (<8 m) persegue",
					_z2.state == Zombie.State.CHASE and dist3 < _z2_start_dist - 0.5,
					"estado=%d dist %.2f -> %.2f m em 0.5 s" % [_z2.state, _z2_start_dist, dist3])
				_phase = 6
				_frames = 0
				_z2.global_position = _player.global_position + Vector3(1.2, 0, 0)
				_z2.velocity = Vector3.ZERO
				_hp_before_attack = _player.health
		6:
			if _frames >= 40:
				_check("ataque do zumbi é visível (clip Attack + dano no golpe)",
					_z2.current_anim_name().to_lower().contains("attack") and _player.health <= _hp_before_attack - 10,
					"anim='%s' vida %d -> %d (golpe aos ~0.45 s)" % [_z2.current_anim_name(), _hp_before_attack, _player.health])
				_phase = 7
				_frames = 0
				# Jogador foge para 13 m do zumbi (além dos 12 m de
				# histerese): o zumbi tem que desistir.
				_player.global_position = _z2.global_position + Vector3(13, 0, 0)
				_player.velocity = Vector3.ZERO
		7:
			if _frames >= 30:
				var dist4 := _z2.global_position.distance_to(_player.global_position)
				_check("zumbi desiste quando o jogador passa de 12 m (histerese)",
					_z2.state == Zombie.State.WANDER and dist4 > 12.0,
					"estado=%d dist=%.2f m (raio 8 m, desistência 12 m)" % [_z2.state, dist4])
				_phase = 8
				_frames = 0
		8:
			if _frames == 1:
				var a0: float = _game.zombies[0].anim_position()
				var a1: float = _game.zombies[1].anim_position()
				var s0: float = _game.zombies[0].anim_speed_scale()
				var s1: float = _game.zombies[1].anim_speed_scale()
				_check("zumbis dessincronizados (fase/velocidade diferentes)",
					absf(a0 - a1) > 0.05 or absf(s0 - s1) > 0.01,
					"anim_pos z0=%.2f z1=%.2f s, speed_scale z0=%.2f z1=%.2f" % [a0, a1, s0, s1])
				Input.action_press("move_up")
			if _frames == 30:
				Input.action_release("move_up")
				_check("jogador corre com clip Run e pé casado ao chão",
					_player.current_anim_name().to_lower().contains("run") and absf(_player.anim_speed_scale() - 2.26) < 0.4,
					"anim='%s' speed_scale=%.2f (esperado ~2.26 = 3,0/1,33; 4,24 passos/s)" % [_player.current_anim_name(), _player.anim_speed_scale()])
			if _frames >= 40:
				_check("jogador parado toca Idle (não congela no meio da pose)",
					_player.current_anim_name().to_lower().contains("idle"),
					"anim='%s'" % _player.current_anim_name())
				_phase = 9
				_frames = 0
				_player.global_position = Vector3(38, 0, 0)
				_player.velocity = Vector3.ZERO
				Input.action_press("move_right")
		9:
			if _frames >= 60:
				Input.action_release("move_right")
				var x := _player.global_position.x
				_check("colisão impede atravessar parede", x < 39.9,
					"player.x=%.2f (muro em x=40.0, sem colisão iria a ~41.5)" % x)
				_phase = 10
				_frames = 0
		10:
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
				_phase = 11
				_frames = 0
		11:
			if _frames >= 3:
				var hp_before: int = _player.health
				_player.take_damage(10)
				_check("HUD atualiza vida ao receber dano", int(_hud.health_bar.value) == hp_before - 10,
					"vida %d -> %d, barra=%d" % [hp_before, _player.health, int(_hud.health_bar.value)])
				_phase = 12
				_frames = 0
		12:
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

## Personagem v4: 52 ossos, 14 meshes, clips com nomes e durações
## idênticos à v3 (o Blender só corrigiu as pernas e o quadril).
func _check_player_glb() -> bool:
	var packed: PackedScene = load("res://models/characters/player.glb")
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	var skel := _find_skeleton(inst)
	var anim := _find_anim_player(inst)
	if skel == null or anim == null:
		inst.free()
		return false
	var bones: int = skel.get_bone_count()
	var want := {"Idle": 2.0, "Run": 1.067, "Walk": 1.133}
	var ok := bones == 52
	for n in want.keys():
		var a := anim.get_animation(n)
		if a == null or absf(a.length - want[n]) > 0.01:
			ok = false
	print("PLAYER_GLB bones=%d anims=%s" % [bones, str(anim.get_animation_list())])
	inst.free()
	return ok

## A correcao de bracos do Blender, medida no jogo: jogador parado com
## as maos ao lado do corpo (lateral <= 0,30 m, na altura do quadril) e
## zumbi em shamble com as maos para frente (z <= -0,15 m em -Z).
## Este cheque existe porque a copia dos GLBs v3 ja veio errada uma vez
## (o projeto ficou com os v2) e o cheque de clips/ossos nao detecta.
func _hand_rel(path: String, clip: String, t: float) -> Array:
	var packed: PackedScene = load(path)
	var inst: Node3D = packed.instantiate()
	root.add_child(inst)
	var skel := _find_skeleton(inst)
	var anim := _find_anim_player(inst)
	anim.play(clip)
	anim.speed_scale = 0.0
	anim.seek(t, true)
	var hip := skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
	var lh := skel.get_bone_global_pose(skel.find_bone("mixamorig_LeftHand")).origin - hip
	var rh := skel.get_bone_global_pose(skel.find_bone("mixamorig_RightHand")).origin - hip
	inst.queue_free()
	return [lh, rh]

func _check_arm_fix() -> bool:
	var idle := _hand_rel("res://models/characters/player.glb", "Idle", 0.0)
	var lh: Vector3 = idle[0]
	var rh: Vector3 = idle[1]
	var player_ok := absf(lh.x) <= 0.30 and absf(rh.x) <= 0.30 and lh.y <= 0.05 and rh.y <= 0.05
	var sh0 := _hand_rel("res://models/characters/zombie_male.glb", "Walk_Shamble", 0.0)
	var sh1 := _hand_rel("res://models/characters/zombie_male.glb", "Walk_Shamble", 1.0)
	var z_ok := false
	for sh in [sh0, sh1]:
		var a: Vector3 = sh[0]
		var b: Vector3 = sh[1]
		if absf(a.x) <= 0.30 and absf(b.x) <= 0.30 and (a.z <= -0.15 or b.z <= -0.15):
			z_ok = true
	print("ARM_FIX player Idle LH=%s RH=%s | zumbi shamble t0=%s t1=%s" % [str(lh), str(rh), str(sh0), str(sh1)])
	return player_ok and z_ok

## Correção das pernas 1.0.4 (Blender): em Walk/Run (jogador) e
## Walk_Shamble (zumbi), o pé esquerdo tem que ficar do lado esquerdo
## da linha média (x > 0 rel. ao quadril) e o direito do lado direito
## (x < 0) em TODOS os frames amostrados. Na v3 os pés estavam cruzados
## em 100% dos frames (esq. a -0,19 m, dir. a +0,22 m).
func _check_legs_fix() -> bool:
	var worst_l := 1.0
	var worst_r := -1.0
	var ok := true
	for spec in [
		["res://models/characters/player.glb", "Walk", 1.133],
		["res://models/characters/player.glb", "Run", 1.067],
		["res://models/characters/zombie_male.glb", "Walk_Shamble", 2.267],
		["res://models/characters/zombie_female.glb", "Walk_Shamble", 2.267],
	]:
		var packed: PackedScene = load(spec[0])
		var inst: Node3D = packed.instantiate()
		root.add_child(inst)
		var skel := _find_skeleton(inst)
		var anim := _find_anim_player(inst)
		var dur: float = spec[2]
		anim.play(spec[1])
		anim.speed_scale = 0.0
		for i in range(8):
			var t := dur * (0.05 + 0.9 * float(i) / 7.0)
			anim.seek(t, true)
			var hip := skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
			var lf: float = skel.get_bone_global_pose(skel.find_bone("mixamorig_LeftFoot")).origin.x - hip.x
			var rf: float = skel.get_bone_global_pose(skel.find_bone("mixamorig_RightFoot")).origin.x - hip.x
			worst_l = minf(worst_l, lf)
			worst_r = maxf(worst_r, rf)
			if lf < 0.02 or rf > -0.02:
				ok = false
		inst.queue_free()
	print("LEGS_FIX pior pé esq x=%.3f m (tem que ser > +0,02) | pior pé dir x=%.3f m (tem que ser < -0,02)" % [worst_l, worst_r])
	return ok

func _mesh_tris(path: String) -> int:
	var packed: PackedScene = load(path)
	if packed == null:
		return -1
	var inst: Node = packed.instantiate()
	var mi := _find_mesh(inst)
	if mi == null:
		inst.free()
		return -1
	var tris := 0
	for s in mi.mesh.get_surface_count():
		tris += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	inst.free()
	return tris

## Carros v2: contagem de tris do Blender (sedã 3.692, picape 3.964).
func _check_cars_v2() -> bool:
	var sedan := _mesh_tris("res://models/vehicles/sedan_teal.glb")
	var pickup := _mesh_tris("res://models/vehicles/pickup_blue.glb")
	print("CARS_V2 sedan_tris=%d pickup_tris=%d" % [sedan, pickup])
	return abs(sedan - 3692) <= 50 and abs(pickup - 3964) <= 50

## O ambiente do MENU é próprio: fog 0,0012 (o do jogo segue 0,0025).
func _check_menu_fog() -> bool:
	var packed: PackedScene = load("res://scenes/menu.tscn")
	if packed == null:
		return false
	var inst: Node = packed.instantiate()
	var env: Environment = inst.get_node("WorldEnvironment").environment
	var d: float = env.fog_density
	inst.free()
	print("MENU_FOG fog_density=%.4f" % d)
	return absf(d - 0.0012) < 0.0001
