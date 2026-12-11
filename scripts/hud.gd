class_name Hud
extends CanvasLayer

signal restart_requested
signal menu_requested
signal collect_requested
## Fase 3 — pulo: tocar em PULAR (sempre visivel).
signal jump_requested
## Fase 2 — armas: tocar em ATACAR (só aparece com taco equipado).
signal attack_requested
## Fase 2 — fome/sede: tocar em USAR numa linha da mochila.
signal use_requested(item_type: String)
## Fase 2 — crafting (item 5): abrir o menu CRIAR / criar 1 receita.
signal craft_menu_requested
signal craft_requested(recipe_id: String)

var health_bar: ProgressBar
## Fase 2 — fome/sede: barras abaixo da VIDA, mesmo estilo.
var hunger_bar: ProgressBar
var thirst_bar: ProgressBar
var zombie_label: Label
var fps_label: Label
## Fase 2 — dia/noite: relógio do jogo ("DIA 1 — 08:00" / "NOITE — 02:15").
var clock_label: Label
var death_screen: Control
var placeholder_banner: Label
var pause_button: Button
var pause_panel: Control
## Fase 2 — coleta: botão de coletar, nome do item perto, mochila e toast.
var collect_button: Button
var collect_hint: Label
var inventory_bg: ColorRect
var inventory_rows: VBoxContainer
var toast_label: Label
## Fase 2 — armas: botão de atacar + rótulo da arma equipada.
var attack_button: Button
var weapon_label: Label
## Fase 3 — pulo: botão PULAR, sempre visível.
var jump_button: Button
## Fase 2 — crafting (item 5): botão CRIAR, painel de receitas e
## indicador da tocha acesa ("TOCHA — 98 s").
var craft_button: Button
var craft_panel: Control
var torch_label: Label
var _craft_buttons := {}
var _craft_ing_labels := {}

var _fps_timer := 0.0
var _toast_timer := 0.0
var _last_inventory: Inventory = null
var _fade: ColorRect
var _click: AudioStreamPlayer
var _pickup: AudioStreamPlayer
## Fase 2 — fome/sede: sons de comer/beber/curar (CC0, ver relatório).
var _eat: AudioStreamPlayer
var _drink: AudioStreamPlayer
var _heal: AudioStreamPlayer
## Fase 2 — armas: balanço, impacto e corpo caindo (CC0 SpritePilot).
var _swing: AudioStreamPlayer
var _hit: AudioStreamPlayer
var _fall: AudioStreamPlayer
## Fase 2 — crafting (item 5): som de criar (CC0, ver relatório).
var _craft: AudioStreamPlayer
## Aviso de barra baixa: abaixo de 25 a barra fica vermelha e pisca.
var _hunger_fill: StyleBoxFlat
var _thirst_fill: StyleBoxFlat
var _hunger_low := false
var _thirst_low := false
var _blink_timer := 0.0
var _blink_on := false
var _death_sub: Label
var _going_to_menu := false

