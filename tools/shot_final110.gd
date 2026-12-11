extends SceneTree

## Prova visual final da 1.1.0 (integração: Fase 2 itens 1-5 + fluidez v5).
## Roda com Xvfb:
##   xvfb-run -a godot --fixed-fps 60 --path . -s tools/shot_final110.gd
## Salva /tmp/shot_final110_<tag>.png e sai.
## - dia: jogo de dia, HUD completo (VIDA/FOME/SEDE, relógio, MOCHILA)
## - run: jogador correndo (Run v5, rampa de fluidez ativa)
## - criar: painel CRIAR ITENS aberto (jogo pausado)
## - noite_tocha: 23:00 com a tocha acesa (poça de luz quente)
## - equipado: taco na mão, ATACAR + "TACO — 30/30"
## - golpe: quadro do balanço no instante do golpe (0,25 s)
## - morto: zumbi tombado após 3 golpes, contador "Zumbis: 5"

var _frames := 0
var _game: Node = null


func _snap(tag: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("/tmp/shot_final110_%s.png" % tag)
	print("SHOT final110 %s frame=%d" % [tag, _frames])


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/game.tscn")
	_game = packed.instantiate()
	root.add_child(_game)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		var p = _game.get_node("Player")
		for z in _game.zombies:
			z.global_position = p.global_position + Vector3(25, 0, 0)
			z.velocity = Vector3.ZERO
		p.health = 85
		p.hunger = 60.0
		p.thirst = 55.0
		p.health_changed.emit(85, 100)
		p.inventory = Inventory.new()
		p.inventory.add("lata_comida", 1)
		p.inventory.add("garrafa_agua", 1)
		p.inventory.add("curativo", 1)
		p.inventory.add("pano", 2)
		p.inventory.add("alcool", 2)
		p.inventory.add("madeira", 2)
		p.inventory.add("metal", 2)
		_game.get_node("HUD").set_inventory(p.inventory)
		_game.day_night.set_time(12.0, 1)
		print("SETUP dia 12:00 vida=85 fome=60 sede=55 inv=9 itens")
	if _frames == 30:
		_snap("dia")
		print("HUD relogio='%s' mochila='%s'" % [_game.get_node("HUD").clock_text(), _game.get_node("HUD").inventory_text()])
	if _frames == 32:
		Input.action_press("move_up")
	if _frames == 50:
		_snap("run")
		var p2 = _game.get_node("Player")
		print("RUN anim='%s' scale=%.2f" % [p2.current_anim_name(), p2.anim_speed_scale()])
	if _frames == 52:
		Input.action_release("move_up")
	if _frames == 60:
		_game.get_node("HUD").open_craft()
		print("CRIAR aberto pausado=%s" % str(paused))
	if _frames == 80:
		_snap("criar")
	if _frames == 85:
		_game.get_node("HUD").close_craft()
		print("CRIAR tocha=%s" % str(_game.try_craft("tocha")))
	if _frames == 90:
		_game.day_night.set_time(23.0, 1)
		print("USAR tocha=%s acesa=%s luz=%.2f" % [str(_game.try_use_item("tocha")), str(_game.get_node("Player").torch_lit), _game.get_node("Player").torch_light_energy()])
	if _frames == 110:
		_snap("noite_tocha")
		print("NOITE relogio='%s' sol=%.2f lua=%.2f" % [_game.get_node("HUD").clock_text(), _game.day_night.sun_energy(), _game.day_night.moon_energy()])
	if _frames == 115:
		var taco: Node = null
		for item in _game.items:
			if item.item_type == "taco_beisebol":
				taco = item
				break
		_game.get_node("Player").global_position = taco.global_position + Vector3(1.0, 0, 0)
		_game.get_node("Player").velocity = Vector3.ZERO
	if _frames == 130:
		_snap("taco_mundo")
	if _frames == 132:
		_game.try_collect()
		print("COLETOU taco equipado=%s" % str(_game.get_node("Player").weapon_equipped))
	if _frames == 150:
		_snap("equipado")
	if _frames == 152:
		var z = _game.zombies[0]
		var p3 = _game.get_node("Player")
		z.global_position = p3.global_position + p3.facing_dir() * 1.5
		z.velocity = Vector3.ZERO
		print("ZUMBI a 1,5 m na frente vida=%d" % z.health)
	if _frames == 155:
		_game.try_attack()
	if _frames == 172:
		_snap("golpe")
	if _frames == 175:
		print("GOLPE zumbi vida=%d (esperado 66)" % _game.zombies[0].health)
	if _frames == 192:
		_game.try_attack()
	if _frames == 230:
		_game.try_attack()
	if _frames == 300:
		var z2 = _game.zombies[0]
		print("DEPOIS 3 golpes: zumbi vida=%d vivo=%s contador='%s'" % [z2.health, str(z2.alive), _game.get_node("HUD").zombie_label.text])
		_snap("morto")
		print("SHOT_DONE final110")
		quit(0)
	return false
