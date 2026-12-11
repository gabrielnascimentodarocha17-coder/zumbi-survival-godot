extends Node3D

## Menu principal — Sobrevivência Zumbi, Fase 1.
## Fundo VIVO: o próprio mapa 3D do jogo com câmera lenta passeando
## pelas ruínas, neblina e poeira flutuando. Nunca tela preta.
## UI em português, landscape, botões grandes para toque.

const GAME_SCENE := "res://scenes/game.tscn"

var settings: UserSettings

var play_button: Button
var how_button: Button
var settings_button: Button
var quit_button: Button
var how_panel: Control
var settings_panel: Control
var music_slider: HSlider
var sfx_slider: HSlider
var music_value_label: Label
var sfx_value_label: Label
var vibration_check: CheckButton
var title_texture: TextureRect
var tag_label: Label

var _cam: Camera3D
var _angle := 0.6
## Fase 3 (1.2.0) — menu em terceira pessoa: o jogador parado no
## meio do mapa, com a câmera orbitando por trás dele (5,5 m, pitch
## 16°), como no jogo. Antes a câmera orbitava a 24 m de altura
## olhando o mapa de cima (fundo isométrico).
var _showcase: Node3D = null
const MENU_CAM_DISTANCE := 5.5
const MENU_CAM_PITCH_DEG := 16.0
const MENU_PIVOT_HEIGHT := 1.6
var _fade: ColorRect
var _loading_label: Label
var _click: AudioStreamPlayer
var _music: AudioStreamPlayer
var _navigating := false
## Cena do jogo pre-carregada em thread (ver _on_play_pressed).
var _game_packed: PackedScene = null
var _fade_started := false
## Tempo esperando o pre-carregamento; acima de 2 s, desiste dele e
## troca de cena pelo caminho sincrono (fallback).
var _load_wait := 0.0
var _use_sync_fallback := false

func _ready() -> void:
	settings = UserSettings.current()
	settings.apply()
	_cam = $Camera3D
	_build_showcase_player()
	_build_dust()
	_build_audio()
	_build_ui()
	_fade_in()

## Jogador parado no centro do mapa (o mesmo modelo do jogo, em Idle)
## para a câmera do menu orbitar por trás dele, em terceira pessoa.
func _build_showcase_player() -> void:
	_showcase = CharacterFactory.build_character("player")
	_showcase.name = "ShowcasePlayer"
	_showcase.position = Vector3(0, 0, 0)
	add_child(_showcase)
	var anim := CharacterFactory.find_anim_player(_showcase)
	if anim != null:
		for anim_name in anim.get_animation_list():
			if "idle" in anim_name.to_lower():
				anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
				anim.play(anim_name)
				break

func _process(delta: float) -> void:
	# Órbita lenta em terceira pessoa por trás do jogador parado:
	# a câmera gira ao redor dele (5,5 m, pitch 16°), mostrando as
	# ruínas ao fundo por cima do ombro dele — a mesma visão do jogo.
	_angle += delta * 0.05
	var pivot := Vector3(0, MENU_PIVOT_HEIGHT, 0)
	if _showcase != null:
		pivot = _showcase.global_position + Vector3(0, MENU_PIVOT_HEIGHT, 0)
	var p := deg_to_rad(MENU_CAM_PITCH_DEG)
	var back := Vector3(sin(_angle), 0.0, cos(_angle))
	_cam.global_position = pivot + back * (cos(p) * MENU_CAM_DISTANCE) + Vector3(0, sin(p) * MENU_CAM_DISTANCE, 0)
	_cam.look_at(pivot, Vector3.UP)
	# Espera o pre-carregamento da cena do jogo terminar (ver
	# _on_play_pressed): enquanto carrega, o menu continua visivel
	# com "Carregando..." -- nada de tela preta durante o load.
	if _navigating and _game_packed == null and not _fade_started:
		_load_wait += delta
		var status := ResourceLoader.load_threaded_get_status(GAME_SCENE)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			_game_packed = ResourceLoader.load_threaded_get(GAME_SCENE)
			_fade_started = true
			var tw := create_tween()
			tw.tween_property(_fade, "modulate:a", 1.0, 0.25)
			tw.tween_callback(_go_game)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or _load_wait > 2.0:
			# Fallback sincrono: o load em thread falhou ou nao
			# terminou em 2 s. Acontece com --fixed-fps nos testes
			# headless (o loop principal gira a 100% de CPU e mata de
			# fome a thread de load: status fica 1 para sempre);
			# no celular o preload normal termina antes dos 2 s.
			# O load() sincrono funciona mesmo com o request em
			# thread pendente (verificado: 77 ms).
			_use_sync_fallback = true
			_fade_started = true
			var tw2 := create_tween()
			tw2.tween_property(_fade, "modulate:a", 1.0, 0.25)
			tw2.tween_callback(_go_game)

