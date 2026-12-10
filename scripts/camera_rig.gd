extends Node3D

## Rig de câmera isométrica: offset fixo, olha sempre o jogador,
## segue com lerp suave. NUNCA gira com o toque.

@export var offset := Vector3(12.0, 16.0, 12.0)
@export var follow_speed := 5.0

var target: Node3D = null
var _cam: Camera3D

func _ready() -> void:
	_cam = $Camera3D

func snap_to_target() -> void:
	if target == null:
		return
	global_position = target.global_position + offset
	_look()

func _process(delta: float) -> void:
	if target == null:
		return
	var goal := target.global_position + offset
	var t := 1.0 - exp(-follow_speed * delta)
	global_position = global_position.lerp(goal, t)
	_look()

func _look() -> void:
	if target == null:
		return
	_cam.look_at(target.global_position + Vector3(0, 1.0, 0), Vector3.UP)
