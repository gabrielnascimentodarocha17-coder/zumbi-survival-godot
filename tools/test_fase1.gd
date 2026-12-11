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
## 1.1.0 FLUIDEZ: amostras da rampa de speed_scale (medidas em _process).
var _p_scale_f5 := 0.0
var _p_scale_f20 := 0.0
var _p_scale_d32 := 0.0
var _p_scale_d35 := 0.0
var _z_scale_f2 := 0.0
var _z_scale_f15 := 0.0
var _pole_side := Vector3(0.9636, 0, 0.2675)
var _max_pole_y := 0.0
var _item0: PickupItem = null
var _item0_type := ""
var _item1: PickupItem = null
var _item1_type := ""
## Fase 3 (1.2.0) — câmera em terceira pessoa.
var _cam_yaw_before := 0.0
var _cam_start_pos := Vector3.ZERO
var _total_before_far := 0
var _hunger_before := 0.0
var _thirst_before := 0.0
var _hp_before_starve := 0
## Fase 2, item 3 — dia/noite.
var _dn: DayNightCycle = null
var _time_before := 0.0
var _z3: Zombie = null
var _z3_start_dist := 0.0
## Fase 2, item 4 — armas.
var _taco: PickupItem = null
var _zw: Zombie = null
var _zw_hp := 0
## 1.2.0 (Fase 3) — amostras dos testes novos de animação.
var _bat_worst_dot := 1.0
var _bat_best_dot := -1.0
var _swing_tips: Array = []
var _lunge_start_dist := 0.0
## 1.2.0 (Fase 3, integração) — maior diferença de fase/velocidade
## entre dois zumbis amostrada na fase 8 (o cheque de dessincronia
## era uma única amostra e falhava ~1 em 23 rodadas por azar: as
## fases podem coincidir num instante mesmo com velocidades
## diferentes — ver _check de dessincronia na fase 8).
var _desync_best := 0.0
var _desync_sdiff := 0.0
## Fase 3 — pulo / vault / mantle.
var _jump_y0 := 0.0
var _jump_ok := false
var _jump_double := false
var _jump_air_anim := ""
var _vault_jumped := false
var _vault_saw := false
var _vault_before := 0
var _mantle_saw := false
var _mantle_before := 0
var _mantle_y := 0.0
var _mantle_settle := 0
var _col_before := 0
var _col_max_y := 0.0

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
				_check("26 itens coletáveis spawnados em posições válidas",
					_game.items.size() == 26,
					"itens=%d (esperado 26: 24 de coleta + 2 tacos de beisebol)" % _game.items.size())
				_check("itens são GLBs de verdade, sem colisão sólida (Area3D)",
					_check_items(),
					"cada item tem modelo GLB (não primitiva) e Area3D layer 0")
				_check("recursos gratuitos da coleta: ícones CC-BY + som CC0",
					_check_pickup_assets(),
					"7 ícones game-icons.net (CC-BY) + pickup.wav Coin01 CC0, 0,5 s")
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
			if _frames == 30:
				var cam: Camera3D = _game.get_node("CameraRig/Camera3D")
				var rig: Node3D = _game.get_node("CameraRig")
				# Fase 3 (1.2.0) — a câmera isométrica (offset (4,8, 6,4,
				# 4,8), 9,33 m) foi SUBSTITUÍDA pela terceira pessoa:
				# pivô no peito do jogador (1,7 m), câmera 5,0 m atrás,
				# pitch 18°, FOV 60°. O cheque antigo ("erro < 2,0 m
				# para o alvo isométrico" e "distância 8-11 m") não vale
				# mais — o novo mede o erro para a posição de terceira
				# pessoa e a distância de 5,0 m.
				var pivot: Vector3 = _player.global_position + Vector3(0, 1.7, 0)
				var want: Vector3 = rig.desired_camera_position()
				var err := cam.global_position.distance_to(want)
				_check("câmera em terceira pessoa segue o jogador (5,0 m atrás, pitch 18°)",
					err < 0.6,
					"erro=%.2f m (cam=%s alvo=%s)" % [err, str(cam.global_position), str(want)])
				var cam_dist: float = cam.global_position.distance_to(pivot)
				_check("câmera a 5,0 m do jogador (antes 9,33 m isométrica)",
					cam_dist > 4.5 and cam_dist < 5.5,
					"distância=%.2f m (pivô=%s)" % [cam_dist, str(pivot)])
				_check("câmera olha para o jogador (frente da câmera aponta ao pivô)",
					cam.global_transform.basis.z.normalized().dot((pivot - cam.global_position).normalized()) < -0.95,
					"dot=%.3f (esperado ~-1: -Z da câmera para o pivô)" % cam.global_transform.basis.z.normalized().dot((pivot - cam.global_position).normalized()))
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
				_check("personagens v6 no jogo (52 ossos, clips 2,0/0,933/1,333/0,53/0,33 s)", _check_player_glb(),
					"player.glb v6 com jog/walk/hit/swing da Quaternius (antes v5: CMU 1,067/1,133 s, sem Swing/Hit)")
				_check("braços corrigidos de verdade (Idle: mãos ±0,20 m ao lado; shamble: mãos para frente)", _check_arm_fix(),
					"mãos do jogador a 0,20 m do corpo e 0,05 m abaixo do quadril; zumbi com as mãos 0,2-0,4 m para frente (antes: braços abertos a ±0,46 m, T-pose)")
				_check("pernas não cruzam a linha média (Walk/Run/Shamble, 1.0.4)", _check_legs_fix(),
					"pés do lado certo em 100% dos frames amostrados (antes v3: cruzados em 100% dos frames)")
				_check("Idle tem movimento secundário (quadril respira, braços balançam)", _check_idle_secondary(),
					"bob do quadril >= 4 mm e mãos se movem >= 5 mm no Idle (antes v4: estátua parada, só a coluna respirava 2,3°)")
				_check("loop fecha sem salto (Run e Shamble: pé no fim = pé no início)", _check_loop_closure(),
					"salto de loop < 2 cm nos pés (antes v4: 4,1 cm no Blender; no Godot já fechava a ~1 mm)")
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
				# Fase 3 (1.2.0) — giro livre: arrastar 250 px para a
				# direita gira o yaw ~-1,0 rad (0,004 rad/px).
				var rig2: Node3D = _game.get_node("CameraRig")
				_cam_yaw_before = rig2.yaw
				rig2.drag_by(Vector2(250, 0))
			if _frames == 45:
				var rig3: Node3D = _game.get_node("CameraRig")
				_check("arrastar gira o yaw (250 px -> ~-1,0 rad)",
					absf((rig3.yaw - _cam_yaw_before) - (-1.0)) < 0.15,
					"yaw %.2f -> %.2f rad (delta=%.2f, esperado -1,00)" % [_cam_yaw_before, rig3.yaw, rig3.yaw - _cam_yaw_before])
				# Pitch: arrastar muito para cima trava no mínimo (5°).
				rig3.drag_by(Vector2(0, -2000))
			if _frames == 60:
				var rig4: Node3D = _game.get_node("CameraRig")
				_check("pitch limitado embaixo (não passa de 5°)",
					absf(rad_to_deg(rig4.pitch) - 5.0) < 1.0,
					"pitch=%.1f° (arrastar -2000 px para cima)" % rad_to_deg(rig4.pitch))
				# Arrastar muito para baixo trava no máximo (50°).
				rig4.drag_by(Vector2(0, 4000))
			if _frames == 75:
				var rig5: Node3D = _game.get_node("CameraRig")
				_check("pitch limitado em cima (não passa de 30°)",
					absf(rad_to_deg(rig5.pitch) - 30.0) < 1.0,
					"pitch=%.1f° (arrastar +4000 px para baixo)" % rad_to_deg(rig5.pitch))
				# Movimento relativo à câmera: yaw 90° (frente -X) e
				# joystick para cima — o jogador tem que andar para -X
				# (para onde a câmera olha), não para o norte (-Z).
				rig5.set_yaw_pitch(PI / 2.0, 18.0)
				_cam_start_pos = _player.global_position
				Input.action_press("move_up")
			if _frames == 105:
				Input.action_release("move_up")
				var rig6: Node3D = _game.get_node("CameraRig")
				var moved_vec: Vector3 = _player.global_position - _cam_start_pos
				var moved_len := moved_vec.length()
				var fwd: Vector3 = _player.camera_forward()
				_check("joystick é relativo à câmera (para cima = para onde ela olha)",
					moved_len > 1.0 and moved_vec.normalized().dot(fwd) > 0.9,
					"deslocou %.2f m direção=%s frente da câmera=%s (yaw 90°: frente -X)" % [moved_len, str(moved_vec.normalized()), str(fwd)])
				_check("jogador olha para a direção do movimento",
					_player.facing_dir().dot(moved_vec.normalized()) > 0.9,
					"frente do jogador=%s direção do movimento=%s" % [str(_player.facing_dir()), str(moved_vec.normalized())])
				rig6.set_yaw_pitch(0.0, 18.0)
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
			if _frames == 2:
				_z_scale_f2 = _z2.anim_speed_scale()
			if _frames == 15:
				_z_scale_f15 = _z2.anim_speed_scale()
			if _frames >= 30:
				var dist3 := _z2.global_position.distance_to(_player.global_position)
				_check("zumbi perto (<8 m) persegue",
					_z2.state == Zombie.State.CHASE and dist3 < _z2_start_dist - 0.5,
					"estado=%d dist %.2f -> %.2f m em 0.5 s" % [_z2.state, _z2_start_dist, dist3])
				_check("zumbi entra na perseguição com rampa (sem pulo 1,09 -> 4,0)",
					_z_scale_f2 > 1.0 and _z_scale_f2 < 2.0 and _z_scale_f15 > 2.0 and _z_scale_f15 < 3.9,
					"speed_scale f2=%.2f (ainda subindo) f15=%.2f (a caminho de 4,0); antes v4: 1,09 -> 4,0 num frame" % [_z_scale_f2, _z_scale_f15])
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
			if _frames == 2:
				_p_scale_f5 = -1.0
			if _frames == 5:
				_p_scale_f5 = _player.anim_speed_scale()
			if _frames == 20:
				_p_scale_f20 = _player.anim_speed_scale()
			if _frames == 32:
				_p_scale_d32 = _player.anim_speed_scale()
			if _frames == 35:
				_p_scale_d35 = _player.anim_speed_scale()
			if _frames == 1:
				_desync_best = 0.0
				_desync_sdiff = 0.0
				Input.action_press("move_up")
			if _frames in [1, 10, 20, 30]:
				# Amostra a dessincronia em 4 instantes (0,5 s): as
				# fases derivam com velocidades diferentes, então o
				# máximo ao longo das amostras é o que prova que os
				# zumbis não andam em sincronia (clone). Uma única
				# amostra pode pegá-los cruzando por azar. Diferença
				# de fase com volta do loop (clip 2,267 s).
				var a0: float = _game.zombies[0].anim_position()
				var a1: float = _game.zombies[1].anim_position()
				var s0: float = _game.zombies[0].anim_speed_scale()
				var s1: float = _game.zombies[1].anim_speed_scale()
				var dd := absf(a0 - a1)
				dd = minf(dd, 2.267 - dd)
				_desync_best = maxf(_desync_best, dd)
				_desync_sdiff = maxf(_desync_sdiff, absf(s0 - s1))
			if _frames == 30:
				Input.action_release("move_up")
				_check("zumbis dessincronizados (fase/velocidade diferentes)",
					_desync_best > 0.05 or _desync_sdiff > 0.01,
					"pior diferença de fase=%.2f s (max 4 amostras) e de velocidade=%.2f (antes: 1 amostra, falhava por azar)" % [_desync_best, _desync_sdiff])
				_check("jogador corre com clip Run em velocidade nativa (scale 1,0)",
					_player.current_anim_name().to_lower().contains("run") and absf(_player.anim_speed_scale() - 1.0) < 0.15,
					"anim='%s' speed_scale=%.2f (esperado 1,0 = jog UAL nativo, 2,14 passos/s; antes v5: 2,26 = 3,0/1,33, 4,24 passos/s)" % [_player.current_anim_name(), _player.anim_speed_scale()])
			if _frames >= 40:
				_check("jogador parado toca Idle (não congela no meio da pose)",
					_player.current_anim_name().to_lower().contains("idle"),
					"anim='%s'" % _player.current_anim_name())
				_check("arranque Idle->Run sem pulo de scale (alvo 1,0, sem rampa)",
					_p_scale_f5 > 0.9 and _p_scale_f5 < 1.1 and absf(_p_scale_f20 - 1.0) < 0.1,
					"speed_scale f5=%.2f f20=%.2f (alvo 1,0; antes v5: rampa 1,0 -> 2,26)" % [_p_scale_f5, _p_scale_f20])
				_check("parada Run->Idle sem pulo de scale (fica em 1,0)",
					_p_scale_d32 > 0.9 and _p_scale_d32 < 1.1 and _p_scale_d35 > 0.9 and _p_scale_d35 < 1.1,
					"speed_scale f32=%.2f f35=%.2f (fica em 1,0; antes v5: rampa 2,26 -> 1,0)" % [_p_scale_d32, _p_scale_d35])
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
			# Fase 3 (1.2.0) — OCLUSÃO: jogador a 2 m da parede leste
			# (x=40) com a câmera para o leste (yaw 90°): a posição
			# desejada (x≈42,8) está DENTRO da parede — o raycast tem
			# que encurtar a distância e a câmera NÃO pode passar de x=40.
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_player.global_position = Vector3(38, 0, 0)
				_player.velocity = Vector3.ZERO
				var rig_o: Node3D = _game.get_node("CameraRig")
				rig_o.set_yaw_pitch(PI / 2.0, 18.0)
			if _frames == 35:
				var rig_o2: Node3D = _game.get_node("CameraRig")
				var cam_o: Camera3D = _game.get_node("CameraRig/Camera3D")
				_check("oclusão encurta a câmera na parede (não atravessa)",
					rig_o2.current_distance() < 4.0 and rig_o2.current_distance() >= 1.2 and cam_o.global_position.x < 40.0,
					"dist=%.2f m (sem parede seria 5,00) cam.x=%.2f (parede x=40,0)" % [rig_o2.current_distance(), cam_o.global_position.x])
				# Poste caído 1: centro (-16,0,4.5), rot 1.3. Empurra
				# perpendicular a ele por 1,5 s: tem que parar na borda
				# (lado -0,63 m) e NUNCA subir (max_y ~ 0, poste = 0,43 m).
				# A direção antiga do teste era a diagonal isométrica
				# (45°): com a câmera em terceira pessoa ela só se
				# reproduz com yaw = 45° — sem isso o empurrão iria
				# para outro lado e o teste mediria outra coisa.
				_player.global_position = Vector3(-16, 0, 4.5) - _pole_side * 3.0
				_player.velocity = Vector3.ZERO
				rig_o2.set_yaw_pitch(PI / 4.0, 18.0)
				Input.action_press("move_right", 0.49)
				Input.action_press("move_down", 0.87)
				_max_pole_y = _player.global_position.y
			if _frames > 35:
				_max_pole_y = maxf(_max_pole_y, _player.global_position.y)
			if _frames >= 125:
				Input.action_release("move_right")
				Input.action_release("move_down")
				var side: float = (_player.global_position - Vector3(-16, 0, 4.5)).dot(_pole_side)
				_check("poste caído bloqueia o jogador (não atravessa nem sobe)",
					side < -0.5 and _max_pole_y < 0.1,
					"lado=%.2f (borda -0,63; >0 = cruzou) max_y=%.3f (topo do poste 0,43)" % [side, _max_pole_y])
				var rig_o3: Node3D = _game.get_node("CameraRig")
				rig_o3.set_yaw_pitch(0.0, 18.0)
				_phase = 11
				_frames = 0
		11:
			if _frames == 1:
				# Coleta: afasta os zumbis e teleporta o jogador para
				# 1,0 m do primeiro item (dentro do raio de 2,0 m).
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_item0 = _game.items[0]
				_item0_type = _item0.item_type
				_player.global_position = _item0.global_position + Vector3(1.0, 0, 0)
				_player.velocity = Vector3.ZERO
			if _frames >= 10:
				_check("botão COLETAR aparece só quando perto do item",
					_hud.collect_button.visible and _hud.collect_hint.text == Inventory.item_name(_item0_type),
					"botão visível=%s dica='%s' (item '%s' a 1,0 m, raio 2,0 m)" % [str(_hud.collect_button.visible), _hud.collect_hint.text, _item0_type])
				var ok_collect: bool = _game.try_collect()
				_check("coletar remove o item da cena, soma no inventário e atualiza o HUD",
					ok_collect and _item0.collected and not _game.items.has(_item0) and _player.inventory.count(_item0_type) == 1 and _hud.inventory_text().contains(Inventory.item_name(_item0_type)) and _hud.toast_label.visible and _hud.toast_label.text == "Coletou: %s" % Inventory.item_name(_item0_type),
					"coletou=%s itens restantes=%d inv=%d toast='%s'" % [str(ok_collect), _game.items.size(), _player.inventory.count(_item0_type), _hud.toast_label.text])
				_phase = 12
				_frames = 0
		12:
			if _frames == 1:
				# Longe de qualquer item: (0,0) está a 8,2 m do mais
				# próximo. O botão tem que sumir e coletar não faz nada.
				_player.global_position = Vector3(0, 0, 0)
				_player.velocity = Vector3.ZERO
				_total_before_far = _player.inventory.total()
			if _frames >= 10:
				_check("coletar longe não funciona (botão some, inventário intacto)",
					not _hud.collect_button.visible and not _game.try_collect() and _player.inventory.total() == _total_before_far and not is_instance_valid(_item0),
					"botão visível=%s try_collect=%s inv total=%d item liberado=%s" % [str(_hud.collect_button.visible), str(_game.try_collect()), _player.inventory.total(), str(not is_instance_valid(_item0))])
				_phase = 13
				_frames = 0
		13:
			if _frames == 1:
				# Segundo item, desta vez pelo BOTÃO (não pelo método):
				# o caminho de toque do jogador tem que funcionar.
				_item1 = _game.items[0]
				_item1_type = _item1.item_type
				_player.global_position = _item1.global_position + Vector3(1.5, 0, 0)
				_player.velocity = Vector3.ZERO
			if _frames >= 10:
				_hud.collect_button.pressed.emit()
				_check("botão COLETAR coleta (caminho de toque do jogador)",
					_item1.collected and _player.inventory.count(_item1_type) == 1 and _player.inventory.total() == 2,
					"item '%s' coletado=%s inv total=%d" % [_item1_type, str(_item1.collected), _player.inventory.total()])
				_phase = 14
				_frames = 0
		14:
			if _frames >= 3:
				var hp_before: int = _player.health
				_player.take_damage(10)
				_check("HUD atualiza vida ao receber dano", int(_hud.health_bar.value) == hp_before - 10,
					"vida %d -> %d, barra=%d" % [hp_before, _player.health, int(_hud.health_bar.value)])
				_phase = 15
				_frames = 0
		15:
			# --- Fase 2, item 2: fome/sede ---
			if _frames == 1:
				_hunger_before = _player.hunger
				_thirst_before = _player.thirst
			if _frames >= 61:
				var dh := _hunger_before - _player.hunger
				var dt := _thirst_before - _player.thirst
				_check("fome e sede caem com o tempo de jogo",
					dh > 0.10 and dh < 0.30 and dt > 0.15 and dt < 0.35,
					"fome -%.2f (esperado ~0,17/s) sede -%.2f (esperado ~0,24/s) em 1,0 s" % [dh, dt])
				_check("HUD mostra barras FOME e SEDE com os valores do jogador",
					absf(_hud.hunger_bar.value - _player.hunger) < 0.5 and absf(_hud.thirst_bar.value - _player.thirst) < 0.5 and _hud.hunger_bar.visible and _hud.thirst_bar.visible,
					"HUD fome=%.1f sede=%.1f (jogador fome=%.1f sede=%.1f)" % [_hud.hunger_bar.value, _hud.thirst_bar.value, _player.hunger, _player.thirst])
				_phase = 16
				_frames = 0
		16:
			if _frames == 1:
				# Zumbis para longe (mesmo motivo da fase 18): um zumbi
				# que tenha perseguido o jogador ate aqui pode acertar
				# um golpe no meio da medida e contaminar a vida.
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				# Inventário zerado: as fases 11/13 já coletaram 2 itens
				# (lata/garrafa), e a contagem exata importa aqui.
				_player.inventory = Inventory.new()
				_player.inventory.add("lata_comida")
				_player.inventory.add("garrafa_agua")
				_player.inventory.add("curativo")
				_player.hunger = 50.0
				_player.thirst = 50.0
				_player.health = 50
				_hud.set_hunger(50.0, 100.0)
				_hud.set_thirst(50.0, 100.0)
				_player.health_changed.emit(50, 100)
				_hud.set_inventory(_player.inventory)
			if _frames >= 10:
				var eat_ok: bool = _game.try_use_item("lata_comida")
				# O botão é procurado DEPOIS de comer: comer reconstrói
				# as linhas da mochila (o botão antigo é liberado).
				var use_btn := _find_use_button("Garrafa de água")
				if use_btn != null:
					use_btn.pressed.emit()
				var heal_ok: bool = _game.try_use_item("curativo")
				_check("comer restaura fome e consome 1 lata",
					eat_ok and absf(_player.hunger - 85.0) < 0.5 and _player.inventory.count("lata_comida") == 0,
					"fome 50 -> %.1f (esperado 85, +35) latas=%d" % [_player.hunger, _player.inventory.count("lata_comida")])
				_check("beber pelo botão USAR restaura sede e consome 1 garrafa",
					use_btn != null and absf(_player.thirst - 90.0) < 0.5 and _player.inventory.count("garrafa_agua") == 0,
					"botão USAR na linha=%s sede 50 -> %.1f (esperado 90, +40) garrafas=%d" % [str(use_btn != null), _player.thirst, _player.inventory.count("garrafa_agua")])
				_check("curativo cura e consome 1 unidade",
					heal_ok and _player.health == 90 and _player.inventory.count("curativo") == 0 and _hud.toast_label.text == "Usou: Curativo (+40 vida)",
					"vida 50 -> %d (esperado 90, +40) curativos=%d toast='%s'" % [_player.health, _player.inventory.count("curativo"), _hud.toast_label.text])
				_phase = 17
				_frames = 0
		17:
			if _frames == 1:
				_player.inventory.add("lata_comida")
				_hud.set_inventory(_player.inventory)
			if _frames >= 10:
				# A fome é zerada NO MESMO FRAME do uso: o dreno
				# contínuo tiraria a barra de 100 em décimos de segundo.
				_player.hunger = 100.0
				_hud.set_hunger(100.0, 100.0)
				var ok_full: bool = _game.try_use_item("lata_comida")
				_check("barra cheia não desperdiça o item (toast explica)",
					not ok_full and _player.inventory.count("lata_comida") == 1 and _hud.toast_label.text == "Fome já está cheia",
					"try_use=%s latas=%d toast='%s'" % [str(ok_full), _player.inventory.count("lata_comida"), _hud.toast_label.text])
				_phase = 18
				_frames = 0
		18:
			if _frames == 1:
				# Zumbis para longe: sem isso um ataque (10 de dano)
				# contaminaria a medida do dano por inanição (2/s).
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_player.health = 100
				_player.hunger = 0.0
				_player.thirst = 100.0
				_player.health_changed.emit(100, 100)
				_hp_before_starve = 100
			if _frames >= 91:
				var lost := _hp_before_starve - _player.health
				_check("vida cai com a fome zerada (2/s)",
					lost >= 2 and lost <= 4,
					"vida 100 -> %d em 1,5 s (esperado -3, 2/s)" % _player.health)
				_phase = 19
				_frames = 0
		19:
			if _frames == 1:
				# Barras em 50 para a queda ser observável se não congelar.
				_player.hunger = 50.0
				_player.thirst = 50.0
				_hunger_before = _player.hunger
				_thirst_before = _player.thirst
				paused = true
			if _frames >= 61:
				var frozen := _player.hunger == _hunger_before and _player.thirst == _thirst_before
				paused = false
				_check("pausar congela a queda de fome/sede",
					frozen,
					"fome %.2f -> %.2f, sede %.2f -> %.2f em 1,0 s pausado" % [_hunger_before, _player.hunger, _thirst_before, _player.thirst])
				_phase = 20
				_frames = 0
		20:
			# --- Fase 2, item 3: dia/noite ---
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_dn = _game.day_night
				_time_before = _dn.time_hours
			if _frames >= 61:
				var dt: float = _dn.time_hours - _time_before
				_check("o tempo do jogo avança (ciclo de 360 s = 24 h)",
					dt > 0.05 and dt < 0.09,
					"hora %.3f -> %.3f em 1,0 s (esperado +0,067 h = 4 min de jogo)" % [_time_before, _dn.time_hours])
				_check("relógio do HUD acompanha o tempo do jogo",
					_hud.clock_text() == _dn.clock_text(),
					"HUD='%s' ciclo='%s'" % [_hud.clock_text(), _dn.clock_text()])
				_phase = 21
				_frames = 0
		21:
			if _frames == 1:
				_dn.set_time(12.0, 1)
			if _frames == 5:
				_check("meio-dia: sol forte, lua apagada, céu claro",
					_dn.sun_energy() > 1.1 and _dn.sun_energy() < 1.4 and _dn.moon_energy() < 0.05 and not _dn.is_night() and _dn.ambient_energy() > 0.7,
					"sol=%.2f lua=%.2f ambiente=%.2f (esperado sol 1,25, lua 0, ambiente 0,75)" % [_dn.sun_energy(), _dn.moon_energy(), _dn.ambient_energy()])
				_dn.set_time(23.0, 1)
			if _frames == 10:
				_check("meia-noite: sol apagado, lua acesa, ambiente baixo mas não zero (jogável)",
					_dn.sun_energy() < 0.05 and _dn.moon_energy() > 0.2 and _dn.is_night() and _dn.ambient_energy() >= 0.28 and _dn.ambient_energy() < 0.4 and _dn.sky_top_color().r < 0.1,
					"sol=%.2f lua=%.2f ambiente=%.2f céu topo=%s (esperado sol 0, lua 0,45, ambiente 0,38)" % [_dn.sun_energy(), _dn.moon_energy(), _dn.ambient_energy(), str(_dn.sky_top_color())])
				_dn.set_time(12.0, 1)
			if _frames >= 15:
				_check("a luz volta ao dia (o ciclo não trava na noite)",
					_dn.sun_energy() > 1.1 and _dn.moon_energy() < 0.05 and not _dn.is_night(),
					"sol=%.2f lua=%.2f" % [_dn.sun_energy(), _dn.moon_energy()])
				_phase = 22
				_frames = 0
		22:
			if _frames == 1:
				_dn.set_time(14.5, 1)
			if _frames == 5:
				_check("relógio mostra DIA com a hora (14:30)",
					_hud.clock_text() == "DIA 1 — 14:30",
					"HUD='%s'" % _hud.clock_text())
				_dn.set_time(2.25, 2)
			if _frames == 10:
				_check("relógio mostra NOITE com a hora (02:15)",
					_hud.clock_text() == "NOITE — 02:15",
					"HUD='%s'" % _hud.clock_text())
				_dn.set_time(8.0, 1)
				_phase = 23
				_frames = 0
		23:
			if _frames == 1:
				_z3 = _game.zombies[2]
				_z3.global_position = _player.global_position + Vector3(10, 0, 0)
				_z3.velocity = Vector3.ZERO
				_z3.chasing = false
				_dn.set_time(23.0, 1)
				_z3_start_dist = 10.0
			if _frames == 5:
				_check("à noite os zumbis ficam mais agressivos (valores)",
					absf(_z3.chase_speed() - 3.0) < 0.05 and absf(_z3.detection_radius() - 12.0) < 0.05 and absf(_z3.lose_radius() - 16.0) < 0.05 and absf(_z3.attack_cooldown() - 0.7) < 0.05,
					"vel %.2f m/s (dia 2,2) det %.1f m (dia 8) desiste %.1f m (dia 12) cooldown %.2f s (dia 1,0)" % [_z3.chase_speed(), _z3.detection_radius(), _z3.lose_radius(), _z3.attack_cooldown()])
			if _frames == 65:
				var dist5 := _z3.global_position.distance_to(_player.global_position)
				_check("à noite o zumbi detecta a 10 m (fora do raio de dia) e persegue a 3,0 m/s",
					_z3.state == Zombie.State.CHASE and dist5 < _z3_start_dist - 2.0,
					"estado=%d dist 10,00 -> %.2f m em 1,0 s (a 3,0 m/s; de dia nem detectaria a 10 m)" % [_z3.state, dist5])
				_dn.set_time(12.0, 1)
			if _frames == 70:
				_check("de dia os valores dos zumbis voltam ao normal (2,2 m/s, 8/12 m, 1,0 s)",
					absf(_z3.chase_speed() - 2.2) < 0.05 and absf(_z3.detection_radius() - 8.0) < 0.05 and absf(_z3.lose_radius() - 12.0) < 0.05 and absf(_z3.attack_cooldown() - 1.0) < 0.05,
					"vel %.2f det %.1f desiste %.1f cooldown %.2f" % [_z3.chase_speed(), _z3.detection_radius(), _z3.lose_radius(), _z3.attack_cooldown()])
				_phase = 24
				_frames = 0
		24:
			if _frames == 1:
				_time_before = _dn.time_hours
				paused = true
			if _frames >= 61:
				var frozen: bool = _dn.time_hours == _time_before
				paused = false
				_check("pausar congela o ciclo dia/noite (relógio parado)",
					frozen,
					"hora %.4f -> %.4f em 1,0 s pausado" % [_time_before, _dn.time_hours])
				_phase = 25
				_frames = 0
		25:
			# --- Fase 2, item 4: armas ---
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_player.health = 100
				_player.hunger = 50.0
				_player.thirst = 50.0
				_player.health_changed.emit(100, 100)
				_taco = null
				for item in _game.items:
					if item.item_type == "taco_beisebol":
						_taco = item
						break
			if _frames >= 10:
				var tacos := 0
				for item in _game.items:
					if item.item_type == "taco_beisebol":
						tacos += 1
				_check("2 tacos de beisebol spawnados no mundo (GLB de verdade)",
					tacos == 2 and _taco != null,
					"tacos=%d (em (-4,16) e (24,2))" % tacos)
				_check("sem arma, o botão ATACAR não aparece e o golpe não sai",
					not _hud.attack_button.visible and not _game.try_attack() and not _player.weapon_equipped,
					"botão visível=%s try_attack=%s equipado=%s" % [str(_hud.attack_button.visible), str(_game.try_attack()), str(_player.weapon_equipped)])
				_phase = 26
				_frames = 0
		26:
			if _frames == 1:
				_player.global_position = _taco.global_position + Vector3(1.0, 0, 0)
				_player.velocity = Vector3.ZERO
			if _frames >= 10:
				_check("botão COLETAR aparece perto do taco",
					_hud.collect_button.visible and _hud.collect_hint.text == "Taco de beisebol",
					"botão visível=%s dica='%s'" % [str(_hud.collect_button.visible), _hud.collect_hint.text])
				_hud.collect_button.pressed.emit()
				_check("pegar o taco equipa e mostra no HUD (TACO 30/30 + ATACAR)",
					_player.weapon_equipped and _player.weapon_durability == 30 and _hud.attack_button.visible and _hud.weapon_text() == "TACO — 30/30" and _hud.toast_label.text == "Pegou: Taco de beisebol",
					"equipado=%s dur=%d HUD='%s' botão=%s toast='%s'" % [str(_player.weapon_equipped), _player.weapon_durability, _hud.weapon_text(), str(_hud.attack_button.visible), _hud.toast_label.text])
				_phase = 27
				_frames = 0
		27:
			if _frames == 1:
				# Zumbi na frente do jogador, a 1,5 m (dentro dos 2,0 m).
				_zw = _game.zombies[0]
				_zw.global_position = _player.global_position + _player.facing_dir() * 1.5
				_zw.velocity = Vector3.ZERO
				_zw_hp = _zw.health
				_hud.attack_button.pressed.emit()
			if _frames == 20:
				# Golpe aos 0,27 s (frame ~17): 100 -> 66. Segundo golpe
				# imediato não sai (cooldown 0,6 s) e não dá dano.
				var second: bool = _game.try_attack()
				_check("golpe acerta o zumbi no alcance (100 -> 66) e o cooldown bloqueia o segundo",
					_zw.health == _zw_hp - 34 and not second and _zw.health == _zw_hp - 34,
					"vida %d -> %d (dano 34) segundo ataque=%s" % [_zw_hp, _zw.health, str(second)])
			if _frames == 40:
				_hud.attack_button.pressed.emit()
			if _frames >= 58:
				_check("segundo golpe após o cooldown acerta de novo (66 -> 32)",
					_zw.health == _zw_hp - 68,
					"vida=%d (esperado %d)" % [_zw.health, _zw_hp - 68])
				_phase = 28
				_frames = 0
		28:
			if _frames == 1:
				_zw.global_position = _player.global_position + _player.facing_dir() * 1.5
				_zw.velocity = Vector3.ZERO
			if _frames == 25:
				# Cooldown do 2º golpe (frame 40 da fase 27) acaba no
				# frame 76 da fase 27; a fase 27 rodou até o 55, então
				# aqui (frame 25 = absoluto 80) já passou.
				_hud.attack_button.pressed.emit()
			if _frames == 45:
				_check("terceiro golpe mata o zumbi (32 -> 0) e o contador cai",
					not _zw.alive and _zw.health == 0 and _hud.zombie_label.text == "Zumbis: 5",
					"vivo=%s vida=%d contador='%s'" % [str(_zw.alive), _zw.health, _hud.zombie_label.text])
			if _frames == 65:
				_check("zumbi morto tomba (não some na hora)",
					_zw.get_node("Model").rotation.x < -1.0,
					"rotação x=%.2f rad (deitado = -1,57)" % _zw.get_node("Model").rotation.x)
			if _frames >= 170:
				_check("zumbi morto some após ~2 s (liberado da cena)",
					not is_instance_valid(_zw),
					"válido=%s" % str(is_instance_valid(_zw)))
				_phase = 29
				_frames = 0
		29:
			if _frames == 1:
				# Zumbi a 3,5 m na frente: fora do alcance (2,0 m).
				_zw = _game.zombies[1]
				_zw.global_position = _player.global_position + _player.facing_dir() * 3.5
				_zw.velocity = Vector3.ZERO
				_zw_hp = _zw.health
				_hud.attack_button.pressed.emit()
			if _frames >= 20:
				_check("golpe fora de alcance não acerta nada",
					_zw.health == _zw_hp and _zw.alive,
					"vida %d -> %d (esperado sem dano)" % [_zw_hp, _zw.health])
				_phase = 30
				_frames = 0
		30:
			if _frames == 1:
				# Durabilidade em 1: o próximo golpe zera e o taco quebra.
				# (Durabilidade real aqui: 26 — 4 golpes dados. O teste
				# força 1 para não precisar de 26 golpes.)
				_player.weapon_durability = 1
				_hud.set_weapon("TACO", 1, 30)
			if _frames == 25:
				# Cooldown do golpe da fase 29 (frame 1) acabou no frame
				# 37 da fase 29; aqui já passou (frame 25 + 20 = 45).
				_hud.attack_button.pressed.emit()
			if _frames >= 60:
				_check("taco quebra ao zerar a durabilidade (some da mão e do HUD)",
					not _player.weapon_equipped and not _hud.attack_button.visible and _hud.weapon_text() == "" and _hud.toast_label.text == "O taco quebrou!",
					"equipado=%s botão=%s HUD='%s' toast='%s'" % [str(_player.weapon_equipped), str(_hud.attack_button.visible), _hud.weapon_text(), _hud.toast_label.text])
				_phase = 31
				_frames = 0
		31:
			# --- Fase 2, item 5: crafting ---
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_player.health = 50
				_player.hunger = 50.0
				_player.thirst = 50.0
				_player.health_changed.emit(50, 100)
				_player.inventory = Inventory.new()
				_player.inventory.add("pano", 2)
				_player.inventory.add("alcool", 2)
				_player.inventory.add("madeira", 2)
				_player.inventory.add("metal", 2)
				_hud.set_inventory(_player.inventory)
			if _frames >= 10:
				var ing_b: Dictionary = Crafting.recipe_ingredients("bandagem")
				var ing_t: Dictionary = Crafting.recipe_ingredients("tocha")
				var ing_k: Dictionary = Crafting.recipe_ingredients("kit_reparo")
				_check("3 receitas listadas com os custos certos (bandagem, tocha, kit de reparo)",
					Crafting.RECIPES.size() == 3 and int(ing_b["pano"]) == 1 and int(ing_b["alcool"]) == 1 and int(ing_t["madeira"]) == 1 and int(ing_t["pano"]) == 1 and int(ing_k["metal"]) == 1 and int(ing_k["madeira"]) == 1,
					"receitas=%d bandagem=%s tocha=%s kit=%s" % [Crafting.RECIPES.size(), str(ing_b), str(ing_t), str(ing_k)])
				var empty := Inventory.new()
				var fail_ok: bool = not Crafting.can_craft(empty, "bandagem") and not Crafting.craft(empty, "bandagem") and empty.total() == 0
				_check("criar sem materiais falha sem consumir nada (inventário vazio intacto)",
					fail_ok and Crafting.can_craft(_player.inventory, "bandagem"),
					"vazio can_craft=%s craft=%s total=%d; com materiais can_craft=%s" % [str(Crafting.can_craft(empty, "bandagem")), str(Crafting.craft(empty, "bandagem")), empty.total(), str(Crafting.can_craft(_player.inventory, "bandagem"))])
				_phase = 32
				_frames = 0
		32:
			if _frames >= 10:
				var ok: bool = _game.try_craft("bandagem")
				_check("criar bandagem consome pano+álcool e adiciona a bandagem na mochila",
					ok and _player.inventory.count("pano") == 1 and _player.inventory.count("alcool") == 1 and _player.inventory.count("bandagem") == 1 and _hud.inventory_text().contains("Bandagem") and _hud.toast_label.text == "Criou: Bandagem",
					"criou=%s pano=%d álcool=%d bandagem=%d toast='%s'" % [str(ok), _player.inventory.count("pano"), _player.inventory.count("alcool"), _player.inventory.count("bandagem"), _hud.toast_label.text])
				_phase = 33
				_frames = 0
		33:
			if _frames >= 10:
				var ok_t: bool = _game.try_craft("tocha")
				var ok_k: bool = _game.try_craft("kit_reparo")
				_check("criar tocha e kit de reparo consome os materiais e adiciona os itens",
					ok_t and ok_k and _player.inventory.count("madeira") == 0 and _player.inventory.count("pano") == 0 and _player.inventory.count("metal") == 1 and _player.inventory.count("tocha") == 1 and _player.inventory.count("kit_reparo") == 1,
					"tocha=%s kit=%s madeira=%d pano=%d metal=%d tocha=%d kit=%d" % [str(ok_t), str(ok_k), _player.inventory.count("madeira"), _player.inventory.count("pano"), _player.inventory.count("metal"), _player.inventory.count("tocha"), _player.inventory.count("kit_reparo")])
				_phase = 34
				_frames = 0
		34:
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_player.health = 50
				_player.health_changed.emit(50, 100)
			if _frames >= 10:
				var ok: bool = _game.try_use_item("bandagem")
				_check("bandagem criada cura ao usar (+50 vida) e é consumida",
					ok and _player.health == 100 and _player.inventory.count("bandagem") == 0 and _hud.toast_label.text == "Usou: Bandagem (+50 vida)",
					"usou=%s vida 50 -> %d bandagens=%d toast='%s'" % [str(ok), _player.health, _player.inventory.count("bandagem"), _hud.toast_label.text])
				_phase = 35
				_frames = 0
		35:
			if _frames == 1:
				for z in _game.zombies:
					z.global_position = _player.global_position + Vector3(25, 0, 0)
					z.velocity = Vector3.ZERO
				_dn.set_time(23.0, 1)
			if _frames >= 10:
				var ok: bool = _game.try_use_item("tocha")
				_check("tocha acesa ao usar ilumina à noite (luz quente + 120 s no HUD)",
					ok and _player.torch_lit and _player.torch_seconds_left() > 115.0 and _player.torch_light_energy() > 1.5 and _dn.is_night() and _hud.torch_text().contains("TOCHA") and _player.inventory.count("tocha") == 0,
					"usou=%s acesa=%s tempo=%.1f s luz=%.2f noite=%s HUD='%s' tochas=%d" % [str(ok), str(_player.torch_lit), _player.torch_seconds_left(), _player.torch_light_energy(), str(_dn.is_night()), _hud.torch_text(), _player.inventory.count("tocha")])
				_dn.set_time(8.0, 1)
				_phase = 36
				_frames = 0
		36:
			if _frames == 1:
				_player.inventory.add("pano")
				_player.inventory.add("alcool")
				_hud.set_inventory(_player.inventory)
			if _frames == 5:
				_hud.craft_menu_requested.emit()
			if _frames == 10:
				_check("menu de crafting abre e PAUSA o jogo (sem ser atacado)",
					_hud.is_craft_open() and paused and _hud.craft_ingredients_text("bandagem").contains("Pano 1/1"),
					"painel visível=%s pausado=%s ingredientes='%s'" % [str(_hud.is_craft_open()), str(paused), _hud.craft_ingredients_text("bandagem")])
				var btn := _hud.craft_button_for("bandagem")
				btn.pressed.emit()
			if _frames == 15:
				_check("botão Criar do menu cria a bandagem (caminho de toque do jogador)",
					_player.inventory.count("bandagem") == 1 and _player.inventory.count("pano") == 0,
					"bandagens=%d panos=%d" % [_player.inventory.count("bandagem"), _player.inventory.count("pano")])
				# Kit de reparo: taco com durabilidade 15 (forçada) tem
				# que voltar a 30 e o kit ser consumido.
				_player.weapon_equipped = true
				_player.weapon_durability = 15
				var kit_ok: bool = _game.try_use_item("kit_reparo")
				_check("kit de reparo devolve +15 de durabilidade ao taco e é consumido",
					kit_ok and _player.weapon_durability == 30 and _player.inventory.count("kit_reparo") == 0 and _hud.toast_label.text == "Reparou o taco (+15)",
					"usou=%s dur 15 -> %d kits=%d toast='%s'" % [str(kit_ok), _player.weapon_durability, _player.inventory.count("kit_reparo"), _hud.toast_label.text])
				_hud.close_craft()
			if _frames >= 20:
				_check("fechar o menu de crafting despausa o jogo",
					not _hud.is_craft_open() and not paused,
					"painel visível=%s pausado=%s" % [str(_hud.is_craft_open()), str(paused)])
				_phase = 37
				_frames = 0
		37:
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.health = 2
				_player.hunger = 0.0
				_player.thirst = 100.0
				_player.health_changed.emit(2, 100)
			if _frames == 91:
				_check("morte por fome mostra a tela de morte com a causa",
					_player.dead and _hud.death_screen.visible and _hud.death_cause_text() == "Você morreu de fome.",
					"morto=%s tela=%s causa='%s'" % [str(_player.dead), str(_hud.death_screen.visible), _hud.death_cause_text()])
				_time_before = _dn.time_hours
			if _frames >= 151:
				_check("o ciclo dia/noite congela na tela de morte",
					_dn.time_hours == _time_before,
					"hora %.4f -> %.4f em 1,0 s morto" % [_time_before, _dn.time_hours])
				_phase = 38
				_frames = 0
		38:
			# Fase 3 — pulo: revive o jogador (a fase 37 o matou de
			# fome) e confere o botao PULAR + os clips de pulo.
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.dead = false
				_player.health = 100
				_player.hunger = 100.0
				_player.thirst = 100.0
				_player.global_position = Vector3(0, 0, 0)
				_player.velocity = Vector3.ZERO
				_hud.death_screen.visible = false
				_hud.pause_button.visible = true
			if _frames >= 10:
				var jb := _hud.jump_button
				var jr := jb.get_global_rect()
				var cr := _hud.collect_button.get_global_rect()
				var ar := _hud.attack_button.get_global_rect()
				_check("botão PULAR existe, visível, em português e sem sobrepor COLETAR/ATACAR",
					jb != null and jb.visible and jb.text == "PULAR" and jr.size.x >= 200.0 and jr.size.y >= 80.0 and jr.position.x > root.size.x * 0.5 and not jr.intersects(cr) and not jr.intersects(ar),
					"texto='%s' rect=%s (tela %s) coleta=%s ataque=%s" % [jb.text, str(jr), str(root.size), str(cr), str(ar)])
				_check("clips de pulo carregados (mocap Quaternius UAL CC0 retargetado)",
					_player.anim_jump_takeoff() == "Jump_Takeoff" and _player.anim_jump_air() == "Jump_Air" and _player.anim_jump_land() == "Jump_Land",
					"takeoff='%s' ar='%s' land='%s'" % [_player.anim_jump_takeoff(), _player.anim_jump_air(), _player.anim_jump_land()])
				_phase = 39
				_frames = 0
		39:
			# Pulo parado: sai do chao, pico ~1,05 m, aterrissa no mesmo
			# lugar; segundo pulo no ar nao sai (sem pulo duplo).
			if _frames == 1:
				_player.global_position = Vector3(0, 0, 0)
				_player.velocity = Vector3.ZERO
				_jump_y0 = _player.global_position.y
				_jump_ok = false
				_jump_double = false
				_jump_air_anim = ""
			if _frames == 8:
				_jump_ok = _game.try_jump()
			if _frames == 13:
				_jump_air_anim = _player.current_anim_name()
				_jump_double = _game.try_jump()
			if _frames >= 55:
				var peak := _player.jump_peak_rise()
				_check("pulo sai do chão e aterrissa (altura ~1,05 m e volta)",
					_jump_ok and peak > 0.8 and peak < 1.3 and _player.is_on_floor() and absf(_player.global_position.y - _jump_y0) < 0.1,
					"try_jump=%s pico=%.2f m (esperado 0,8..1,3) no chao=%s y=%.2f (inicio %.2f)" % [str(_jump_ok), peak, str(_player.is_on_floor()), _player.global_position.y, _jump_y0])
				_check("sem pulo duplo (try_jump no ar devolve false)",
					not _jump_double,
					"segundo try_jump no ar=%s" % str(_jump_double))
				_check("animação de pulo toca no ar (Jump_Takeoff/Jump_Air, mocap real)",
					_jump_air_anim == "Jump_Takeoff" or _jump_air_anim == "Jump_Air",
					"anim no ar='%s'" % _jump_air_anim)
				_phase = 40
				_frames = 0
		40:
			# Vault: janela norte da ruina 1 (x=-29,12, muro em z=-18,5,
			# peitoril 0,90 m, verga 2,10 m). Jogador a 0,8 m, correndo
			# para o sul, pula e atravessa para dentro da ruina.
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.global_position = Vector3(-29.12, 0, -19.3)
				_player.velocity = Vector3.ZERO
				_vault_jumped = false
				_vault_saw = false
				_vault_before = _player.vault_count()
				Input.action_press("move_left")
				Input.action_press("move_down")
			if not _vault_jumped and _frames >= 8:
				_game.try_jump()
				_vault_jumped = true
			if _player.is_vaulting():
				_vault_saw = true
			if _vault_saw and not _player.is_vaulting():
				Input.action_release("move_left")
				Input.action_release("move_down")
				_check("vault atravessa a janela (jogador passa para o outro lado)",
					_player.global_position.z > -17.5 and _player.is_on_floor() and _player.vault_count() > _vault_before and absf(_player.capsule_height() - 1.7) < 0.01,
					"z=%.2f (muro em -18,5; dentro > -17,5) no chao=%s vaults=%d capsula=%.2f m" % [_player.global_position.z, str(_player.is_on_floor()), _player.vault_count(), _player.capsule_height()])
				_phase = 41
				_frames = 0
			if _frames >= 240:
				Input.action_release("move_left")
				Input.action_release("move_down")
				_check("vault atravessa a janela (jogador passa para o outro lado)",
					false,
					"TIMEOUT 4 s: z=%.2f vaults=%d viu_vault=%s no chao=%s anim='%s'" % [_player.global_position.z, _player.vault_count(), str(_vault_saw), str(_player.is_on_floor()), _player.current_anim_name()])
				_phase = 41
				_frames = 0
		41:
			# Mantle: pilha de entulho (topo 0,40 m) achada no mapa.
			# Jogador a 2,5 m ao sul, andando para o norte: sobe em
			# cima dela em vez de ficar preso.
			# 1.2.0: com a câmera em terceira pessoa (yaw 0), só
			# "move_up" anda para o norte — na isométrica era
			# direita+cima (diagonal). Direção direta ao norte.
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				var pile := _find_mantle_pile()
				if pile == Vector3.INF:
					_check("subir em obstáculo baixo (jogador termina em cima do entulho)",
						false, "nenhuma pilha 0,40 m achada no mapa")
					_phase = 42
					_frames = 0
				else:
					_player.global_position = Vector3(pile.x, 0, pile.z + 2.5)
					_player.velocity = Vector3.ZERO
					_mantle_saw = false
					_mantle_y = 0.0
					_mantle_settle = 0
					_mantle_before = _player.mantle_count()
					Input.action_press("move_up")
			if _player.is_mantling():
				_mantle_saw = true
				_mantle_settle = 0
			elif _mantle_saw:
				# O mantle termina no meio do passo de física; o
				# is_on_floor() só assenta 1-2 frames depois. Espera
				# 5 frames antes de medir o chão (o mantle em si já
				# aconteceu: mantles=1 e y=0,30 no topo da pilha).
				_mantle_settle += 1
				if _mantle_settle >= 5:
					Input.action_release("move_up")
					_mantle_y = _player.global_position.y
					_check("subir em obstáculo baixo (jogador termina em cima do entulho)",
						_player.mantle_count() > _mantle_before and _player.is_on_floor() and _mantle_y > 0.15 and _mantle_y < 0.45,
						"mantles=%d y=%.2f (topo 0,40 -> origem 0,30) no chao=%s" % [_player.mantle_count(), _mantle_y, str(_player.is_on_floor())])
					_phase = 42
					_frames = 0
			if _frames >= 240:
				Input.action_release("move_up")
				_check("subir em obstáculo baixo (jogador termina em cima do entulho)",
					false,
					"TIMEOUT 4 s: pos=%s mantles=%d viu_mantle=%s no chao=%s" % [str(_player.global_position), _player.mantle_count(), str(_mantle_saw), str(_player.is_on_floor())])
				_phase = 42
				_frames = 0
		42:
			# Poste caido continua bloqueando: empurra perpendicular
			# por 1,5 s — para na borda, nunca sobe, sem vault/mantle.
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.global_position = Vector3(-16, 0, 4.5) - _pole_side * 3.0
				_player.velocity = Vector3.ZERO
			# 1.2.0: empurrão perpendicular ao poste, na direção
			# _pole_side (0,9636, 0, 0,2675). Com a câmera em
			# terceira pessoa (yaw 0), direita(0,96)+cima(0,27) dá
			# (0,96, 0, 0,27) — na isométrica era direita(0,49)+
			# baixo(0,87) pela mesma direção (a versão antiga aqui
			# andava para o lado e passava sem testar o poste).
				_col_before = _player.vault_count() + _player.mantle_count()
				_col_max_y = _player.global_position.y
				Input.action_press("move_right", 0.96)
				Input.action_press("move_up", 0.27)
			_col_max_y = maxf(_col_max_y, _player.global_position.y)
			if _frames >= 90:
				Input.action_release("move_right")
				Input.action_release("move_up")
				var side: float = (_player.global_position - Vector3(-16, 0, 4.5)).dot(_pole_side)
				_check("poste caído continua bloqueando (sem vault/mantle por cima)",
					side < -0.5 and _col_max_y < 0.1 and _player.vault_count() + _player.mantle_count() == _col_before,
					"lado=%.2f (borda -0,63) max_y=%.3f vaults+mantles=%d (antes %d)" % [side, _col_max_y, _player.vault_count() + _player.mantle_count(), _col_before])
				_phase = 43
				_frames = 0
		43:
			# Carro continua solido: jogador anda para o norte contra
			# o seda (-6, 0,5) e para na lataria, sem subir nem passar.
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.global_position = Vector3(-6, 0, 3.5)
				_player.velocity = Vector3.ZERO
			# 1.2.0: com a câmera em terceira pessoa (yaw 0), só
			# "move_up" anda para o norte (na isométrica era
			# direita+cima, diagonal, e o jogador deslizava pela
			# lateral do carro em vez de parar na lataria).
				_col_before = _player.vault_count() + _player.mantle_count()
				_col_max_y = _player.global_position.y
				Input.action_press("move_up")
			_col_max_y = maxf(_col_max_y, _player.global_position.y)
			if _frames >= 90:
				Input.action_release("move_up")
				_check("carro continua sólido (não atravessa nem sobe)",
					_player.global_position.z > 1.5 and _col_max_y < 0.1 and _player.vault_count() + _player.mantle_count() == _col_before,
					"z=%.2f (carro em 0,5; atravessar seria z<0,5) max_y=%.3f vaults+mantles=%d (antes %d)" % [_player.global_position.z, _col_max_y, _player.vault_count() + _player.mantle_count(), _col_before])
				_phase = 44
				_frames = 0
		44:
			# Parede solida continua bloqueando: trecho sem porta nem
			# janela da ruina 1 (x=-27,5, muro em z=-9,5).
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.global_position = Vector3(-27.5, 0, -7.0)
				_player.velocity = Vector3.ZERO
			# 1.2.0: com a câmera em terceira pessoa (yaw 0), só
			# "move_up" anda para o norte (na isométrica era
			# direita+cima, diagonal).
				_col_before = _player.vault_count() + _player.mantle_count()
				_col_max_y = _player.global_position.y
				Input.action_press("move_up")
			_col_max_y = maxf(_col_max_y, _player.global_position.y)
			if _frames >= 90:
				Input.action_release("move_up")
				_check("parede sólida continua bloqueando (sem vault/mantle)",
					_player.global_position.z > -9.6 and _col_max_y < 0.1 and _player.vault_count() + _player.mantle_count() == _col_before,
					"z=%.2f (muro em -9,5; atravessar seria z<-9,5) max_y=%.3f vaults+mantles=%d (antes %d)" % [_player.global_position.z, _col_max_y, _player.vault_count() + _player.mantle_count(), _col_before])
				_phase = 45
				_frames = 0
		45:
			# --- 1.2.0 (Fase 3): pegada do taco ---
			# Revive o jogador (fases anteriores podem tê-lo matado)
			# e equipa o taco; corre 1 s e amostra a direção do
			# barril ao longo do ciclo do Run. O barril é rígido na
			# mão e balança com o braço: aponta para baixo (~33°)
			# na frente do balanço e chega a ~95° (quase horizontal)
			# atrás, quando o braço está para trás e o taco fica
			# escondido atrás do corpo — nunca aponta para cima.
			# Na 1.1.0 ele ficava sempre 84-110° (horizontal/para
			# cima, flutuando atrás do ombro).
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.health = 100
				_player.dead = false
				_player.hunger = 100.0
				_player.thirst = 100.0
				_player.health_changed.emit(100, 100)
				# O taco quebrou na fase 30 e o kit da fase 36 só
				# restaurou os flags (sem re-anexar o modelo): força
				# o re-equip para o _bat_tilt existir de verdade.
				_player.weapon_equipped = false
				_player.equip_weapon()
				_bat_worst_dot = 1.0
				_bat_best_dot = -1.0
				Input.action_press("move_up")
			if _frames >= 5 and _frames <= 60 and _frames % 5 == 0:
				var d := _bat_barrel_dot()
				_bat_worst_dot = minf(_bat_worst_dot, d)
				_bat_best_dot = maxf(_bat_best_dot, d)
			if _frames >= 65:
				Input.action_release("move_up")
				_check("taco segurado certo correndo (barril para baixo na frente, nunca para cima)",
					_bat_best_dot > 0.64 and _bat_worst_dot > -0.25,
					"melhor dot=%.2f (min 0,64 = 50° da vertical; 1.1.0: 0,10, sempre horizontal) pior dot=%.2f (min -0,25 = 104°; 1.1.0: -0,34, 110° para cima)" % [_bat_best_dot, _bat_worst_dot])
				_phase = 46
				_frames = 0
		46:
			# --- 1.2.0 (Fase 3): arco do golpe ---
			# O golpe é o clip Swing (0,53 s). Amostra a ponta do
			# barril a cada ~0,13 s: ela tem que varrer um arco de
			# verdade (extensão > 0,8 m) e passar na frente do
			# jogador no instante do golpe (0,27 s). Antes o taco
			# "teleportava" (pivot procedural, sem arco real).
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_swing_tips.clear()
				_game.try_attack()
			if _frames in [1, 9, 17, 25, 33]:
				_swing_tips.append(_bat_tip_pos())
			if _frames >= 35:
				var ext := 0.0
				for i in range(_swing_tips.size()):
					for j in range(i + 1, _swing_tips.size()):
						ext = maxf(ext, (_swing_tips[i] as Vector3).distance_to(_swing_tips[j] as Vector3))
				var hit_fwd := 0.0
				if _swing_tips.size() >= 3:
					var to_hit: Vector3 = (_swing_tips[2] as Vector3) - _player.global_position
					to_hit.y = 0.0
					hit_fwd = to_hit.normalized().dot(_player.facing_dir())
				_check("golpe varre um arco de verdade (ponta do taco se move)",
					ext > 0.8,
					"extensão do arco=%.2f m (min 0,80); amostras=%s" % [ext, str(_swing_tips)])
				_check("ponta do taco passa na frente no instante do golpe (0,27 s)",
					hit_fwd > 0.2,
					"dot com a frente=%.2f (min 0,20) no instante do golpe" % hit_fwd)
				_phase = 47
				_frames = 0
		47:
			# --- 1.2.0 (Fase 3): avanço (lunge) do zumbi ---
			# Zumbi a 1,5 m (dentro do alcance 1,6 m): ele ataca e
			# tem que avançar em direção ao jogador durante a
			# janela do golpe (0,45 s), sem atravessá-lo (para a
			# 0,6 m). Antes ele ficava parado ao lado do jogador.
			if _frames == 1:
				_zw = _game.zombies[1]
				_zw.global_position = _player.global_position + Vector3(1.5, 0, 0)
				_zw.velocity = Vector3.ZERO
				_lunge_start_dist = _zw.global_position.distance_to(_player.global_position)
			if _frames >= 30:
				var d := _zw.global_position.distance_to(_player.global_position)
				_check("zumbi avança (lunge) ao atacar, sem atravessar o jogador",
					d < _lunge_start_dist - 0.15 and d >= 0.5,
					"dist %.2f -> %.2f m em 0,5 s (lunge ~0,35 m; min 0,50 m)" % [_lunge_start_dist, d])
				_phase = 48
				_frames = 0
		48:
			# --- 1.2.0 (Fase 3): flinch do jogador ---
			# Dano de zumbi toca o clip Hit (0,33 s). Dano de
			# fome/sede NÃO toca (não testado aqui — o take_damage
			# sem flag mantém o comportamento antigo).
			if _frames == 1:
				for z in _game.zombies:
					if is_instance_valid(z):
						z.global_position = _player.global_position + Vector3(25, 0, 0)
						z.velocity = Vector3.ZERO
				_player.health = 100
				_player.health_changed.emit(100, 100)
				_hp_before_attack = _player.health
				_player.take_damage(10, true)
			if _frames == 3:
				_check("jogador reage ao dano de zumbi (flinch, clip Hit)",
					_player.current_anim_name().to_lower().contains("hit") and _player.health == _hp_before_attack - 10,
					"anim='%s' vida %d -> %d (antes: sem reação, continuava correndo)" % [_player.current_anim_name(), _hp_before_attack, _player.health])
				_finish()
				return true
	return false

