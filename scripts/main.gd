extends Node3D

## Fase 1: spawn dos zumbis, contadores, morte e reinício.
## Fase 2: coleta de recursos (itens espalhados, botão COLETAR por
## proximidade, inventário no jogador + HUD).

const ZOMBIE_KINDS := ["zombie_male", "zombie_female"]

var player: Player
var hud: Hud
var joystick: TouchJoystick
var camera_rig: Node3D
var zombies: Array[Zombie] = []
## Fase 2 — dia/noite.
var day_night: DayNightCycle
## Fase 2 — coleta.
var items: Array[PickupItem] = []
var nearest_item: PickupItem = null

func _ready() -> void:
	UserSettings.current().apply()
	player = $Player
	hud = $HUD
	joystick = $Joystick
	camera_rig = $CameraRig
	day_night = $DayNight
	camera_rig.target = player
	camera_rig.snap_to_target()
	hud.fade_in()
	hud.set_clock(day_night.clock_text())
	player.health_changed.connect(hud.set_health)
	player.hunger_changed.connect(hud.set_hunger)
	player.thirst_changed.connect(hud.set_thirst)
	player.died.connect(_on_player_died)
	hud.restart_requested.connect(_on_restart_requested)
	hud.menu_requested.connect(hud.go_to_menu)
	hud.collect_requested.connect(try_collect)
	hud.use_requested.connect(try_use_item)
	hud.craft_menu_requested.connect(_on_craft_menu_requested)
	hud.craft_requested.connect(try_craft)
	hud.attack_requested.connect(try_attack)
	hud.jump_requested.connect(try_jump)
	player.weapon_changed.connect(_on_weapon_changed)
	player.torch_burned_out.connect(_on_torch_burned_out)
	player.attack_hit.connect(_on_attack_hit)
	player.weapon_broken.connect(_on_weapon_broken)
	_spawn_zombies()
	player.zombies = zombies
	hud.set_zombie_count(zombies.size())
	hud.refresh_placeholder_banner()
	_spawn_items()
	hud.set_inventory(player.inventory)
	hud.set_hunger(player.hunger, Player.MAX_HUNGER)
	hud.set_thirst(player.thirst, Player.MAX_THIRST)

func _spawn_zombies() -> void:
	var spawns := $ZombieSpawns.get_children()
	var i := 0
	for spawn in spawns:
		if spawn is Marker3D:
			var kind: String = ZOMBIE_KINDS[i % ZOMBIE_KINDS.size()]
			var z := Zombie.create(player, kind, spawn.global_position)
			add_child(z)
			zombies.append(z)
			z.died.connect(hud.play_fall)
			i += 1

func _spawn_items() -> void:
	var spawner := PickupSpawner.new()
	add_child(spawner)
	items = spawner.spawn_all(self, $Map, player)

func _process(_delta: float) -> void:
	## Fase 3 (1.2.0) — câmera em terceira pessoa: o jogador anda
	## para onde a câmera olha (joystick relativo à câmera).
	player.camera_yaw = camera_rig.yaw
	if not player.dead:
		player.move_input = joystick.output
	## Fase 2 — armas: zumbis mortos somem da cena ~2 s depois de
	## cair (queue_free no fim do tween de morte). A lista é podada
	## aqui todo frame — sem isso, set_night/contagem tocariam numa
	## instância liberada e o log encheria de erro.
	for i in range(zombies.size() - 1, -1, -1):
		if not is_instance_valid(zombies[i]):
			zombies.remove_at(i)
	## Fase 2 — dia/noite: o ciclo congela na morte (na pausa ele ja
	## congela sozinho: DayNightCycle usa o process_mode padrao). O
	## relogio do HUD e o fator de noite dos zumbis sao atualizados aqui.
	day_night.hold = player.dead
	hud.set_clock(day_night.clock_text())
	hud.set_torch(player.torch_seconds_left())
	var night := day_night.night_factor()
	for z in zombies:
		z.set_night(night)
	var alive := 0
	for z in zombies:
		if z.alive:
			alive += 1
	hud.set_zombie_count(alive)
	_update_nearest_item()

## Item coletável mais próximo dentro do raio (2,0 m). Sem auto-coleta:
## o botão só aparece; coletar exige tocar em COLETAR.
func _update_nearest_item() -> void:
	nearest_item = null
	if player.dead:
		hud.clear_near_item()
		return
	var best := INF
	for item in items:
		if item.collected:
			continue
		var d := item.distance_to_player()
		if d <= PickupItem.PICKUP_RADIUS and d < best:
			best = d
			nearest_item = item
	if nearest_item != null:
		hud.set_near_item(Inventory.item_name(nearest_item.item_type))
	else:
		hud.clear_near_item()

## Coleta o item mais próximo (chamado pelo botão COLETAR do HUD).
## Devolve false se não há item ao alcance (ex.: tocar longe não faz
## nada — o botão nem aparece longe, mas o método é defensivo).
func try_collect() -> bool:
	if player.dead or nearest_item == null:
		return false
	if nearest_item.collected or nearest_item.distance_to_player() > PickupItem.PICKUP_RADIUS:
		return false
	var item := nearest_item
	var item_type := item.item_type
	# Fase 2 — armas: o taco não vai para a mochila — equipa direto
	# no jogador (e o HUD mostra a arma + o botão ATACAR). Pegar um
	# segundo taco com um equipado troca por um taco novo (30/30).
	if item_type == "taco_beisebol":
		items.erase(item)
		item.collect()
		nearest_item = null
		hud.clear_near_item()
		player.equip_weapon()
		hud.show_toast("Pegou: Taco de beisebol")
		hud.play_pickup()
		return true
	player.inventory.add(item_type)
	items.erase(item)
	item.collect()
	nearest_item = null
	hud.clear_near_item()
	hud.set_inventory(player.inventory)
	hud.show_toast("Coletou: %s" % Inventory.item_name(item_type))
	hud.play_pickup()
	return true

