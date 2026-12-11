class_name Player
extends CharacterBody3D

signal health_changed(value: int, max_value: int)
signal died

const SPEED := 3.0
const GRAVITY := 22.0

## --- Animação (medido no Blender 5.3, GLB player.glb, rig 52 ossos, mocap CMU) ---
## Run:  passo ~0,69 m, ciclo 1,07 s (2 passos) -> velocidade natural ~1,33 m/s
##      (velocidade do pé na fase de apoio: média ~1,05, máx ~1,46 m/s)
## Walk: passo ~0,62 m, ciclo 1,13 s -> velocidade natural ~1,15 m/s
## 1.0.4: SPEED 5,0 -> 3,0. A 5,0 m/s o Run precisava de scale 3,76, que
## dava 7,05 passos/s (máx. humano ~4,5) — cadência ilegível, a marcha
## piscava 7x por segundo. A 3,0 m/s o scale é 2,26 e a cadência é
## 4,24 passos/s, com o pé casado ao chão (3,0 m/s = pé 1,33 x 2,26).
## O zumbi continua a 2,2 m/s (mais lento que o jogador) e a detecção
## 8 m / desistência 12 m não muda.
## Idle: 2,0 s, pés parados (pose em pé de verdade desde a 1.0.4).
## ATENÇÃO: os clips chegam do import com loop_mode = NONE (o Godot só
## marca loop por sufixo no nome). Sem corrigir, o clip toca 1x e congela
## na pose final enquanto o jogador continua andando. O _ready() abaixo
## força LOOP_LINEAR nos clips de locomoção/idle em tempo de execução.
const RUN_NATURAL_SPEED := 1.33
const RUN_SPEED_SCALE := SPEED / RUN_NATURAL_SPEED # ~2,26 (1.0.4; era 3,76)
const ANIM_BLEND := 0.18

var max_health := 100
var health := 100
var dead := false
## Vetor do joystick virtual (x: direita, y: baixo). Zero = sem toque.
var move_input := Vector2.ZERO

var _visual: Node3D
var _anim: AnimationPlayer
var _anim_idle := ""
var _anim_run := ""
var _anim_walk := ""
var _current_anim := ""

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
			if "idle" in lower:
				_anim_idle = anim_name
			elif "run" in lower:
				_anim_run = anim_name
			elif "walk" in lower:
				_anim_walk = anim_name
		# Os clips de locomoção/idle precisam de loop; o import deixa NONE.
		for n in [_anim_idle, _anim_run, _anim_walk]:
			if n != "":
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		_set_anim(_anim_idle, 1.0)

func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector3.ZERO
		_set_anim(_anim_idle, 1.0)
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
		# A 3,0 m/s o clip certo é Run com o pé casado ao chão.
		# Fallback: Walk com o mesmo scale (nunca Walk a 1,0x, que desliza).
		if _anim_run != "":
			_set_anim(_anim_run, RUN_SPEED_SCALE)
		elif _anim_walk != "":
			_set_anim(_anim_walk, RUN_SPEED_SCALE)
	else:
		# Parado: Idle em loop. Nunca _anim.stop() (congelava no meio
		# da pose, sem Idle).
		_set_anim(_anim_idle, 1.0)

## Troca de animação com blend suave. Se já é o clip atual, só ajusta
## o speed_scale (sem reiniciar o ciclo do zero a cada frame).
func _set_anim(anim_name: String, speed_scale: float) -> void:
	if _anim == null or anim_name == "":
		return
	if _current_anim == anim_name and _anim.is_playing():
		_anim.speed_scale = speed_scale
		return
	_anim.speed_scale = speed_scale
	_anim.play(anim_name, ANIM_BLEND)
	_current_anim = anim_name

## Para os testes (tools/test_fase1.gd).
func current_anim_name() -> String:
	if _anim == null:
		return ""
	return _anim.current_animation

func anim_speed_scale() -> float:
	if _anim == null:
		return 0.0
	return _anim.speed_scale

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