# ---------------------------------------------------------------- fundo 3D

func _build_dust() -> void:
	var dust := GPUParticles3D.new()
	dust.amount = 80
	dust.lifetime = 7.0
	dust.preprocess = 7.0
	dust.explosiveness = 0.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(1, 0.15, 0.3)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.2
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.05
	pm.scale_max = 0.14
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(38, 4, 38)
	dust.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.9, 0.8, 0.6, 0.22)
	mat.albedo_texture = load("res://assets/dust.png")
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	dust.draw_pass_1 = quad
	dust.position = Vector3(0, 3, 0)
	add_child(dust)

# ---------------------------------------------------------------- áudio

func _build_audio() -> void:
	_click = AudioStreamPlayer.new()
	_click.bus = "SFX"
	_click.stream = load("res://audio/click.wav")
	add_child(_click)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = -6.0
	var wav := load("res://audio/ambient.wav") as AudioStreamWAV
	if wav != null:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / 2 # 16-bit mono: 2 bytes por amostra
		_music.stream = wav
	add_child(_music)
	if _music.stream != null:
		_music.play()

func _play_click() -> void:
	if _click.stream != null:
		_click.play()
	UserSettings.vibrate(15)

# ---------------------------------------------------------------- UI

func _panel_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.04, 0.045, 0.82)
	s.corner_radius_top_left = 0
	s.corner_radius_bottom_left = 0
	s.corner_radius_top_right = 16
	s.corner_radius_bottom_right = 16
	s.border_width_right = 3
	s.border_color = Color(0.78, 0.35, 0.08)
	return s

func _modal_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.07, 0.06, 0.055, 0.97)
	s.set_corner_radius_all(14)
	s.border_width_left = 3
	s.border_width_right = 3
	s.border_width_top = 3
	s.border_width_bottom = 3
	s.border_color = Color(0.85, 0.42, 0.1)
	s.content_margin_left = 28
	s.content_margin_right = 28
	s.content_margin_top = 24
	s.content_margin_bottom = 24
	return s

func _button_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(10)
	s.border_width_left = 3
	s.border_width_right = 3
	s.border_width_top = 3
	s.border_width_bottom = 3
	s.border_color = border
	s.content_margin_left = 16
	s.content_margin_right = 16
	return s

func _make_button(text: String, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(420, 72)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(1, 0.9, 0.75))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1))
	if primary:
		b.add_theme_stylebox_override("normal", _button_style(Color(0.72, 0.28, 0.05), Color(1, 0.62, 0.2)))
		b.add_theme_stylebox_override("hover", _button_style(Color(0.92, 0.42, 0.08), Color(1, 0.75, 0.3)))
		b.add_theme_stylebox_override("pressed", _button_style(Color(0.5, 0.18, 0.03), Color(1, 0.62, 0.2)))
		b.add_theme_stylebox_override("focus", _button_style(Color(0.92, 0.42, 0.08), Color(1, 0.85, 0.4)))
	else:
		b.add_theme_stylebox_override("normal", _button_style(Color(0.16, 0.15, 0.14, 0.95), Color(0.55, 0.32, 0.16)))
		b.add_theme_stylebox_override("hover", _button_style(Color(0.3, 0.22, 0.14, 0.98), Color(0.95, 0.55, 0.15)))
		b.add_theme_stylebox_override("pressed", _button_style(Color(0.1, 0.09, 0.08, 0.98), Color(0.55, 0.32, 0.16)))
		b.add_theme_stylebox_override("focus", _button_style(Color(0.3, 0.22, 0.14, 0.98), Color(1, 0.75, 0.3)))
	return b

