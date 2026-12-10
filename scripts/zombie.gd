class_name Zombie
extends CharacterBody3D

const SPEED := 2.2
const ATTACK_RANGE := 1.6
const ATTACK_DAMAGE := 10
const ATTACK_COOLDOWN := 1.0
const GRAVITY := 22.0

## --- Sistema de detecção (pedido do Gabriel, 1.0.3) ---
## Antes os zumbis perseguiam de qualquer lugar do mapa. Agora:
##   detecção a ~8 m  (a câmera está a 9,33 m: 8 m é "perto" na tela);
##   histerese: só desiste quando o jogador passa de ~12 m (sem
##   liga/desliga na borda do raio);
##   sem alvo por perto: VAGA devagar pelo mapa (não fica parado).
const DETECTION_RADIUS := 8.0
const LOSE_RADIUS := 12.0
const WANDER_SPEED := 0.6
const WANDER_BOUND := 37.0 # mapa 80x80, muros em +-40; margem de sobra
const WANDER_REPICK_MIN := 4.0
const WANDER_REPICK_MAX := 9.0

## --- Animação (medido no Blender 5.3, GLBs zombie_male/female.glb,
## rig 52 ossos, mocap CMU; os dois GLBs têm os mesmos clips/durações) ---
## Walk_Shamble: passo ~0,62 m, ciclo 2,27 s (2 passos) -> natural ~0,55 m/s
##      (pé na fase de apoio: média ~0,46, máx ~0,92 m/s)
## Attack: 1,0 s, pés quase parados, mão esquerda avança ~0,43 m e sobe
##      (pico do golpe ~0,45-0,50 s); dano aplicado nesse instante.
## Idle: 2,0 s, pés parados.
## Os clips chegam do import com loop_mode = NONE: sem corrigir, o
## shamble toca 1x e congela na pose final. O _ready() força LOOP_LINEAR
## em Walk_Shamble/Idle em tempo de execução (Attack fica sem loop: 1x
## por golpe). Antes o zumbi também não tinha Idle e o dano era aplicado
## por timer sem nenhuma animação de ataque visível.
const SHAMBLE_NATURAL_SPEED := 0.55
const CHASE_SPEED_SCALE := SPEED / SHAMBLE_NATURAL_SPEED # ~4,0
const WANDER_SPEED_SCALE := WANDER_SPEED / SHAMBLE_NATURAL_SPEED # ~1,09
const ATTACK_STRIKE_TIME := 0.45 # dano no momento do golpe
const ANIM_BLEND := 0.12

enum State { IDLE, WANDER, CHASE, ATTACK }

var target: Player = null
var kind := "zombie_male"
var alive := true
## Estado atual (para HUD/testes). chasing é a histerese: true entre
## a detecção (8 m) e a desistência (12 m).
var state: State = State.WANDER
var chasing := false

var _attack_timer := 0.0
var _strike_timer := 0.0
var _strike_pending := false
var _visual: Node3D
var _anim: AnimationPlayer
var _anim_walk := ""
var _anim_idle := ""
var _anim_attack := ""
var _current_anim := ""
## Dessincronização: cada zumbi nasce numa fase aleatória do ciclo e
## com uma pequena variação de velocidade (+-8%). Antes os 6 nasciam
## juntos e tocavam o mesmo clip ao mesmo tempo (efeito "clone").
var _phase := 0.0
var _speed_jitter := 1.0
var _wander_target := Vector3.ZERO
var _wander_timer := 0.0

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
			if "shamble" in lower or "walk" in lower or "andar" in lower:
				_anim_walk = anim_name
			elif "idle" in lower:
				_anim_idle = anim_name
			elif "attack" in lower:
				_anim_attack = anim_name
		for n in [_anim_walk, _anim_idle]:
			if n != "":
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		if _anim_attack != "":
			_anim.get_animation(_anim_attack).loop_mode = Animation.LOOP_NONE
	_phase = randf()
	_speed_jitter = randf_range(0.92, 1.08)
	_pick_wander_target()
	_set_anim(_anim_walk, WANDER_SPEED_SCALE)