## Fase 3 — acha uma pilha de entulho/sucata (caixa de colisao
## 1,0x0,40x1,0 m) num dos 10 pontos de entulho do mapa, para o teste
## de mantle. Devolve Vector3.INF se nao achar nenhuma.
func _find_mantle_pile() -> Vector3:
	var map: Node = _game.get_node("Map")
	var spots: Array[Vector2] = [Vector2(-4, 12), Vector2(16, -8), Vector2(-30, -2),
		Vector2(6, -14), Vector2(30, 6), Vector2(-16, 28), Vector2(12, 34),
		Vector2(-36, -28), Vector2(36, 24), Vector2(0, -36)]
	for body in map.get_children():
		if not (body is StaticBody3D):
			continue
		var kids := body.get_children()
		if kids.size() != 1 or not (kids[0] is CollisionShape3D):
			continue
		var sh := (kids[0] as CollisionShape3D).shape
		if not (sh is BoxShape3D):
			continue
		var bs := sh as BoxShape3D
		if absf(bs.size.y - 0.4) > 0.01 or absf(bs.size.x - bs.size.z) > 0.01:
			continue
		if bs.size.x < 0.8 or bs.size.x > 1.3:
			continue
		var p := Vector2(body.global_position.x, body.global_position.z)
		for s in spots:
			if p.distance_to(s) < 1.2:
				return Vector3(body.global_position.x, 0.0, body.global_position.z)
	return Vector3.INF

