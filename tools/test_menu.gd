extends SceneTree

## Teste headless do menu principal. Roda com:
##   godot --headless --fixed-fps 60 --path . -s tools/test_menu.gd
## Cada item imprime PASS/FAIL com números. Sai com código 0 se tudo passar.
## NÃO testa o botão Sair de verdade (fecharia o teste): só verifica que
## existe e que o handler _on_quit_pressed existe.

var _results: Array = []
var _phase := 0
var _frames := 0
var _menu: Node = null
var _cam_pos_1 := Vector3.ZERO

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	# Troca de cena de verdade (não add_child manual), para o fluxo
	# menu -> jogo -> menu se comportar como no jogo real.
	change_scene_to_file("res://scenes/menu.tscn")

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

func _find_button(node: Node, text: String) -> Button:
	for c in node.get_children():
		if c is Button and (c as Button).text == text:
			return c
		var found := _find_button(c, text)
		if found != null:
			return found
	return null

func _rects_inside_viewport(node: Node) -> bool:
	var vp: Vector2 = Vector2(root.size)
	for c in node.get_children():
		if c is Button:
			var r := (c as Button).get_global_rect()
			if r.position.x < -1 or r.position.y < -1 or r.end.x > vp.x + 1 or r.end.y > vp.y + 1:
				return false
		if not _rects_inside_viewport(c):
			return false
	return true