func _physics_process(delta: float) -> void:
	if not alive:
		velocity = Vector3.ZERO
		return
	_attack_timer -= delta
	if _strike_pending:
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_strike_pending = false
			if target != null and not target.dead:
				var d: float = (target.global_position - global_position).length()
				if d <= ATTACK_RANGE + 0.4:
					target.take_damage(ATTACK_DAMAGE)
	if target == null or target.dead:
		chasing = false
		state = State.IDLE
		_apply_gravity(delta)
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		_set_anim(_anim_idle, 1.0)
		return
	var to := target.global_position - global_position
	to.y = 0.0
	var dist := to.length()
	# Histerese: entra a 8 m, só sai depois de 12 m.
	if not chasing and dist <= DETECTION_RADIUS:
		chasing = true
	elif chasing and dist > LOSE_RADIUS:
		chasing = false
	if chasing:
		if dist > ATTACK_RANGE:
			state = State.CHASE
			var dir := to.normalized()
			velocity.x = dir.x * SPEED
			velocity.z = dir.z * SPEED
			_face(dir, delta)
			_set_anim(_anim_walk, CHASE_SPEED_SCALE * _speed_jitter)
		else:
			state = State.ATTACK
			velocity.x = 0.0
			velocity.z = 0.0
			_face(to.normalized(), delta)
			_update_attack()
	else:
		state = State.WANDER
		_update_wander(delta)
	_apply_gravity(delta)
	move_and_slide()

func _update_attack() -> void:
	# Golpe visível: toca o clip Attack 1x e aplica o dano no instante
	# do golpe (0,45 s), não no início do cooldown.
	if _attack_timer <= 0.0:
		_attack_timer = ATTACK_COOLDOWN
		_strike_timer = ATTACK_STRIKE_TIME
		_strike_pending = true
		_play_once(_anim_attack, 1.0)
	elif not _anim.is_playing() or _current_anim != _anim_attack:
		# Entre um golpe e outro, Idle (não congela na pose do ataque).
		if _current_anim != _anim_idle:
			_set_anim(_anim_idle, 1.0)

func _update_wander(delta: float) -> void:
	_wander_timer -= delta
	var to := _wander_target - global_position
	to.y = 0.0
	if to.length() < 0.6 or _wander_timer <= 0.0:
		_pick_wander_target()
		to = _wander_target - global_position
		to.y = 0.0
	var dir := to.normalized()
	velocity.x = dir.x * WANDER_SPEED
	velocity.z = dir.z * WANDER_SPEED
	_face(dir, delta)
	_set_anim(_anim_walk, WANDER_SPEED_SCALE * _speed_jitter)

func _pick_wander_target() -> void:
	_wander_target = Vector3(
		randf_range(-WANDER_BOUND, WANDER_BOUND), 0.0,
		randf_range(-WANDER_BOUND, WANDER_BOUND))
	_wander_timer = randf_range(WANDER_REPICK_MIN, WANDER_REPICK_MAX)

func _face(dir: Vector3, delta: float) -> void:
	if dir.length() < 0.01:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	_visual.rotation.y = lerp_angle(_visual.rotation.y, target_yaw, 8.0 * delta)

func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= GRAVITY * delta

## Troca de animação com blend suave. Clip em loop: entra na fase
## aleatória deste zumbi (dessincroniza os 6). Se já é o clip atual,
## só ajusta o speed_scale, sem reiniciar o ciclo.
func _set_anim(anim_name: String, speed_scale: float) -> void:
	if _anim == null or anim_name == "":
		return
	if _current_anim == anim_name and _anim.is_playing():
		_anim.speed_scale = speed_scale
		return
	_anim.speed_scale = speed_scale
	_anim.play(anim_name, ANIM_BLEND)
	_current_anim = anim_name
	var anim: Animation = _anim.get_animation(anim_name)
	if anim != null and anim.loop_mode != Animation.LOOP_NONE:
		_anim.seek(_phase * anim.length, true)

## Toca um clip sem loop 1x do início (golpe). Sem seek de fase.
func _play_once(anim_name: String, speed_scale: float) -> void:
	if _anim == null or anim_name == "":
		return
	_anim.speed_scale = speed_scale
	_anim.play(anim_name, ANIM_BLEND)
	_current_anim = anim_name

## Para os testes (tools/test_fase1.gd).
func current_anim_name() -> String:
	if _anim == null:
		return ""
	return _anim.current_animation

func anim_position() -> float:
	if _anim == null:
		return 0.0
	return _anim.current_animation_position

func anim_speed_scale() -> float:
	if _anim == null:
		return 0.0
	return _anim.speed_scale
