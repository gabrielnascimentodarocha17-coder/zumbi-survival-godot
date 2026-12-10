class_name Hud
extends CanvasLayer

signal restart_requested
signal menu_requested

var health_bar: ProgressBar
var zombie_label: Label
var fps_label: Label
var death_screen: Control
var placeholder_banner: Label
var pause_button: Button
var pause_panel: Control

var _fps_timer := 0.0
var _fade: ColorRect
var _click: AudioStreamPlayer
var _going_to_menu := false

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_click = AudioStreamPlayer.new()
	_click.bus = "SFX"
	_click.stream = load("res://audio/click.wav")
	add_child(_click)

func _build() -> void:
	# --- Tag do projeto (canto superior esquerdo) ---
	var tag := Label.new()
	tag.text = "ZUMBI-A1"
	tag.position = Vector2(16, 12)
	tag.add_theme_font_size_override("font_size", 26)
	tag.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	tag.add_theme_constant_override("shadow_offset_x", 2)
	tag.add_theme_constant_override("shadow_offset_y", 2)
	add_child(tag)

	# --- Barra de vida ---
	var hp_label := Label.new()
	hp_label.text = "VIDA"
	hp_label.position = Vector2(16, 46)
	hp_label.add_theme_font_size_override("font_size", 16)
	hp_label.add_theme_color_override("font_color", Color(1, 1, 1))
	add_child(hp_label)
	health_bar = ProgressBar.new()
	health_bar.position = Vector2(16, 66)
	health_bar.size = Vector2(260, 22)
	health_bar.min_value = 0
	health_bar.max_value = 100
	health_bar.value = 100
	health_bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.08, 0.8)
	bg.corner_radius_top_left = 4
	bg.corner_radius_top_right = 4
	bg.corner_radius_bottom_left = 4
	bg.corner_radius_bottom_right = 4
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.75, 0.15, 0.12)
	fill.corner_radius_top_left = 4
	fill.corner_radius_top_right = 4
	fill.corner_radius_bottom_left = 4
	fill.corner_radius_bottom_right = 4
	health_bar.add_theme_stylebox_override("background", bg)
	health_bar.add_theme_stylebox_override("fill", fill)
	add_child(health_bar)

	# --- Aviso de placeholder (some quando os modelos reais entrarem) ---
	placeholder_banner = Label.new()
	placeholder_banner.text = "PLACEHOLDER — modelos temporários, NÃO ENTREGAR"
	placeholder_banner.position = Vector2(16, 96)
	placeholder_banner.add_theme_font_size_override("font_size", 15)
	placeholder_banner.add_theme_color_override("font_color", Color(1, 0.25, 0.2))
	placeholder_banner.visible = CharacterFactory.using_placeholder
	add_child(placeholder_banner)

	# --- Contador de zumbis + FPS (canto superior direito) ---
	zombie_label = Label.new()
	zombie_label.text = "Zumbis: 6"
	zombie_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	zombie_label.position = Vector2(-176, 12)
	zombie_label.add_theme_font_size_override("font_size", 22)
	zombie_label.add_theme_color_override("font_color", Color(0.65, 0.9, 0.5))
	add_child(zombie_label)
	fps_label = Label.new()
	fps_label.text = "FPS: --"
	fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_label.position = Vector2(-176, 42)
	fps_label.add_theme_font_size_override("font_size", 16)
	fps_label.add_theme_color_override("font_color", Color(0.8, 0.8, 0.8))
	add_child(fps_label)

	# --- Botão de pausa (canto superior direito, abaixo do FPS) ---
	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.position = Vector2(-72, 76)
	pause_button.size = Vector2(56, 56)
	pause_button.add_theme_font_size_override("font_size", 26)
	pause_button.add_theme_color_override("font_color", Color(1, 1, 1))
	var pbg := StyleBoxFlat.new()
	pbg.bg_color = Color(0.1, 0.1, 0.1, 0.75)
	pbg.set_corner_radius_all(8)
	pbg.border_width_left = 2
	pbg.border_width_right = 2
	pbg.border_width_top = 2
	pbg.border_width_bottom = 2
	pbg.border_color = Color(0.85, 0.5, 0.15)
	pause_button.add_theme_stylebox_override("normal", pbg)
	var phover := pbg.duplicate() as StyleBoxFlat
	phover.bg_color = Color(0.35, 0.22, 0.1, 0.9)
	pause_button.add_theme_stylebox_override("hover", phover)
	pause_button.add_theme_stylebox_override("pressed", pbg)
	pause_button.add_theme_stylebox_override("focus", phover)
	pause_button.pressed.connect(_on_pause_pressed)
	add_child(pause_button)

	# --- Painel de pausa ---
	pause_panel = Control.new()
	pause_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.visible = false
	var pdim := ColorRect.new()
	pdim.color = Color(0, 0, 0, 0.65)
	pdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(pdim)
	var pcenter := CenterContainer.new()
	pcenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_panel.add_child(pcenter)
	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 24)
	pcenter.add_child(pvbox)
	var paused_label := Label.new()
	paused_label.text = "PAUSADO"
	paused_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paused_label.add_theme_font_size_override("font_size", 52)
	paused_label.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
	pvbox.add_child(paused_label)
	var resume := Button.new()
	resume.text = "Continuar"
	resume.custom_minimum_size = Vector2(280, 64)
	resume.add_theme_font_size_override("font_size", 26)
	resume.pressed.connect(_on_resume_pressed)
	pvbox.add_child(resume)
	var to_menu := Button.new()
	to_menu.text = "Menu principal"
	to_menu.custom_minimum_size = Vector2(280, 64)
	to_menu.add_theme_font_size_override("font_size", 26)
	to_menu.pressed.connect(func() -> void: menu_requested.emit())
	pvbox.add_child(to_menu)
	add_child(pause_panel)

	# --- Fade para troca de cena (começa preto: a cena abre com fade-in) ---
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 1)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 1.0
	add_child(_fade)

	# --- Tela de morte ---
	death_screen = Control.new()
	death_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_screen.visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_screen.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	death_screen.add_child(center)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 24)
	center.add_child(vbox)
	var dead_label := Label.new()
	dead_label.text = "VOCÊ MORREU"
	dead_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dead_label.add_theme_font_size_override("font_size", 52)
	dead_label.add_theme_color_override("font_color", Color(0.9, 0.15, 0.1))
	vbox.add_child(dead_label)
	var sub := Label.new()
	sub.text = "Os zumbis venceram desta vez."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
	vbox.add_child(sub)
	var retry := Button.new()
	retry.text = "Jogar novamente"
	retry.custom_minimum_size = Vector2(280, 64)
	retry.add_theme_font_size_override("font_size", 26)
	retry.pressed.connect(func() -> void: restart_requested.emit())
	vbox.add_child(retry)
	var dead_menu := Button.new()
	dead_menu.text = "Menu principal"
	dead_menu.custom_minimum_size = Vector2(280, 64)
	dead_menu.add_theme_font_size_override("font_size", 26)
	dead_menu.pressed.connect(func() -> void: menu_requested.emit())
	vbox.add_child(dead_menu)
	add_child(death_screen)