func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_click = AudioStreamPlayer.new()
	_click.bus = "SFX"
	_click.stream = load("res://audio/click.wav")
	add_child(_click)
	_pickup = AudioStreamPlayer.new()
	_pickup.bus = "SFX"
	_pickup.stream = load("res://audio/pickup.wav")
	add_child(_pickup)
	_eat = AudioStreamPlayer.new()
	_eat.bus = "SFX"
	_eat.stream = load("res://audio/eat.wav")
	add_child(_eat)
	_drink = AudioStreamPlayer.new()
	_drink.bus = "SFX"
	_drink.stream = load("res://audio/drink.wav")
	add_child(_drink)
	_heal = AudioStreamPlayer.new()
	_heal.bus = "SFX"
	_heal.stream = load("res://audio/heal.wav")
	add_child(_heal)
	_swing = AudioStreamPlayer.new()
	_swing.bus = "SFX"
	_swing.stream = load("res://audio/swing.wav")
	add_child(_swing)
	_hit = AudioStreamPlayer.new()
	_hit.bus = "SFX"
	_hit.stream = load("res://audio/hit.wav")
	add_child(_hit)
	_fall = AudioStreamPlayer.new()
	_fall.bus = "SFX"
	_fall.stream = load("res://audio/fall.wav")
	add_child(_fall)
	_craft = AudioStreamPlayer.new()
	_craft.bus = "SFX"
	_craft.stream = load("res://audio/craft.wav")
	add_child(_craft)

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

	# --- Barras de fome e sede (Fase 2) — mesmo estilo da VIDA, cores
	# distintas: fome laranja, sede azul. Abaixo de 25 ficam vermelhas
	# e piscam (ver _process). A mochila desceu para y=190 por causa delas.
	hunger_bar = _make_need_bar("FOME", 94, Color(0.95, 0.55, 0.10))
	_hunger_fill = hunger_bar.get_theme_stylebox("fill") as StyleBoxFlat
	thirst_bar = _make_need_bar("SEDE", 140, Color(0.20, 0.55, 0.95))
	_thirst_fill = thirst_bar.get_theme_stylebox("fill") as StyleBoxFlat

	# --- Aviso de placeholder (some quando os modelos reais entrarem) ---
	# Ficava em y=96, onde agora está a barra de FOME: foi para o canto
	# inferior esquerdo, fora do caminho do HUD.
	placeholder_banner = Label.new()
	placeholder_banner.text = "PLACEHOLDER — modelos temporários, NÃO ENTREGAR"
	placeholder_banner.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	placeholder_banner.position = Vector2(16, -36)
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

	# --- Relógio do jogo (Fase 2, item 3) — topo, no centro, entre as
	# barras da esquerda e os contadores da direita. main.gd atualiza
	# todo frame com DayNightCycle.clock_text(). Texto em português,
	# sem emoji; a cor quente lê bem de dia e de noite.
	clock_label = Label.new()
	clock_label.text = "DIA 1 — 08:00"
	clock_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_label.position = Vector2(-140, 10)
	clock_label.size = Vector2(280, 32)
	clock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_label.add_theme_font_size_override("font_size", 22)
	clock_label.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	clock_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	clock_label.add_theme_constant_override("shadow_offset_x", 2)
	clock_label.add_theme_constant_override("shadow_offset_y", 2)
	add_child(clock_label)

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

	# --- Botão CRIAR (Fase 2, item 5) — canto superior direito, à
	# esquerda do botão de pausa: 120x56 px, ao alcance do polegar.
	# Abre o painel de crafting (o jogo PAUSA enquanto ele está
	# aberto, como a pausa — o jogador mexe no inventário sem ser
	# atacado). O main decide se pode abrir (morto não abre).
	craft_button = Button.new()
	craft_button.text = "CRIAR"
	craft_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	craft_button.position = Vector2(-204, 76)
	craft_button.size = Vector2(120, 56)
	craft_button.add_theme_font_size_override("font_size", 24)
	craft_button.add_theme_color_override("font_color", Color(1, 1, 1))
	var crbg := StyleBoxFlat.new()
	crbg.bg_color = Color(0.10, 0.28, 0.10, 0.85)
	crbg.set_corner_radius_all(8)
	crbg.border_width_left = 2
	crbg.border_width_right = 2
	crbg.border_width_top = 2
	crbg.border_width_bottom = 2
	crbg.border_color = Color(0.45, 0.85, 0.30)
	craft_button.add_theme_stylebox_override("normal", crbg)
	var crpress := crbg.duplicate() as StyleBoxFlat
	crpress.bg_color = Color(0.18, 0.45, 0.15, 0.95)
	craft_button.add_theme_stylebox_override("pressed", crpress)
	craft_button.add_theme_stylebox_override("hover", crpress)
	craft_button.add_theme_stylebox_override("focus", crpress)
	craft_button.pressed.connect(func() -> void: craft_menu_requested.emit())
	add_child(craft_button)

	# --- Painel de crafting (Fase 2, item 5) — mesmo estilo do painel
	# de pausa: tela escurecida + lista central. Uma linha por receita
	# (nome, o que faz, ingredientes com o que o jogador TEM, botão
	# "Criar"). Sem materiais, o botão fica acinzentado e tocar nele
	# mostra o toast "Faltam materiais" (o botão NÃO é desabilitado de
	# verdade — botão desabilitado não emite toque e o jogador não
	# saberia por que não criou).
	craft_panel = Control.new()
	craft_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	craft_panel.visible = false
	var cdim := ColorRect.new()
	cdim.color = Color(0, 0, 0, 0.65)
	cdim.set_anchors_preset(Control.PRESET_FULL_RECT)
	craft_panel.add_child(cdim)
	var ccenter := CenterContainer.new()
	ccenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	craft_panel.add_child(ccenter)
	var cvbox := VBoxContainer.new()
	cvbox.add_theme_constant_override("separation", 10)
	ccenter.add_child(cvbox)
	var craft_title := Label.new()
	craft_title.text = "CRIAR ITENS"
	craft_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_title.add_theme_font_size_override("font_size", 40)
	craft_title.add_theme_color_override("font_color", Color(1, 0.55, 0.15))
	cvbox.add_child(craft_title)
	var craft_sub := Label.new()
	craft_sub.text = "O jogo está pausado enquanto você cria."
	craft_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	craft_sub.add_theme_font_size_override("font_size", 18)
	craft_sub.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
	cvbox.add_child(craft_sub)
	for recipe_id in Crafting.RECIPE_ORDER:
		var rbox := VBoxContainer.new()
		rbox.add_theme_constant_override("separation", 2)
		cvbox.add_child(rbox)
		var rname := Label.new()
		rname.text = Crafting.recipe_name(recipe_id)
		rname.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rname.add_theme_font_size_override("font_size", 26)
		rname.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
		rbox.add_child(rname)
		var rdesc := Label.new()
		rdesc.text = Crafting.recipe_description(recipe_id)
		rdesc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rdesc.add_theme_font_size_override("font_size", 17)
		rdesc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.85))
		rbox.add_child(rdesc)
		var ring := Label.new()
		ring.text = ""
		ring.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ring.add_theme_font_size_override("font_size", 19)
		ring.add_theme_color_override("font_color", Color(0.75, 0.9, 0.6))
		rbox.add_child(ring)
		_craft_ing_labels[recipe_id] = ring
		var rbtn := Button.new()
		rbtn.text = "Criar"
		rbtn.custom_minimum_size = Vector2(280, 56)
		rbtn.add_theme_font_size_override("font_size", 24)
		var rid: String = recipe_id
		rbtn.pressed.connect(func() -> void: craft_requested.emit(rid))
		rbox.add_child(rbtn)
		_craft_buttons[recipe_id] = rbtn
	var craft_close := Button.new()
	craft_close.text = "Fechar"
	craft_close.custom_minimum_size = Vector2(280, 64)
	craft_close.add_theme_font_size_override("font_size", 26)
	craft_close.pressed.connect(close_craft)
	cvbox.add_child(craft_close)
	add_child(craft_panel)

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

	# --- Mochila (canto superior esquerdo, abaixo da vida). Linhas com
	# ícone CC-BY (game-icons.net) + "Nome: N", uma por tipo coletado.
	# O fundo cresce conforme as linhas (vazia = só o título + "(vazia)").
	inventory_bg = ColorRect.new()
	inventory_bg.color = Color(0.05, 0.05, 0.05, 0.65)
	inventory_bg.position = Vector2(16, 190)
	inventory_bg.size = Vector2(260, 60)
	add_child(inventory_bg)
	var inv_title := Label.new()
	inv_title.text = "MOCHILA"
	inv_title.position = Vector2(24, 196)
	inv_title.add_theme_font_size_override("font_size", 17)
	inv_title.add_theme_color_override("font_color", Color(0.92, 0.88, 0.75))
	add_child(inv_title)
	inventory_rows = VBoxContainer.new()
	inventory_rows.position = Vector2(24, 220)
	inventory_rows.size = Vector2(244, 30)
	inventory_rows.add_theme_constant_override("separation", 2)
	add_child(inventory_rows)

	# --- Botão COLETAR (canto inferior direito — a metade direita é
	# livre: o joystick só usa a metade esquerda). Grande e tocável:
	# 240x90 px, bem acima do mínimo de 48 dp. Só aparece perto de
	# um item; tocar coleta (nunca há auto-coleta por pisar em cima).
	collect_hint = Label.new()
	collect_hint.text = ""
	collect_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	collect_hint.position = Vector2(-260, -168)
	collect_hint.size = Vector2(240, 30)
	collect_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	collect_hint.add_theme_font_size_override("font_size", 20)
	collect_hint.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	collect_hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	collect_hint.add_theme_constant_override("shadow_offset_x", 2)
	collect_hint.add_theme_constant_override("shadow_offset_y", 2)
	collect_hint.visible = false
	add_child(collect_hint)
	collect_button = Button.new()
	collect_button.text = "COLETAR"
	collect_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	collect_button.position = Vector2(-260, -128)
	collect_button.size = Vector2(240, 90)
	collect_button.add_theme_font_size_override("font_size", 32)
	collect_button.add_theme_color_override("font_color", Color(1, 1, 1))
	var cbg := StyleBoxFlat.new()
	cbg.bg_color = Color(0.55, 0.30, 0.05, 0.92)
	cbg.set_corner_radius_all(12)
	cbg.border_width_left = 3
	cbg.border_width_right = 3
	cbg.border_width_top = 3
	cbg.border_width_bottom = 3
	cbg.border_color = Color(1, 0.75, 0.25)
	collect_button.add_theme_stylebox_override("normal", cbg)
	var cpress := cbg.duplicate() as StyleBoxFlat
	cpress.bg_color = Color(0.75, 0.45, 0.10, 0.95)
	collect_button.add_theme_stylebox_override("pressed", cpress)
	collect_button.add_theme_stylebox_override("hover", cpress)
	collect_button.add_theme_stylebox_override("focus", cpress)
	collect_button.visible = false
	collect_button.pressed.connect(func() -> void: collect_requested.emit())
	add_child(collect_button)

	# --- Indicador da tocha acesa (Fase 2, item 5) — acima do rótulo
	# da arma, canto inferior direito. Só aparece com a tocha acesa.
	torch_label = Label.new()
	torch_label.text = ""
	torch_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	torch_label.position = Vector2(-260, -344)
	torch_label.size = Vector2(240, 28)
	torch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	torch_label.add_theme_font_size_override("font_size", 20)
	torch_label.add_theme_color_override("font_color", Color(1, 0.65, 0.25))
	torch_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	torch_label.add_theme_constant_override("shadow_offset_x", 2)
	torch_label.add_theme_constant_override("shadow_offset_y", 2)
	torch_label.visible = false
	add_child(torch_label)

	# --- Botão ATACAR (Fase 2, item 4) — canto inferior direito,
	# acima do COLETAR: 240x90 px, ao alcance do polegar direito.
	# Só aparece com arma equipada; sem taco, não há ataque (o
	# jogador nunca teve soco). O rótulo da arma fica acima dele.
	weapon_label = Label.new()
	weapon_label.text = ""
	weapon_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	weapon_label.position = Vector2(-260, -306)
	weapon_label.size = Vector2(240, 28)
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapon_label.add_theme_font_size_override("font_size", 20)
	weapon_label.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	weapon_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	weapon_label.add_theme_constant_override("shadow_offset_x", 2)
	weapon_label.add_theme_constant_override("shadow_offset_y", 2)
	weapon_label.visible = false
	add_child(weapon_label)
	attack_button = Button.new()
	attack_button.text = "ATACAR"
	attack_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	attack_button.position = Vector2(-260, -268)
	attack_button.size = Vector2(240, 90)
	attack_button.add_theme_font_size_override("font_size", 32)
	attack_button.add_theme_color_override("font_color", Color(1, 1, 1))
	var abg := StyleBoxFlat.new()
	abg.bg_color = Color(0.55, 0.12, 0.08, 0.92)
	abg.set_corner_radius_all(12)
	abg.border_width_left = 3
	abg.border_width_right = 3
	abg.border_width_top = 3
	abg.border_width_bottom = 3
	abg.border_color = Color(1, 0.45, 0.25)
	attack_button.add_theme_stylebox_override("normal", abg)
	var apress := abg.duplicate() as StyleBoxFlat
	apress.bg_color = Color(0.75, 0.20, 0.10, 0.95)
	attack_button.add_theme_stylebox_override("pressed", apress)
	attack_button.add_theme_stylebox_override("hover", apress)
	attack_button.add_theme_stylebox_override("focus", apress)
	attack_button.visible = false
	attack_button.pressed.connect(func() -> void: attack_requested.emit())
	add_child(attack_button)

	# --- Botão PULAR (Fase 3) — canto inferior direito, à esquerda
	# do COLETAR: 220x90 px, ao alcance do polegar direito, SEMPRE
	# visível (o pulo não depende de item nem de arma). O joystick
	# só usa a metade esquerda da tela, e o COLETAR fica 20 px à
	# direita dele — não há sobreposição com nenhum botão.
	jump_button = Button.new()
	jump_button.text = "PULAR"
	jump_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	jump_button.position = Vector2(-500, -128)
	jump_button.size = Vector2(220, 90)
	jump_button.add_theme_font_size_override("font_size", 32)
	jump_button.add_theme_color_override("font_color", Color(1, 1, 1))
	var jbg := StyleBoxFlat.new()
	jbg.bg_color = Color(0.08, 0.38, 0.30, 0.92)
	jbg.set_corner_radius_all(12)
	jbg.border_width_left = 3
	jbg.border_width_right = 3
	jbg.border_width_top = 3
	jbg.border_width_bottom = 3
	jbg.border_color = Color(0.35, 0.85, 0.55)
	jump_button.add_theme_stylebox_override("normal", jbg)
	var jpress := jbg.duplicate() as StyleBoxFlat
	jpress.bg_color = Color(0.12, 0.55, 0.42, 0.95)
	jump_button.add_theme_stylebox_override("pressed", jpress)
	jump_button.add_theme_stylebox_override("hover", jpress)
	jump_button.add_theme_stylebox_override("focus", jpress)
	jump_button.pressed.connect(func() -> void: jump_requested.emit())
	add_child(jump_button)

	# --- Toast ("Coletou: ...") — centro, abaixo do topo ---
	toast_label = Label.new()
	toast_label.text = ""
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.position = Vector2(-260, 110)
	toast_label.size = Vector2(520, 40)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.add_theme_font_size_override("font_size", 24)
	toast_label.add_theme_color_override("font_color", Color(0.65, 0.95, 0.45))
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	toast_label.add_theme_constant_override("shadow_offset_x", 2)
	toast_label.add_theme_constant_override("shadow_offset_y", 2)
	toast_label.visible = false
	add_child(toast_label)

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
	_death_sub = sub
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
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_label.visible = false
	# Aviso de barra baixa: barra vermelha piscando (0,35 s por fase).
	if _hunger_low or _thirst_low:
		_blink_timer += delta
		if _blink_timer >= 0.35:
			_blink_timer = 0.0
			_blink_on = not _blink_on
			var c := Color(0.85, 0.12, 0.10) if _blink_on else Color(0.45, 0.06, 0.05)
			if _hunger_low:
				_hunger_fill.bg_color = c
			if _thirst_low:
				_thirst_fill.bg_color = c