## Botão USAR da linha da mochila cujo rótulo contém o nome do item.
func _find_use_button(item_label: String) -> Button:
	for row in _hud.inventory_rows.get_children():
		var kids: Array[Node] = row.get_children()
		if kids.size() >= 3 and kids[1] is Label and (kids[1] as Label).text.contains(item_label):
			if kids[2] is Button:
				return kids[2] as Button
	return null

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

## Personagem v5: 52 ossos, 14 meshes, clips com nomes e durações
## idênticos à v4 (a v5 só suavizou os keys e deu movimento ao Idle).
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
	# Duracoes no Godot = nº de frames / 30 (o import soma 1 frame ao
	# fim: Run 29 keys -> 0,9667, nao 0,9333). Ver tools/len_probe.
	var want := {"Idle": 2.0, "Run": 0.967, "Walk": 1.367, "Swing": 0.567, "Hit": 0.367}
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
		["res://models/characters/player.glb", "Walk", 1.367],
		["res://models/characters/player.glb", "Run", 0.967],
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


## 1.1.0 FLUIDEZ — Idle com movimento secundário de verdade: o quadril
## respira (track de posição do Hips varia >= 4 mm) e as mãos se movem
## (>= 5 mm entre t=0 e t=1 s). Na v4 o Idle era uma estátua: quadril,
## braços, cabeça e joelhos constantes, só a coluna respirava 2,3°.
func _check_idle_secondary() -> bool:
	var packed: PackedScene = load("res://models/characters/player.glb")
	var inst: Node = packed.instantiate()
	root.add_child(inst)
	var anim := _find_anim_player(inst)
	var a: Animation = anim.get_animation("Idle")
	var bob := 0.0
	for ti in range(a.get_track_count()):
		var p := str(a.track_get_path(ti))
		if p.contains("Hips") and a.track_get_type(ti) == Animation.TYPE_POSITION_3D:
			var mn := 999.0
			var mx := -999.0
			for ki in range(a.track_get_key_count(ti)):
				var v: Vector3 = a.track_get_key_value(ti, ki)
				mn = minf(mn, v.y)
				mx = maxf(mx, v.y)
			bob = mx - mn
	inst.queue_free()
	var h0 := _hand_rel("res://models/characters/player.glb", "Idle", 0.0)
	var h1 := _hand_rel("res://models/characters/player.glb", "Idle", 1.0)
	var hand_move: float = (h1[0] as Vector3).distance_to(h0[0] as Vector3)
	print("IDLE_SEC bob quadril=%.4f m (min 0,004) | mão esq move=%.4f m (min 0,005)" % [bob, hand_move])
	return bob >= 0.004 and hand_move >= 0.005

