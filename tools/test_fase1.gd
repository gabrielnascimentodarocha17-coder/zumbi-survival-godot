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
			if _frames >= 3:
				var hp_before: int = _player.health
				_player.take_damage(10)
				_check("HUD atualiza vida ao receber dano", int(_hud.health_bar.value) == hp_before - 10,
					"vida %d -> %d, barra=%d" % [hp_before, _player.health, int(_hud.health_bar.value)])
				_phase = 6
				_frames = 0
		6:
			if _frames >= 3:
				_player.take_damage(999)
				_check("morte mostra tela de reinício", _hud.death_screen.visible,
					"death_screen.visible=%s" % str(_hud.death_screen.visible))
				_finish()
				return true
	return false