## Barra de necessidade (FOME/SEDE): rótulo + ProgressBar no mesmo
## estilo da VIDA. Devolve a barra; o fill fica guardado para o aviso
## de barra baixa trocar a cor.
func _make_need_bar(label_text: String, y: int, fill_color: Color) -> ProgressBar:
	var lab := Label.new()
	lab.text = label_text
	lab.position = Vector2(16, y)
	lab.add_theme_font_size_override("font_size", 16)
	lab.add_theme_color_override("font_color", Color(1, 1, 1))
	add_child(lab)
	var bar := ProgressBar.new()
	bar.position = Vector2(16, y + 18)
	bar.size = Vector2(260, 22)
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.08, 0.8)
	bg.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	return bar

func set_health(value: int, _max_value: int) -> void:
	health_bar.value = value

## Fase 2 — fome/sede. Abaixo de 25 a barra fica vermelha e pisca;
## ao recuperar, volta à cor normal.
func set_hunger(value: float, max_value: float) -> void:
	hunger_bar.max_value = max_value
	hunger_bar.value = value
	_hunger_low = value < 25.0
	if not _hunger_low:
		_hunger_fill.bg_color = Color(0.95, 0.55, 0.10)


func set_thirst(value: float, max_value: float) -> void:
	thirst_bar.max_value = max_value
	thirst_bar.value = value
	_thirst_low = value < 25.0
	if not _thirst_low:
		_thirst_fill.bg_color = Color(0.20, 0.55, 0.95)