## Fase 2 — armas: botão ATACAR do HUD. Sem taco equipado, morto ou
## em cooldown, não faz nada (player.try_attack decide). O som de
## balanço toca quando o golpe sai; o de impacto só quando acerta.
func try_attack() -> bool:
	if player.dead or not player.weapon_equipped:
		return false
	if player.try_attack():
		hud.play_swing()
		return true
	return false


## Fase 3 — pulo: botão PULAR do HUD. Morto não pula; no ar não há
## pulo duplo (player.try_jump decide). Sem som próprio (não há
## asset de pulo; nada sintetizado fingido).
func try_jump() -> bool:
	if player.dead:
		return false
	return player.try_jump()


func _on_weapon_changed() -> void:
	if player.weapon_equipped:
		hud.set_weapon("TACO", player.weapon_durability, Player.WEAPON_MAX_DURABILITY)
	else:
		hud.clear_weapon()


func _on_attack_hit(_hit_count: int) -> void:
	hud.play_hit()


func _on_weapon_broken() -> void:
	hud.show_toast("O taco quebrou!")


## Fase 2 — crafting (item 5): a tocha apagou sozinha aos 120 s.
func _on_torch_burned_out() -> void:
	hud.show_toast("A tocha apagou")
	hud.set_torch(0.0)


## Fase 2 — crafting (item 5): abrir o menu CRIAR. Morto não abre.
func _on_craft_menu_requested() -> void:
	if player.dead:
		return
	hud.open_craft()


## Fase 2 — crafting (item 5): criar 1 receita. Consome os materiais
## e adiciona o item criado; sem materiais, não cria nada, não consome
## nada e o toast explica. Devolve false se nada foi criado.
func try_craft(recipe_id: String) -> bool:
	if player.dead:
		return false
	if not Crafting.craft(player.inventory, recipe_id):
		hud.show_toast("Faltam materiais")
		return false
	hud.set_inventory(player.inventory)
	hud.refresh_craft_panel()
	hud.show_toast("Criou: %s" % Inventory.item_name(Crafting.recipe_result(recipe_id)))
	hud.play_craft()
	return true

func _on_player_died() -> void:
	hud.show_death_screen(player.death_cause)

## Fase 2 — uso de itens (botão USAR na linha da mochila). Consome 1
## unidade e restaura a barra correspondente. Se a barra já está cheia,
## NÃO consome o item — mostra um toast explicando. Devolve false se
## nada foi consumido.
func try_use_item(item_type: String) -> bool:
	if player.dead:
		return false
	match item_type:
		"lata_comida":
			if player.hunger >= Player.MAX_HUNGER:
				hud.show_toast("Fome já está cheia")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.restore_hunger(Player.EAT_RESTORE)
			hud.set_inventory(player.inventory)
			hud.show_toast("Comeu: Lata de comida (+%d fome)" % int(Player.EAT_RESTORE))
			hud.play_eat()
			return true
		"garrafa_agua":
			if player.thirst >= Player.MAX_THIRST:
				hud.show_toast("Sede já está cheia")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.restore_thirst(Player.DRINK_RESTORE)
			hud.set_inventory(player.inventory)
			hud.show_toast("Bebeu: Garrafa de água (+%d sede)" % int(Player.DRINK_RESTORE))
			hud.play_drink()
			return true
		"curativo":
			if player.health >= player.max_health:
				hud.show_toast("Vida já está cheia")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.heal(Player.HEAL_RESTORE)
			hud.set_inventory(player.inventory)
			hud.show_toast("Usou: Curativo (+%d vida)" % Player.HEAL_RESTORE)
			hud.play_heal()
			return true
		# Fase 2 — crafting (item 5): os itens CRIADOS usam o mesmo
		# botão USAR da mochila. Bandagem cura +50 (mais que o
		# curativo +40); tocha acende por 120 s; kit repara o taco.
		"bandagem":
			if player.health >= player.max_health:
				hud.show_toast("Vida já está cheia")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.heal(Player.BANDAGE_HEAL)
			hud.set_inventory(player.inventory)
			hud.show_toast("Usou: Bandagem (+%d vida)" % Player.BANDAGE_HEAL)
			hud.play_heal()
			return true
		"tocha":
			if player.torch_lit:
				hud.show_toast("A tocha já está acesa")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.light_torch()
			hud.set_inventory(player.inventory)
			hud.set_torch(player.torch_seconds_left())
			hud.show_toast("Acendeu a tocha (120 s)")
			return true
		"kit_reparo":
			if not player.weapon_equipped:
				hud.show_toast("Você não tem taco para reparar")
				return false
			if player.weapon_durability >= Player.WEAPON_MAX_DURABILITY:
				hud.show_toast("O taco já está inteiro")
				return false
			if not player.inventory.remove(item_type):
				return false
			player.repair_weapon()
			hud.set_inventory(player.inventory)
			hud.show_toast("Reparou o taco (+%d)" % Player.REPAIR_AMOUNT)
			hud.play_craft()
			return true
	hud.show_toast("Não dá para usar isso agora")
	return false

func _on_restart_requested() -> void:
	get_tree().reload_current_scene()