func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		var fps := Performance.get_monitor(Performance.TIME_FPS)
		fps_label.text = "FPS: %d" % int(fps)

func set_health(value: int, _max_value: int) -> void:
	health_bar.value = value

func set_zombie_count(count: int) -> void:
	zombie_label.text = "Zumbis: %d" % count

## Fade-in de abertura: a cena do jogo nasce preta e revela o mapa.
## Cobre qualquer quadro inicial (ex.: o 1º frame antes da câmera
## assentar) — o jogador só vê preto -> jogo, nunca um quadro vazio.
func fade_in() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.30)

func refresh_placeholder_banner() -> void:
	placeholder_banner.visible = CharacterFactory.using_placeholder

func show_death_screen() -> void:
	death_screen.visible = true
	pause_button.visible = false
	pause_panel.visible = false
	get_tree().paused = false

func _play_click() -> void:
	if _click.stream != null:
		_click.play()
	UserSettings.vibrate(15)

func _on_pause_pressed() -> void:
	if death_screen.visible:
		return
	_play_click()
	get_tree().paused = not get_tree().paused
	pause_panel.visible = get_tree().paused

func _on_resume_pressed() -> void:
	_play_click()
	get_tree().paused = false
	pause_panel.visible = false

## Fade suave e volta ao menu principal (despausa antes de trocar).
func go_to_menu() -> void:
	if _going_to_menu:
		return
	_going_to_menu = true
	_play_click()
	get_tree().paused = false
	pause_panel.visible = false
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.35)
	tw.tween_callback(_change_to_menu)

func _change_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