func set_zombie_count(count: int) -> void:
	zombie_label.text = "Zumbis: %d" % count

## Fase 2 — dia/noite: relógio do jogo. Só escreve quando muda.
func set_clock(text: String) -> void:
	if clock_label.text != text:
		clock_label.text = text

## Texto do relógio — para os testes.
func clock_text() -> String:
	return clock_label.text

## Fase 2 — coleta.
func set_near_item(item_name: String) -> void:
	collect_hint.text = item_name
	collect_hint.visible = true
	collect_button.visible = true


func clear_near_item() -> void:
	collect_hint.visible = false
	collect_button.visible = false


func set_inventory(inv: Inventory) -> void:
	_last_inventory = inv
	for c in inventory_rows.get_children():
		c.queue_free()
	var lines := inv.lines()
	if lines.is_empty():
		var empty := Label.new()
		empty.text = "(vazia)"
		empty.add_theme_font_size_override("font_size", 16)
		empty.add_theme_color_override("font_color", Color(0.75, 0.72, 0.62))
		inventory_rows.add_child(empty)
		inventory_bg.size = Vector2(260, 58)
		return
	for t in Inventory.DISPLAY_ORDER:
		var c := inv.count(t)
		if c <= 0:
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var icon := TextureRect.new()
		icon.texture = load("res://assets/icons/%s.svg" % t)
		icon.custom_minimum_size = Vector2(22, 22)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = Inventory.item_color(t)
		row.add_child(icon)
		var lab := Label.new()
		lab.text = "%s: %d" % [Inventory.item_name(t), c]
		lab.add_theme_font_size_override("font_size", 17)
		lab.add_theme_color_override("font_color", Color(0.92, 0.88, 0.75))
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lab)
		# Fase 2 — uso de itens: lata, garrafa e curativo têm botão USAR
		# na própria linha; na Fase 2, item 5, os itens CRIADOS também:
		# bandagem cura, tocha acende, kit repara o taco (ver main).
		if t in ["lata_comida", "garrafa_agua", "curativo", "bandagem", "tocha", "kit_reparo"]:
			var use_btn := Button.new()
			use_btn.text = "USAR"
			use_btn.custom_minimum_size = Vector2(64, 26)
			use_btn.add_theme_font_size_override("font_size", 15)
			use_btn.add_theme_color_override("font_color", Color(1, 1, 1))
			var ubg := StyleBoxFlat.new()
			ubg.bg_color = Color(0.25, 0.45, 0.15, 0.95)
			ubg.set_corner_radius_all(6)
			use_btn.add_theme_stylebox_override("normal", ubg)
			var upress := ubg.duplicate() as StyleBoxFlat
			upress.bg_color = Color(0.35, 0.6, 0.2, 0.95)
			use_btn.add_theme_stylebox_override("pressed", upress)
			use_btn.add_theme_stylebox_override("hover", upress)
			use_btn.add_theme_stylebox_override("focus", upress)
			var tt: String = t
			use_btn.pressed.connect(func() -> void: use_requested.emit(tt))
			row.add_child(use_btn)
		inventory_rows.add_child(row)
	inventory_bg.size = Vector2(260, 30 + lines.size() * 28 + 8)