## 1.1.0 FLUIDEZ — o loop fecha: a pose dos pés em t=len tem que ser
## quase a mesma de t=0 (salto < 2 cm). Compara as PONTAS do ciclo
## (não t=eps vs t=len-eps: essas duas ficam 2*eps apartadas no ciclo
## e o pé corre ~10 cm nesse intervalo — falso positivo medido).
## Usa o mesmo padrão de _hand_rel (seek dentro de _process).
func _foot_rel(path: String, clip: String, t: float) -> Array:
	var packed: PackedScene = load(path)
	var inst: Node3D = packed.instantiate()
	root.add_child(inst)
	var skel := _find_skeleton(inst)
	var anim := _find_anim_player(inst)
	# loop NONE no recurso: sem isso o seek(len) volta para t=0 por
	# construção (LOOP_LINEAR do runtime) e o cheque não mede nada.
	anim.get_animation(clip).loop_mode = Animation.LOOP_NONE
	anim.play(clip)
	anim.speed_scale = 0.0
	anim.seek(t, true)
	var hip := skel.get_bone_global_pose(skel.find_bone("mixamorig_Hips")).origin
	var lf := skel.get_bone_global_pose(skel.find_bone("mixamorig_LeftFoot")).origin - hip
	var rf := skel.get_bone_global_pose(skel.find_bone("mixamorig_RightFoot")).origin - hip
	inst.queue_free()
	return [lf, rf]

