## Captura em video (Xvfb) das provas de pulo / vault / mantle da Fase 3.
##
## Uso:
##   godot --headless --fixed-fps 60 --path . -s tools/shot_pulo.gd [-- <fase_inicial> <fase_final>]
## Fases: 0 = A pulo parado, 1 = B pulo correndo, 2 = C vault pela janela,
##        3 = D subir no entulho. Padrao: 0..3 (todas).
## Saida: /tmp/pulo_<tag>_fNNN.png (1280x720, a partir do frame 5 de cada fase).
## Montagem: ffmpeg -framerate 60 -start_number 5 -i pulo_<tag>_f%03d.png ...
## (ver RELATORIO.md da fase). Nao faz parte do jogo — so captura.
extends SceneTree

var _game: Node = null
var _player: Player = null
var _hud: Hud = null
var _phase := 0
var _end_phase := 3
var _frames := 0
var _tag := ""
var _budget := 0
var _jumped := false
var _saw_vault := false
var _saw_mantle := false
var _pile := Vector3.INF

const TAGS := ["A_pulo_parado", "B_pulo_correndo", "C_vault", "D_mantle"]
const BUDGETS := [70, 75, 90, 120]

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 1:
		_phase = clampi(int(args[0]), 0, 3)
	if args.size() >= 2:
		_end_phase = clampi(int(args[1]), _phase, 3)
	# O jogo e carregado aqui, independente da fase inicial (antes o
	# _game so era criado no caso da fase 0 e comecar na fase 3 dava Nil).
	var packed: PackedScene = load("res://scenes/game.tscn")
	_game = packed.instantiate()
	root.add_child(_game)
	_player = _game.get_node("Player")
	_hud = _game.get_node("HUD")
	_setup_phase()

func _setup_phase() -> void:
	_tag = TAGS[_phase]
	_budget = BUDGETS[_phase]
	_frames = 0
	_jumped = false
	_saw_vault = false
	_saw_mantle = false
	for z in _game.zombies:
		if is_instance_valid(z):
			z.global_position = _player.global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
	_player.dead = false
	_player.health = 100
	_player.hunger = 100.0
	_player.thirst = 100.0
	_player.velocity = Vector3.ZERO
	# death_screen/pause_button sao @onready no HUD e podem ainda ser Nil
	# no _initialize (o _ready do jogo ainda nao rodou) — proteger.
	if _hud.death_screen != null:
		_hud.death_screen.visible = false
	if _hud.pause_button != null:
		_hud.pause_button.visible = true
	match _phase:
		0:
			# A: pulo parado no meio da rua.
			_player.global_position = Vector3(0, 0, 0)
		1:
			# B: correndo para o sul e pulando no meio da corrida.
			_player.global_position = Vector3(0, 0, -6)
			Input.action_press("move_left")
			Input.action_press("move_down")
		2:
			# C: vault na janela norte da ruina 1 (x=-29,12, muro z=-18,5,
			# peitoril 0,90 m). Jogador a 0,8 m, correndo para o sul.
			_player.global_position = Vector3(-29.12, 0, -19.3)
			Input.action_press("move_left")
			Input.action_press("move_down")
		3:
			# D: mantle na pilha de entulho (topo 0,40 m); jogador a 2,5 m
			# ao sul, andando para o norte.
			_pile = _find_mantle_pile()
			_player.global_position = Vector3(_pile.x, 0, _pile.z + 2.5)
			Input.action_press("move_right")
			Input.action_press("move_up")
			print("PULO D pilha=%s" % str(_pile))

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

func _process(_delta: float) -> bool:
	_frames += 1
	# Acoes por fase.
	match _phase:
		0:
			if _frames == 8:
				_game.try_jump()
				_jumped = true
			if _frames == 30:
				print("PULO A pico=%.2f m" % _player.jump_peak_rise())
		1:
			if _frames == 8:
				_game.try_jump()
				_jumped = true
		2:
			if not _jumped and _frames >= 8:
				_game.try_jump()
				_jumped = true
			if _player.is_vaulting():
				_saw_vault = true
			if _frames == 30 and _saw_vault:
				print("PULO C vault=true pos=%s" % str(_player.global_position))
		3:
			if _frames == 60:
				print("PULO D contra o entulho t=60 pos=%s mantle=%s" % [str(_player.global_position), str(_player.is_mantling())])
			if _player.is_mantling():
				_saw_mantle = true
			if _frames == 90:
				print("PULO D em cima? t=90 pos=%s no_chao=%s mantles=%d" % [str(_player.global_position), str(_player.is_on_floor()), _player.mantle_count()])
	# Captura do frame.
	if _frames >= 5:
		var img := root.get_texture().get_image()
		img.save_png("/tmp/pulo_%s_f%03d.png" % [_tag, _frames])
	# Fim da fase: orcamento de frames ou acao concluida + aterrissagem.
	var done := _frames >= _budget
	if _phase == 2 and _saw_vault and not _player.is_vaulting() and _player.is_on_floor() and _frames >= 65:
		done = true
		print("PULO C fim: pos=%s vaults=%d" % [str(_player.global_position), _player.vault_count()])
	if done:
		Input.action_release("move_left")
		Input.action_release("move_down")
		Input.action_release("move_right")
		Input.action_release("move_up")
		if _phase >= _end_phase:
			print("PULO_DONE")
			quit()
			return true
		_phase += 1
		_setup_phase()
	return false