func _process(_delta: float) -> bool:
	_frames += 1
	match _phase:
		0:
			if _frames >= 2:
				root.size = Vector2i(1280, 720)
				_menu = current_scene
				_phase = 1
				_frames = 0
		1:
			if _frames >= 5:
				_check("cena do menu carrega sem erros", _menu != null and _menu.name == "Menu", "menu=%s" % str(_menu != null))
				var ok_buttons := _menu.play_button != null and _menu.how_button != null \
					and _menu.settings_button != null and _menu.quit_button != null
				_check("4 botões do menu existem", ok_buttons,
					"jogar=%s como=%s config=%s sair=%s" % [
						str(_menu.play_button != null), str(_menu.how_button != null),
						str(_menu.settings_button != null), str(_menu.quit_button != null)])
				_check("tag ZUMBI-A1 no menu", _menu.tag_label != null and _menu.tag_label.text == "ZUMBI-A1",
					"texto='%s'" % ("" if _menu.tag_label == null else _menu.tag_label.text))
				# Fase 3 (1.2.0) — menu em terceira pessoa: jogador
				# parado no centro do mapa, câmera orbitando por trás
				# dele a 5,5 m (antes: órbita a 24 m olhando de cima).
				var showcase: Node = _menu.get_node_or_null("ShowcasePlayer")
				var cam_m: Camera3D = _menu.get_node("Camera3D")
				var pivot_m := Vector3(0, 1.6, 0)
				if showcase != null:
					pivot_m = (showcase as Node3D).global_position + Vector3(0, 1.6, 0)
				_check("menu mostra o jogador parado em terceira pessoa (órbita a 5,5 m)",
					showcase != null and cam_m.global_position.distance_to(pivot_m) > 5.0 and cam_m.global_position.distance_to(pivot_m) < 6.0,
					"showcase=%s dist câmera–jogador=%.2f m" % [str(showcase != null), cam_m.global_position.distance_to(pivot_m)])
				_check("título é arte (TextureRect com PNG)", _menu.title_texture != null and _menu.title_texture.texture != null,
					"texture=%s" % str(_menu.title_texture.texture if _menu.title_texture != null else null))
				_check("layout cabe em 1280x720", _rects_inside_viewport(_menu),
					"viewport=%s" % str(Vector2(root.size)))
				_cam_pos_1 = _menu.get_node("Camera3D").global_position
				_phase = 2
				_frames = 0
		2:
			if _frames >= 30:
				var cam2: Vector3 = _menu.get_node("Camera3D").global_position
				# Fase 3 (1.2.0): órbita a 5,5 m e 0,05 rad/s desloca
				# ~0,14 m em 0,5 s (antes, a 24 m, eram ~0,6 m) — o
				# limite antigo de 0,5 m não vale mais para a órbita
				# em terceira pessoa.
				_check("câmera passeia pelo mapa (fundo vivo)",
					cam2.distance_to(_cam_pos_1) > 0.1,
					"deslocamento=%.2f m em 0.5 s (órbita 5,5 m a 0,05 rad/s)" % cam2.distance_to(_cam_pos_1))
				root.size = Vector2i(1920, 864)
				_phase = 3
				_frames = 0
		3:
			if _frames >= 5:
				var vp: Vector2 = Vector2(root.size)
				_check("layout cabe em 1920x864", _rects_inside_viewport(_menu),
					"viewport=%s" % str(vp))
				_menu.how_button.emit_signal("pressed")
				_phase = 4
				_frames = 0
		4:
			if _frames >= 3:
				_check("Como Jogar abre o painel", _menu.how_panel.visible, "visible=%s" % str(_menu.how_panel.visible))
				var back := _find_button(_menu.how_panel, "VOLTAR")
				_check("painel Como Jogar tem botão Voltar", back != null, "back=%s" % str(back != null))
				if back != null:
					back.emit_signal("pressed")
				_phase = 5
				_frames = 0
		5:
			if _frames >= 3:
				_check("Voltar fecha o painel Como Jogar", not _menu.how_panel.visible,
					"visible=%s" % str(_menu.how_panel.visible))
				_menu.settings_button.emit_signal("pressed")
				_phase = 6
				_frames = 0
		6:
			if _frames >= 3:
				_check("Configurações abre o painel", _menu.settings_panel.visible,
					"visible=%s" % str(_menu.settings_panel.visible))
				_menu.music_slider.value = 30.0
				_menu.sfx_slider.value = 50.0
				_menu.vibration_check.button_pressed = false
				_phase = 7
				_frames = 0
		7:
			if _frames >= 3:
				var reloaded := UserSettings.load_settings()
				_check("volume da música persiste em save", absf(reloaded.music_volume - 0.3) < 0.01,
					"music_volume=%.2f" % reloaded.music_volume)
				_check("volume dos efeitos persiste em save", absf(reloaded.sfx_volume - 0.5) < 0.01,
					"sfx_volume=%.2f" % reloaded.sfx_volume)
				_check("vibração persiste em save", reloaded.vibration == false,
					"vibration=%s" % str(reloaded.vibration))
				var music_db: float = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
				_check("volume da música afeta o bus de áudio", absf(music_db - linear_to_db(0.3)) < 0.5,
					"bus Music=%.1f dB (esperado %.1f)" % [music_db, linear_to_db(0.3)])
				# Restaura os padrões para não sujar o save do jogador.
				UserSettings.current().reset_defaults()
				UserSettings.current().apply()
				_menu.play_button.emit_signal("pressed")
				_phase = 8
				_frames = 0
		8:
			# 1.0.3: a transicao agora e assincrona (pre-carrega a cena
			# do jogo em thread e so troca quando esta pronta; com
			# --fixed-fps o load em thread morre de fome e o menu usa
			# o fallback sincrono apos 2 s). Espera ate 300 frames
			# (5 s de tempo de jogo) em vez de um prazo fixo de 45.
			if current_scene != null and current_scene.name == "Game":
				_check("Jogar entra no jogo (transição com fade)", true,
					"current_scene=Game após %d frames (preload/fallback)" % _frames)
				var hud: Hud = current_scene.get_node("HUD")
				hud.pause_button.emit_signal("pressed")
				_phase = 9
				_frames = 0
			elif _frames >= 300:
				_check("Jogar entra no jogo (transição com fade)", false,
					"current_scene=%s após 300 frames" % ("" if current_scene == null else current_scene.name))
				_finish()
				return true
		9:
			if _frames >= 3:
				var hud: Hud = current_scene.get_node("HUD")
				_check("pausa congela o jogo e mostra o painel", paused and hud.pause_panel.visible,
					"paused=%s painel=%s" % [str(paused), str(hud.pause_panel.visible)])
				var resume := _find_button(hud.pause_panel, "Continuar")
				_check("pausa tem botão Continuar", resume != null, "resume=%s" % str(resume != null))
				if resume != null:
					resume.emit_signal("pressed")
				_phase = 10
				_frames = 0
		10:
			if _frames >= 3:
				var hud: Hud = current_scene.get_node("HUD")
				_check("Continuar retoma o jogo", not paused and not hud.pause_panel.visible,
					"paused=%s painel=%s" % [str(paused), str(hud.pause_panel.visible)])
				var player: Player = current_scene.get_node("Player")
				player.take_damage(999)
				_phase = 11
				_frames = 0
		11:
			if _frames >= 3:
				var hud: Hud = current_scene.get_node("HUD")
				_check("morte mostra a tela de morte", hud.death_screen.visible,
					"visible=%s" % str(hud.death_screen.visible))
				var to_menu := _find_button(hud.death_screen, "Menu principal")
				_check("morte tem botão Menu principal", to_menu != null, "btn=%s" % str(to_menu != null))
				if to_menu != null:
					to_menu.emit_signal("pressed")
				_phase = 12
				_frames = 0
		12:
			if _frames >= 45:
				_check("morte volta ao menu principal", current_scene != null and current_scene.name == "Menu",
					"current_scene=%s" % ("" if current_scene == null else current_scene.name))
				if current_scene != null and current_scene.name == "Menu":
					_check("botão Sair existe com handler (não testado: fecharia o teste)",
						current_scene.quit_button != null and current_scene.has_method("_on_quit_pressed"),
						"quit=%s handler=%s" % [str(current_scene.quit_button != null), str(current_scene.has_method("_on_quit_pressed"))])
				_finish()
				return true
	return false
