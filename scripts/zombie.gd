class_name Zombie
extends CharacterBody3D

const SPEED := 2.2
const ATTACK_RANGE := 1.6
const ATTACK_DAMAGE := 10
const ATTACK_COOLDOWN := 1.0
const GRAVITY := 22.0

var target: Player = null
var kind := "zombie_male"
var alive := true

var _attack_timer := 0.0
var _visual: Node3D
var _anim: AnimationPlayer
var _anim_name_walk := ""

static func create(p_target: Player, p_kind: String, p_position: Vector3) -> Zombie:
	var z := Zombie.new()
	z.target = p_target
	z.kind = p_kind
	z.position = p_position
	return z

func _ready() -> void:
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.7
	shape.shape = capsule
	shape.position = Vector3(0, 0.95, 0)
	add_child(shape)
	_visual = CharacterFactory.build_character(kind)
	add_child(_visual)
	_anim = CharacterFactory.find_anim_player(_visual)
	if _anim != null:
		for anim_name in _anim.get_animation_list():
			var lower := anim_name.to_lower()
			if "walk" in lower or "shamble" in lower or "andar" in lower:
				_anim_name_walk = anim_name
				break

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector3.ZERO
		return
	_attack_timer -= delta
	if target == null or target.dead:
		_apply_gravity(delta)
		move_and_slide()
		_play_walk(false)
		return
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	if dist > ATTACK_RANGE:
		var dir := to.normalized()
		velocity.x = dir.x * SPEED
		velocity.z = dir.z * SPEED
		var target_yaw := atan2(-dir.x, -dir.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 8.0 * delta)
		_play_walk(true)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
		_play_walk(false)
		if _attack_timer <= 0.0:
			_attack_timer = ATTACK_COOLDOWN
			target.take_damage(ATTACK_DAMAGE)
	_apply_gravity(delta)
	move_and_slide()

func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta

func _play_walk(walking: bool) -> void:
	if _anim == null or _anim_name_walk == "":
		return
	if walking and not _anim.is_playing():
		_anim.play(_anim_name_walk)
	elif not walking and _anim.is_playing():
		_anim.stop()