func _hazard_strip() -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/hazard.png")
	t.custom_minimum_size = Vector2(0, 26)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	return t

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# --- Painel esquerdo (título + botões) ---
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	panel.offset_right = 620
	panel.offset_bottom = 720
	panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	margin.add_child(vbox)
	vbox.add_child(_hazard_strip())

	title_texture = TextureRect.new()
	title_texture.texture = load("res://assets/title.png")
	title_texture.custom_minimum_size = Vector2(560, 188)
	title_texture.expand_mode = TextureRect.EXPAND_FIT_WIDTH
	title_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	vbox.add_child(title_texture)

	var subtitle := Label.new()
	subtitle.text = "Sobreviva. Fuja. Não vire um deles."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color(0.96, 0.76, 0.45))
	subtitle.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	subtitle.add_theme_constant_override("shadow_offset_x", 2)
	subtitle.add_theme_constant_override("shadow_offset_y", 2)
	vbox.add_child(subtitle)

	var btns := VBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	vbox.add_child(btns)
	play_button = _make_button("JOGAR", true)
	play_button.pressed.connect(_on_play_pressed)
	btns.add_child(play_button)
	how_button = _make_button("COMO JOGAR", false)
	how_button.pressed.connect(_on_how_pressed)
	btns.add_child(how_button)
	settings_button = _make_button("CONFIGURAÇÕES", false)
	settings_button.pressed.connect(_on_settings_pressed)
	btns.add_child(settings_button)
	quit_button = _make_button("SAIR", false)
	quit_button.pressed.connect(_on_quit_pressed)
	btns.add_child(quit_button)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(spacer)
	vbox.add_child(_hazard_strip())

	# --- Tag da build (discreta, canto inferior direito) ---
	tag_label = Label.new()
	tag_label.text = "ZUMBI-A1"
	tag_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	tag_label.position = Vector2(-120, -40)
	tag_label.add_theme_font_size_override("font_size", 22)
	tag_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45, 0.85))
	tag_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	tag_label.add_theme_constant_override("shadow_offset_x", 2)
	tag_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(tag_label)

	_build_how_panel(root)
	_build_settings_panel(root)

	# --- Fade (por cima de tudo) ---
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 1.0
	root.add_child(_fade)

	# --- "Carregando..." sobre o fade (só aparece ao apertar JOGAR) ---
	_loading_label = Label.new()
	_loading_label.text = "Carregando..."
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.set_anchors_preset(Control.PRESET_CENTER)
	_loading_label.position = Vector2(-200, -30)
	_loading_label.size = Vector2(400, 60)
	_loading_label.add_theme_font_size_override("font_size", 34)
	_loading_label.add_theme_color_override("font_color", Color(1, 0.62, 0.2))
	_loading_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_loading_label.add_theme_constant_override("shadow_offset_x", 2)
	_loading_label.add_theme_constant_override("shadow_offset_y", 2)
	_loading_label.visible = false
	root.add_child(_loading_label)

func _modal_root(parent: Control) -> Control:
	var m := Control.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.visible = false
	parent.add_child(m)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(dim)
	return m

func _build_how_panel(root: Control) -> void:
	how_panel = _modal_root(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	how_panel.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", _modal_style())
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "COMO JOGAR"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
	vbox.add_child(title)
	var sep := HSeparator.new()
	vbox.add_child(sep)
	var lines: Array[String] = [
		"OBJETIVO — Sobreviva aos zumbis o máximo que conseguir. Eles não param de vir.",
		"MOVER — Toque e arraste na METADE ESQUERDA da tela. O joystick aparece onde o seu dedo toca.",
		"CÂMERA — Arraste na METADE DIREITA da tela para girar a visão. O joystick move você para onde a câmera olha.",
		"ZUMBIS — Eles perseguem você. Se encostarem, você perde vida. Sem vida, vira comida.",
		"PAUSA — Toque no botão II no canto superior direito durante o jogo.",
	]
	for line in lines:
		var l := Label.new()
		l.text = line
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", Color(0.93, 0.93, 0.9))
		vbox.add_child(l)
	var back := _make_button("VOLTAR", true)
	back.custom_minimum_size = Vector2(280, 64)
	back.pressed.connect(func() -> void:
		_play_click()
		how_panel.visible = false)
	var bc := CenterContainer.new()
	bc.add_child(back)
	vbox.add_child(bc)

func _settings_row(vbox: VBoxContainer, label_text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	vbox.add_child(row)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(190, 0)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.93, 0.93, 0.9))
	row.add_child(l)
	return row