## Texto do inventário ("Nome: N" por linha) — para os testes.
func inventory_text() -> String:
	var inv := _last_inventory
	if inv == null:
		return ""
	return "\n".join(inv.lines())


## Subtítulo da tela de morte — para os testes conferirem a causa.
func death_cause_text() -> String:
	return _death_sub.text


func show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.visible = true
	_toast_timer = 2.0


func play_pickup() -> void:
	if _pickup.stream != null:
		_pickup.play()
	UserSettings.vibrate(20)


## Fase 2 — sons de comer/beber/curar (CC0; nada sintetizado fingido).
func play_eat() -> void:
	if _eat.stream != null:
		_eat.play()
	UserSettings.vibrate(20)


func play_drink() -> void:
	if _drink.stream != null:
		_drink.play()
	UserSettings.vibrate(20)


func play_heal() -> void:
	if _heal.stream != null:
		_heal.play()
	UserSettings.vibrate(20)

## Fase 2 — armas: balanço (sempre que o golpe sai), impacto (só
## quando o golpe acerta um zumbi) e corpo caindo (quando o zumbi
## morre). Sons CC0 reais (SpritePilot) — nada sintetizado.
func play_swing() -> void:
	if _swing.stream != null:
		_swing.play()


func play_hit() -> void:
	if _hit.stream != null:
		_hit.play()
	UserSettings.vibrate(25)