func _check_loop_closure() -> bool:
	var worst := 0.0
	for spec in [
		["res://models/characters/player.glb", "Run", 0.967],
		["res://models/characters/zombie_male.glb", "Walk_Shamble", 2.267],
	]:
		var f0 := _foot_rel(spec[0], spec[1], 0.0)
		var f1 := _foot_rel(spec[0], spec[1], spec[2])
		for i in range(2):
			worst = maxf(worst, (f1[i] as Vector3).distance_to(f0[i] as Vector3))
	print("LOOP_CLOSE pior salto de pé=%.4f m (max 0,02)" % worst)
	return worst < 0.02

## 1.2.0 (Fase 3) — direção do barril do taco no mundo (o GLB tem o
## barril em +Y, 0,86 m). dot com BAIXO: 1,0 = barril para baixo,
## 0 = horizontal, <0 = para cima. Na 1.1.0 o barril ficava a
## 84-110° da vertical (dot 0,10..-0,34) — flutuando atrás do ombro.
func _bat_barrel_dot() -> float:
	var tilt: Node3D = _player.get("_bat_tilt")
	if tilt == null:
		return -1.0
	var bat: Node3D = null
	for c in tilt.get_children():
		if c is Node3D:
			bat = c
	if bat == null:
		return -1.0
	var dir: Vector3 = (bat.global_transform.basis.y).normalized()
	return dir.dot(Vector3.DOWN)