func _build_settings_panel(root: Control) -> void:
	settings_panel = _modal_root(root)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_panel.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(780, 0)
	panel.add_theme_stylebox_override("panel", _modal_style())
	center.add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	panel.add_child(vbox)
	var title := Label.new()
	title.text = "CONFIGURAÇÕES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
	vbox.add_child(title)
	vbox.add_child(HSeparator.new())

	var mrow := _settings_row(vbox, "Música")
	music_slider = HSlider.new()
	music_slider.min_value = 0
	music_slider.max_value = 100
	music_slider.step = 1
	music_slider.custom_minimum_size = Vector2(400, 0)
	music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_slider.value = settings.music_volume * 100.0
	mrow.add_child(music_slider)
	music_value_label = Label.new()
	music_value_label.custom_minimum_size = Vector2(64, 0)
	music_value_label.add_theme_font_size_override("font_size", 22)
	mrow.add_child(music_value_label)
	music_slider.value_changed.connect(_on_music_changed)

	var srow := _settings_row(vbox, "Efeitos sonoros")
	sfx_slider = HSlider.new()
	sfx_slider.min_value = 0
	sfx_slider.max_value = 100
	sfx_slider.step = 1
	sfx_slider.custom_minimum_size = Vector2(400, 0)
	sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_slider.value = settings.sfx_volume * 100.0
	srow.add_child(sfx_slider)
	sfx_value_label = Label.new()
	sfx_value_label.custom_minimum_size = Vector2(64, 0)
	sfx_value_label.add_theme_font_size_override("font_size", 22)
	srow.add_child(sfx_value_label)
	sfx_slider.value_changed.connect(_on_sfx_changed)

	vibration_check = CheckButton.new()
	vibration_check.text = "Vibrar ao tocar nos botões"
	vibration_check.add_theme_font_size_override("font_size", 22)
	vibration_check.button_pressed = settings.vibration
	vbox.add_child(vibration_check)
	vibration_check.toggled.connect(_on_vibration_toggled)

	var note := Label.new()
	note.text = "As mudanças valem na hora e ficam salvas."
	note.add_theme_font_size_override("font_size", 17)
	note.add_theme_color_override("font_color", Color(0.7, 0.7, 0.65))
	vbox.add_child(note)

	var brow := HBoxContainer.new()
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	brow.add_theme_constant_override("separation", 20)
	vbox.add_child(brow)
	var defaults := _make_button("PADRÃO", false)
	defaults.custom_minimum_size = Vector2(220, 60)
	defaults.add_theme_font_size_override("font_size", 24)
	defaults.pressed.connect(_on_defaults_pressed)
	brow.add_child(defaults)
	var close := _make_button("FECHAR", true)
	close.custom_minimum_size = Vector2(220, 60)
	close.add_theme_font_size_override("font_size", 24)
	close.pressed.connect(func() -> void:
		_play_click()
		settings_panel.visible = false)
	brow.add_child(close)
	_refresh_settings_labels()

func _refresh_settings_labels() -> void:
	music_value_label.text = "%d%%" % int(settings.music_volume * 100.0)
	sfx_value_label.text = "%d%%" % int(settings.sfx_volume * 100.0)

# ---------------------------------------------------------------- ações

func _fade_in() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.6)

## 1.0.3: o preto de ~2 s na transicao vinha do
## change_scene_to_file sincrono: carregar game.tscn + os GLBs dos
## personagens (~40 MB, que o menu nao usa) + instanciar o mapa
## travava o loop principal enquanto a tela ficava no ultimo quadro
## (preto). Agora a cena e pre-carregada em thread com
## load_threaded_request: o menu continua visivel com "Carregando..."
## durante o load e a troca so acontece quando esta pronta, com um
## fade curto (0,25 s). O risquinho branco na borda esquerda do video
## do Gabriel NAO e do jogo: ele aparece na MESMA posicao (x~2,
## y~120-174) nos videos da 1.0.0, 1.0.1 e 1.0.2, inclusive nos
## quadros em que o jogo esta em preto puro -- e artefato da gravacao
## dele (risco/reflexo na tela ou overlay do gravador). No Xvfb os
## quadros pretos da transicao sao (0,0,0) em toda a tela.
func _on_play_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	_play_click()
	_loading_label.visible = true
	ResourceLoader.load_threaded_request(GAME_SCENE)

func _go_game() -> void:
	if _game_packed != null and not _use_sync_fallback:
		get_tree().change_scene_to_packed(_game_packed)
	else:
		get_tree().change_scene_to_file(GAME_SCENE)

func _on_how_pressed() -> void:
	_play_click()
	how_panel.visible = true

func _on_settings_pressed() -> void:
	_play_click()
	settings_panel.visible = true

func _on_quit_pressed() -> void:
	_play_click()
	get_tree().quit()

func _on_music_changed(value: float) -> void:
	settings.music_volume = value / 100.0
	settings.apply()
	settings.save()
	_refresh_settings_labels()

func _on_sfx_changed(value: float) -> void:
	settings.sfx_volume = value / 100.0
	settings.apply()
	settings.save()
	_refresh_settings_labels()
	_play_click()

func _on_vibration_toggled(pressed: bool) -> void:
	settings.vibration = pressed
	settings.save()
	if pressed:
		UserSettings.vibrate(25)

func _on_defaults_pressed() -> void:
	_play_click()
	settings.reset_defaults()
	settings.apply()
	music_slider.value = settings.music_volume * 100.0
	sfx_slider.value = settings.sfx_volume * 100.0
	vibration_check.button_pressed = settings.vibration
	_refresh_settings_labels()