func play_fall() -> void:
	if _fall.stream != null:
		_fall.play()


## Fase 2 — crafting (item 5): som de criar (metal + ferramenta CC0).
func play_craft() -> void:
	if _craft.stream != null:
		_craft.play()
	UserSettings.vibrate(20)


## Fase 2 — crafting (item 5): abre o painel de receitas e PAUSA o
## jogo (como a pausa — o jogador mexe no inventário sem ser atacado).
## Fechar despausa. O main chama open_craft (não o botão direto) para
## barrar a abertura com o jogador morto.
func open_craft() -> void:
	refresh_craft_panel()
	craft_panel.visible = true
	get_tree().paused = true


func close_craft() -> void:
	craft_panel.visible = false
	get_tree().paused = false


func is_craft_open() -> bool:
	return craft_panel.visible


## Atualiza as linhas de ingredientes ("Pano 1/2 · Álcool 1/1") e o
## aspecto do botão Criar: com materiais, normal; sem, acinzentado
## (o toque continua emitindo — o main responde "Faltam materiais").
func refresh_craft_panel() -> void:
	var inv := _last_inventory
	for recipe_id in Crafting.RECIPE_ORDER:
		var parts: Array[String] = []
		for item_type in Crafting.recipe_ingredients(recipe_id):
			var need: int = int(Crafting.recipe_ingredients(recipe_id)[item_type])
			var have := 0
			if inv != null:
				have = inv.count(item_type)
			parts.append("%s %d/%d" % [Inventory.item_name(item_type), have, need])
		var lab := _craft_ing_labels.get(recipe_id) as Label
		if lab != null:
			lab.text = " · ".join(parts)
		var btn := _craft_buttons.get(recipe_id) as Button
		if btn != null:
			var can := inv != null and Crafting.can_craft(inv, recipe_id)
			btn.modulate = Color(1, 1, 1, 1) if can else Color(0.55, 0.55, 0.55, 1)