## 1.2.0 (Fase 3) — ponta do barril no mundo (para o arco do golpe).
func _bat_tip_pos() -> Vector3:
	var tilt: Node3D = _player.get("_bat_tilt")
	if tilt == null:
		return Vector3.ZERO
	var bat: Node3D = null
	for c in tilt.get_children():
		if c is Node3D:
			bat = c
	if bat == null:
		return Vector3.ZERO
	return bat.global_transform * Vector3(0, 0.86, 0)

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

## Fase 2 — coleta: cada item tem um modelo GLB carregado (não uma
## primitiva lisa), é um Area3D com layer 0 (nunca bloqueia jogador ou
## zumbi) e tem o raio de coleta de 2,0 m.
func _check_items() -> bool:
	var types := {}
	for item in _game.items:
		if item is PickupItem:
			types[item.item_type] = int(types.get(item.item_type, 0)) + 1
			if item.collision_layer != 0:
				print("ITEM FAIL %s: collision_layer=%d (tem que ser 0)" % [item.item_type, item.collision_layer])
				return false
			if absf(PickupItem.PICKUP_RADIUS - 2.0) > 0.001:
				print("ITEM FAIL: PICKUP_RADIUS=%.2f (tem que ser 2,0)" % PickupItem.PICKUP_RADIUS)
				return false
			var visual: Node = null
			for c in item.get_children():
				if c is Node3D and not (c is CollisionShape3D):
					visual = c
			if visual == null:
				print("ITEM FAIL %s: sem nó visual" % item.item_type)
				return false
			var mi := _find_mesh(visual)
			if mi == null or mi.mesh is BoxMesh:
				print("ITEM FAIL %s: sem mesh de GLB" % item.item_type)
				return false
	print("ITEMS tipos=%s" % str(types))
	return types.size() == 8 and _game.items.size() == 26

## Fase 2 — recursos gratuitos: os 7 icones CC-BY (game-icons.net) tem
## que existir e carregar como textura, e o som de coleta tem que ser o
## Coin01 CC0 (0,5 s), nao o blip sintetizado antigo (0,28 s).
func _check_pickup_assets() -> bool:
	for t in Inventory.DISPLAY_ORDER:
		var tex := load("res://assets/icons/%s.svg" % t) as Texture2D
		if tex == null:
			print("ASSET FAIL icone %s: nao carrega" % t)
			return false
	var snd := load("res://audio/pickup.wav") as AudioStreamWAV
	if snd == null:
		print("ASSET FAIL pickup.wav: nao carrega")
		return false
	var dur: float = snd.get_length()
	print("ASSETS icones=7 pickup_dur=%.2f s" % dur)
	return dur > 0.4 and dur < 0.6
