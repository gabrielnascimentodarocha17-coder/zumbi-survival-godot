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

## --- Agressividade noturna (Fase 2, item 3) ---
## A noite os zumbis ficam mais rapidos e farejam de mais longe:
##   perseguicao 2,2 -> 3,0 m/s (o jogador corre a 3,0 m/s: a noite
##   ele NAO escapa so correndo em linha reta);
##   deteccao 8 -> 12 m; desistencia 12 -> 16 m;
##   cooldown de ataque 1,0 -> 0,7 s.
## Os valores sao interpolados por night_factor() (0,0 de dia, 1,0 de
## noite, rampa suave no entardecer/amanhecer) — de dia tudo volta
## exatamente aos valores da 1.0.4. Vagar continua 0,6 m/s sempre.
const NIGHT_CHASE_SPEED := 3.0
const NIGHT_DETECTION_RADIUS := 12.0
const NIGHT_LOSE_RADIUS := 16.0
const NIGHT_ATTACK_COOLDOWN := 0.7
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
const WANDER_SPEED_SCALE := WANDER_SPEED / SHAMBLE_NATURAL_SPEED # ~1,09
const ATTACK_STRIKE_TIME := 0.45 # dano no momento do golpe
## 1.2.0 (Fase 3): avanço (lunge) durante a janela do golpe — o
## zumbi avança ~0,35 m em direção ao jogador (0,78 m/s durante
## os 0,45 s até o dano), sem atravessá-lo (para a 0,6 m). Antes
## ele ficava parado ao lado do jogador enquanto atacava.
const LUNGE_DISTANCE := 0.35
const LUNGE_SPEED := LUNGE_DISTANCE / ATTACK_STRIKE_TIME
const LUNGE_MIN_DIST := 0.6
## 1.1.0 FLUIDEZ: blend 0,12 -> 0,28 s + rampa de speed_scale (mesmo
## motivo do player: a perseguicao entrava/saia num frame; o quadril
## parava em 1 frame e os pes deslizavam — medido no probe).
const ANIM_BLEND := 0.28
const SCALE_RAMP_RATE := 6.0

enum State { IDLE, WANDER, CHASE, ATTACK }

## Fase 2 — armas: zumbis agora TÊM vida (antes nunca morriam).
## 100 de vida; o taco dá 34 por golpe — 3 golpes matam (34+34+34).
## Ao morrer o zumbi tomba (tween de 0,35 s), fica caído ~1,2 s,
## afunda no chão (0,45 s) e é liberado. O contador "Zumbis: N" do
## HUD conta só os vivos (main já contava z.alive todo frame).
signal died

const MAX_HEALTH := 100

var target: Player = null
var kind := "zombie_male"
var alive := true
var health := MAX_HEALTH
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
var _scale_cur := 1.0
var _scale_target := 1.0
## Dessincronização: cada zumbi nasce numa fase aleatória do ciclo e
## com uma pequena variação de velocidade (+-8%). Antes os 6 nasciam
## juntos e tocavam o mesmo clip ao mesmo tempo (efeito "clone").
var _phase := 0.0
var _speed_jitter := 1.0
## Fase 2, item 3: fator de noite (0,0 dia — 1,0 noite), aplicado por
## main.gd a partir de DayNightCycle.night_factor(). De dia e 0,0 e
## todos os getters abaixo devolvem os valores da 1.0.4.
var _night_factor := 0.0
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
	# 1.1.0: rampa de speed_scale (ver _set_anim); o Attack usa
	# _play_once (1,0x, sem rampa) e nao passa por aqui.
	_scale_cur = move_toward(_scale_cur, _scale_target, SCALE_RAMP_RATE * delta)
	if _anim != null and _anim.is_playing() and _current_anim != _anim_attack:
		_anim.speed_scale = _scale_cur
	_attack_timer -= delta
	if _strike_pending:
		_strike_timer -= delta
		if _strike_timer <= 0.0:
			_strike_pending = false
			if target != null and not target.dead:
				var d: float = (target.global_position - global_position).length()
				if d <= ATTACK_RANGE + 0.4:
					target.take_damage(ATTACK_DAMAGE, true)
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
	# Histerese: entra no raio de deteccao, so sai depois do raio de
	# desistencia. Os dois raios crescem a noite (ver getters).
	if not chasing and dist <= detection_radius():
		chasing = true
	elif chasing and dist > lose_radius():
		chasing = false
	if chasing:
		if dist > ATTACK_RANGE:
			state = State.CHASE
			var dir := to.normalized()
			velocity.x = dir.x * chase_speed()
			velocity.z = dir.z * chase_speed()
			_face(dir, delta)
			_set_anim(_anim_walk, chase_speed() / SHAMBLE_NATURAL_SPEED * _speed_jitter)
		else:
			state = State.ATTACK
			_face(to.normalized(), delta)
			_update_attack()
			# Lunge: durante a janela do golpe (até o dano, 0,45 s)
			# o zumbi avança em direção ao jogador — sem ele o
			# ataque parecia parado. Para a 0,6 m (não atravessa)
			# e para quando o golpe cai (_strike_pending=false).
			if _strike_pending and dist > LUNGE_MIN_DIST:
				var dir := to.normalized()
				velocity.x = dir.x * LUNGE_SPEED
				velocity.z = dir.z * LUNGE_SPEED
			else:
				velocity.x = 0.0
				velocity.z = 0.0
	else:
		state = State.WANDER
		_update_wander(delta)
	_apply_gravity(delta)
	move_and_slide()

