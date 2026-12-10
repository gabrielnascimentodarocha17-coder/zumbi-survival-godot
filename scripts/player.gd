class_name Player
extends CharacterBody3D

signal health_changed(value: int, max_value: int)
signal died

const SPEED := 5.0
const GRAVITY := 22.0

var max_health := 100
var health := 100
var dead := false
## Vetor do joystick virtual (x: direita, y: baixo). Zero = sem toque.
var move_input := Vector2.ZERO

var _visual: Node3D
var _anim: AnimationPlayer
var _anim_name_walk := ""

# Direção para onde a câmera isométrica olha (offset (12,16,12) -> -x,-z).
const CAM_FORWARD := Vector3(-0.7071, 0.0, -0.7071)
const CAM_RIGHT := Vector3(0.7071, 0.0, -0.7071)

func _ready() -> void:
	_visual = CharacterFactory.build_character("player")
	add_child(_visual)
	_anim = CharacterFactory.find_anim_player(_visual)
	if _anim != null:
		for anim_name in _anim.get_animation_list():
			var lower := anim_name.to_lower()
			if "walk" in lower or "run" in lower or "andar" in lower:
				_anim_name_walk = anim_name
				break

func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector3.ZERO
		return
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_input.length() > 0.05:
		input_vec = move_input
	var dir := CAM_RIGHT * input_vec.x + CAM_FORWARD * (-input_vec.y)
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if dir.length() > 0.1:
		var target_yaw := atan2(-dir.x, -dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 12.0 * delta)
		_play_walk(true)
	else:
		_play_walk(false)

func _play_walk(walking: bool) -> void:
	if _anim == null or _anim_name_walk == "":
		return
	if walking and not _anim.is_playing():
		_anim.play(_anim_name_walk)
	elif not walking and _anim.is_playing():
		_anim.stop()

func take_damage(amount: int) -> void:
	if dead:
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0:
		dead = true
		died.emit()

func heal(amount: int) -> void:
	if dead:
		return
	health = mini(max_health, health + amount)
	health_changed.emit(health, max_health)