## Botão Criar de uma receita — para os testes.
func craft_button_for(recipe_id: String) -> Button:
	return _craft_buttons.get(recipe_id) as Button


## Texto dos ingredientes de uma receita — para os testes.
func craft_ingredients_text(recipe_id: String) -> String:
	var lab := _craft_ing_labels.get(recipe_id) as Label
	return lab.text if lab != null else ""


## Fase 2 — crafting (item 5): mostra quanto tempo de tocha resta
## ("TOCHA — 98 s"); some quando apaga. Só escreve quando muda.
func set_torch(seconds_left: float) -> void:
	if seconds_left > 0.0:
		var text := "TOCHA — %d s" % int(ceil(seconds_left))
		if torch_label.text != text:
			torch_label.text = text
		torch_label.visible = true
	else:
		torch_label.visible = false
		torch_label.text = ""


## Texto da tocha — para os testes.
func torch_text() -> String:
	return torch_label.text


## Fase 2 — armas: mostra a arma equipada ("TACO — 30/30") e o botão
## ATACAR; sem arma, os dois somem.
func set_weapon(weapon_display_name: String, durability: int, max_durability: int) -> void:
	weapon_label.text = "%s — %d/%d" % [weapon_display_name, durability, max_durability]
	weapon_label.visible = true
	attack_button.visible = true


func clear_weapon() -> void:
	weapon_label.text = ""
	weapon_label.visible = false
	attack_button.visible = false


## Texto da arma ("TACO — 30/30") — para os testes.
func weapon_text() -> String:
	return weapon_label.text

## Fade-in de abertura: a cena do jogo nasce preta e revela o mapa.
## Cobre qualquer quadro inicial (ex.: o 1º frame antes da câmera
## assentar) — o jogador só vê preto -> jogo, nunca um quadro vazio.
func fade_in() -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 0.0, 0.30)

func refresh_placeholder_banner() -> void:
	placeholder_banner.visible = CharacterFactory.using_placeholder

## Tela de morte EXISTENTE — a causa só muda o subtítulo quando a
## morte foi por fome ou sede (morte por zumbi mantém o texto atual).
func show_death_screen(cause: String = "") -> void:
	if cause == "fome":
		_death_sub.text = "Você morreu de fome."
	elif cause == "sede":
		_death_sub.text = "Você morreu de sede."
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
	# Com o menu de crafting aberto, o botão de pausa FECHA o menu
	# (e despausa) em vez de empilhar a pausa por cima dele.
	if craft_panel.visible:
		_play_click()
		close_craft()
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
	craft_panel.visible = false
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.35)
	tw.tween_callback(_change_to_menu)

func _change_to_menu() -> void:
	get_tree().change_scene_to_file("res://scenes/menu.tscn")