func _update_attack() -> void:
	# Golpe visível: toca o clip Attack 1x e aplica o dano no instante
	# do golpe (0,45 s), não no início do cooldown. A noite o cooldown
	# cai para 0,7 s (ver attack_cooldown()).
	if _attack_timer <= 0.0:
		_attack_timer = attack_cooldown()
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
	_scale_target = speed_scale
	if _current_anim == anim_name and _anim.is_playing():
		return
	_anim.speed_scale = _scale_cur
	_anim.play(anim_name, ANIM_BLEND)
	_current_anim = anim_name
	var anim: Animation = _anim.get_animation(anim_name)
	if anim != null and anim.loop_mode != Animation.LOOP_NONE:
		_anim.seek(_phase * anim.length, true)

## Toca um clip sem loop 1x do início (golpe). Sem seek de fase.
func _play_once(anim_name: String, speed_scale: float) -> void:
	if _anim == null or anim_name == "":
		return
	# 1.1.0: o golpe e 1,0x; sincroniza a rampa para nao voltar a 4,0x
	# no proximo _set_anim (o _scale_cur ficou no valor da perseguicao).
	_scale_cur = speed_scale
	_scale_target = speed_scale
	_anim.speed_scale = speed_scale
	_anim.play(anim_name, ANIM_BLEND)
	_current_anim = anim_name

## Fase 2, item 3 — agressividade noturna. main.gd chama set_night()
## todo frame com DayNightCycle.night_factor(); os getters interpolam
## entre o valor de dia (fator 0,0) e o de noite (fator 1,0). De dia
## os valores sao exatamente os da 1.0.4.
func set_night(factor: float) -> void:
	_night_factor = clampf(factor, 0.0, 1.0)

func night_factor() -> float:
	return _night_factor

func chase_speed() -> float:
	return lerpf(SPEED, NIGHT_CHASE_SPEED, _night_factor)

## Fase 2 — armas: recebe dano do taco do jogador. Morto não recebe
## mais dano (o golpe que mata já foi o último) e não ataca mais:
## _physics_process retorna antes de tudo quando not alive.
func take_damage(amount: int) -> void:
	if not alive:
		return
	health = maxi(0, health - amount)
	if health <= 0:
		_die()


func _die() -> void:
	alive = false
	chasing = false
	state = State.IDLE
	velocity = Vector3.ZERO
	# Não bloqueia mais ninguém: jogador e zumbis passam por cima do
	# corpo caído (a colisão sólida de um morto só atrapalharia).
	collision_layer = 0
	collision_mask = 0
	if _anim != null:
		_anim.stop()
	died.emit()
	# Tomba para frente (0,35 s), fica caído 1,2 s, afunda no chão
	# (0,45 s) e some — legível a 9,33 m, sem sumiço instantâneo.
	var tw := create_tween()
	tw.tween_property(_visual, "rotation:x", -PI / 2.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_interval(1.2)
	tw.tween_property(_visual, "position:y", -1.2, 0.45)
	tw.tween_callback(queue_free)

func detection_radius() -> float:
	return lerpf(DETECTION_RADIUS, NIGHT_DETECTION_RADIUS, _night_factor)

func lose_radius() -> float:
	return lerpf(LOSE_RADIUS, NIGHT_LOSE_RADIUS, _night_factor)

func attack_cooldown() -> float:
	return lerpf(ATTACK_COOLDOWN, NIGHT_ATTACK_COOLDOWN, _night_factor)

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
