extends Node3D

## Fase 1: spawn dos zumbis, contadores, morte e reinício.

const ZOMBIE_KINDS := ["zombie_male", "zombie_female"]

var player: Player
var hud: Hud
var joystick: TouchJoystick
var camera_rig: Node3D
var zombies: Array[Zombie] = []

func _ready() -> void:
	UserSettings.current().apply()
	player = $Player
	hud = $HUD
	joystick = $Joystick
	camera_rig = $CameraRig
	camera_rig.target = player
	camera_rig.snap_to_target()
	hud.fade_in()
	player.health_changed.connect(hud.set_health)
	player.died.connect(_on_player_died)
	hud.restart_requested.connect(_on_restart_requested)
	hud.menu_requested.connect(hud.go_to_menu)
	_spawn_zombies()
	hud.set_zombie_count(zombies.size())
	hud.refresh_placeholder_banner()

func _spawn_zombies() -> void:
	var spawns := $ZombieSpawns.get_children()
	var i := 0
	for spawn in spawns:
		if spawn is Marker3D:
			var kind: String = ZOMBIE_KINDS[i % ZOMBIE_KINDS.size()]
			var z := Zombie.create(player, kind, spawn.global_position)
			add_child(z)
			zombies.append(z)
			i += 1

func _process(_delta: float) -> void:
	if not player.dead:
		player.move_input = joystick.output
	var alive := 0
	for z in zombies:
		if z.alive:
			alive += 1
	hud.set_zombie_count(alive)

func _on_player_died() -> void:
	hud.show_death_screen()

func _on_restart_requested() -> void:
	get_tree().reload_current_scene()
