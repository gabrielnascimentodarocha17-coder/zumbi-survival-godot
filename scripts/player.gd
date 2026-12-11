class_name Player
extends CharacterBody3D

signal health_changed(value: int, max_value: int)
signal died
## Fase 2 — fome/sede: caem com o tempo de jogo (só em _physics_process,
## então pausar o jogo congela a queda; morto também não drena).
signal hunger_changed(value: float, max_value: float)
signal thirst_changed(value: float, max_value: float)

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
## 1.1.0 FLUIDEZ: blend 0,18 -> 0,32 s + rampa de speed_scale (antes o
## scale pulava 1,0 -> 2,26 num frame: o quadril parava/arrancava em
## 1 frame enquanto os pes deslizavam ~12 frames — medido no probe).
## A rampa (6,0/s) leva ~0,21 s de 1,0 a 2,26; somada ao blend, a
## transicao Idle<->Run dura ~0,5 s sem tranco e sem pe patinando.
const ANIM_BLEND := 0.32
const SCALE_RAMP_RATE := 6.0

var max_health := 100
var health := 100
var dead := false
## Fase 2 — fome/sede/vida. Taxas registradas (jogável, não punitivo):
## fome esvazia em ~10 min (100/600 s), sede em ~7 min (100/420 s).
## Com os dois cheios o jogador tem ~7 min antes de qualquer dano;
## comer/beber são ações de rotina, não emergência constante.
## Vida cai 2/s por necessidade zerada (4/s com as duas zeradas).
const MAX_HUNGER := 100.0
const MAX_THIRST := 100.0
const HUNGER_DRAIN_PER_SEC := 100.0 / 600.0
const THIRST_DRAIN_PER_SEC := 100.0 / 420.0
const STARVE_DAMAGE_PER_SEC := 2.0
## Quanto cada item restaura (registrado; ver main.try_use_item).
const EAT_RESTORE := 35.0
const DRINK_RESTORE := 40.0
const HEAL_RESTORE := 40
var hunger := 100.0
var thirst := 100.0
## Causa da morte ("", "fome" ou "sede") — a tela de morte existente
## mostra a causa quando é por necessidade zerada.
var death_cause := ""
var _starve_accum := 0.0
## Fase 2 — coleta: inventário guardado no jogador.
var inventory := Inventory.new()
## Vetor do joystick virtual (x: direita, y: baixo). Zero = sem toque.
var move_input := Vector2.ZERO

## Fase 2 — armas (item 4). NÃO existe ataque sem arma: o jogador
## nunca teve soco — a arma É o ataque. Sem taco equipado, ATACAR
## não faz nada (o botão nem aparece no HUD).
## Valores registrados (ver RELATORIO.md da fase):
##   dano 34/golpe, zumbi com 100 de vida = 3 golpes matam;
##   alcance 2,0 m, arco frontal (dot > 0,2, ~78° para cada lado);
##   cooldown 0,6 s (sem spam de dano); balanço 0,35 s, dano aos 0,18 s;
##   durabilidade 30 golpes — depois o taco quebra.
## O jogador NÃO tem clip de ataque: o balanço é procedural — o taco
## (preso à mão direita via BoneAttachment3D) varre na horizontal e
## o tronco gira junto (twist). Se o balanço ficar feio, a arma não
## entra (portão de qualidade) — ver o vídeo de prova.
signal weapon_changed
signal attack_hit(hit_count: int)
signal weapon_broken

const ATTACK_RANGE := 2.0
const ATTACK_DAMAGE := 34
const ATTACK_COOLDOWN := 0.6
const SWING_DURATION := 0.35
## Instante do golpe: 0,25 s (progresso 0,71) — é quando o barril
## passa pela frente (yaw ≈ π) no balanço com smoothstep. Ver
## tools/dump_bat.gd: a ponta do taco aponta para o zumbi nesse
## instante, não antes nem depois.
const SWING_HIT_TIME := 0.25
const ATTACK_ARC_DOT := 0.2
const WEAPON_MAX_DURABILITY := 30
## Geometria do balanço (medida, não palpite — ver tools/dump_bat.gd):
## o +Y do osso mixamorig_RightHand aponta para BAIXO (ao longo do
## braço). ATENÇÃO: no jogo o esqueleto está girado 180° em Y em
## relação ao GLB cru (mão direita em +0,24 no jogo, -0,24 no GLB):
## no espaço do osso EM JOGO, frente = +X, trás = -X, cima = -Y.
## A primeira versão usou o mapeamento do GLB cru e errou duas vezes:
## (1) o tilt virava o barril para cima, quase paralelo ao eixo do
## giro — a ponta se mexia 0,25 m num balanço inteiro; (2) o giro
## varria o barril para TRÁS, para longe do zumbi.
## Agora o barril fica QUASE HORIZONTAL apontando para trás (tilt em
## Z de +2,09 rad = 30° acima da horizontal) e o giro em Y varre
## 0,3 -> 3,83 rad: começa atrás do ombro direito, passa pela FRENTE
## (π) no instante do golpe (0,25 s, dot ≈ +1 medido) e termina à
## esquerda — um balanço de beisebol de verdade, com o tronco girando
## junto. Depois do golpe o taco volta à pose de descanso em 0,2 s.
const BAT_REST_YAW := 0.3
const SWING_START_YAW := 0.3
const SWING_END_YAW := 3.83
const RECOVER_DURATION := 0.2

## --- Tocha (Fase 2, item 5 — crafting) ---
## A tocha é criada com madeira + pano e acende ao usar (botão USAR
## na mochila). Dura 120 s reais e depois apaga sozinha (o jogador
## pode acender outra, se tiver). Luz quente ao redor do jogador
## (OmniLight3D) + chama emissiva na mão esquerda — visível de dia,
## mas feita para a noite, quando o mapa fica escuro.
## Decisão registrada: dura 120 s, NÃO até o amanhecer — 120 s é
## previsível e testável; "até o amanhecer" variaria de 0 a 150 s
## conforme a hora em que fosse acesa.
const TORCH_DURATION := 120.0
const TORCH_LIGHT_ENERGY := 2.2
const TORCH_LIGHT_RANGE := 9.0
## Quanto o kit de reparo devolve de durabilidade ao taco.
const REPAIR_AMOUNT := 15
## Quanto a bandagem criada cura ao usar (+50, contra +40 do
## curativo pronto — gastar pano + álcool tem que valer a pena).
const BANDAGE_HEAL := 50

signal torch_burned_out

var torch_lit := false
var torch_time_left := 0.0
var _torch_holder: Node3D = null
var _torch_light: OmniLight3D = null
var _torch_flame: MeshInstance3D = null
var _torch_t := 0.0
var weapon_equipped := false
var weapon_name := ""
var weapon_durability := 0
## Zumbis da partida (main atribui depois do spawn): o golpe procura
## alvos aqui — o jogador não conhece a cena, só a lista.
var zombies: Array[Zombie] = []

var _attack_cooldown := 0.0
var _swing_timer := 0.0
var _swing_hit_done := false
var _swing_twist := 0.0
var _recover_timer := 0.0
var _recover_from_yaw := 0.0
var _recover_from_twist := 0.0
var _facing_yaw := 0.0
var _bat_attach: BoneAttachment3D = null
var _bat_pivot: Node3D = null
var _bat_tilt: Node3D = null

var _visual: Node3D
var _anim: AnimationPlayer
var _anim_idle := ""
var _anim_run := ""
var _anim_walk := ""
var _current_anim := ""
var _scale_cur := 1.0
var _scale_target := 1.0

# Direção para onde a câmera isométrica olha (offset (12,16,12) -> -x,-z).
const CAM_FORWARD := Vector3(-0.7071, 0.0, -0.7071)
const CAM_RIGHT := Vector3(0.7071, 0.0, -0.7071)

func _ready() -> void:
	_visual = CharacterFactory.build_character("player")
	add_child(_visual)
	_facing_yaw = _visual.rotation.y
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
		_swing_timer = 0.0
		_swing_twist = 0.0
		_visual.rotation.y = _facing_yaw
		_set_anim(_anim_idle, 1.0)
		return
	_tick_needs(delta)
	_update_torch(delta)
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
	_scale_cur = move_toward(_scale_cur, _scale_target, SCALE_RAMP_RATE * delta)
	if _anim != null and _anim.is_playing():
		_anim.speed_scale = _scale_cur
	move_and_slide()
	if dir.length() > 0.1:
		var target_yaw := atan2(-dir.x, -dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 12.0 * delta)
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
	# Fase 2 — armas: o balanço roda aqui (pausa junto com a árvore)
	# e o twist do tronco é somado ao yaw da direção — nunca
	# acumulado: _facing_yaw guarda a direção, _swing_twist o golpe.
	_update_attack(delta)
	_visual.rotation.y = _facing_yaw + _swing_twist

## Troca de animação com blend suave. Se já é o clip atual, só ajusta
## o speed_scale (sem reiniciar o ciclo do zero a cada frame).
## 1.1.0: o speed_scale NÃO pula — ele persegue o alvo numa rampa
## (aplicada em _physics_process), para o pé não arrancar/patinar.
func _set_anim(anim_name: String, speed_scale: float) -> void:
	if _anim == null or anim_name == "":
		return
	_scale_target = speed_scale
	if _current_anim == anim_name and _anim.is_playing():
		return
	_anim.speed_scale = _scale_cur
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

## --- Fome/sede (Fase 2, item 2) ---
## Dreno por segundo de jogo. Roda em _physics_process, que o Godot
## pausa junto com a árvore — com o jogo pausado (ou morto) nada cai.
func _tick_needs(delta: float) -> void:
	hunger = maxf(0.0, hunger - HUNGER_DRAIN_PER_SEC * delta)
	thirst = maxf(0.0, thirst - THIRST_DRAIN_PER_SEC * delta)
	hunger_changed.emit(hunger, MAX_HUNGER)
	thirst_changed.emit(thirst, MAX_THIRST)
	var starving := 0
	if hunger <= 0.0:
		starving += 1
	if thirst <= 0.0:
		starving += 1
	if starving == 0:
		_starve_accum = 0.0
		return
	# A causa é registrada ANTES do dano que pode matar, para a tela
	# de morte saber o motivo. Fome tem prioridade se as duas zeraram.
	death_cause = "fome" if hunger <= 0.0 else "sede"
	_starve_accum += STARVE_DAMAGE_PER_SEC * starving * delta
	while _starve_accum >= 1.0 and not dead:
		_starve_accum -= 1.0
		take_damage(1)


## Restaura fome/sede. Devolve false (sem consumir nada) se a barra já
## está cheia — o chamador (main) mostra o toast e NÃO gasta o item.
func restore_hunger(amount: float) -> bool:
	if dead or hunger >= MAX_HUNGER:
		return false
	hunger = minf(MAX_HUNGER, hunger + amount)
	hunger_changed.emit(hunger, MAX_HUNGER)
	return true


func restore_thirst(amount: float) -> bool:
	if dead or thirst >= MAX_THIRST:
		return false
	thirst = minf(MAX_THIRST, thirst + amount)
	thirst_changed.emit(thirst, MAX_THIRST)
	return true

## --- Tocha e reparo (Fase 2, item 5 — crafting) ---

## Acende a tocha (chamado por main.try_use_item ao usar 1 tocha da
## mochila). Devolve false se já está acesa ou se o jogador morreu.
func light_torch() -> bool:
	if dead or torch_lit:
		return false
	torch_lit = true
	torch_time_left = TORCH_DURATION
	_torch_t = 0.0
	_ensure_torch_nodes()
	_torch_holder.visible = true
	return true


## Tempo restante da tocha, em segundos — para o HUD e os testes.
func torch_seconds_left() -> float:
	return torch_time_left if torch_lit else 0.0


## Energia atual da luz da tocha (0 se apagada) — para os testes.
func torch_light_energy() -> float:
	if not torch_lit or _torch_light == null:
		return 0.0
	return _torch_light.light_energy


## Monta a tocha na mão esquerda do jogador: cabo + chama emissiva
## (esfera achatada, laranja) + luz quente. A chama é um mesh simples
## com emissão — não um GLB: a tocha é um efeito de luz, e um modelo
## detalhado de tocha não leria melhor a 9,33 m que a chama emissiva
## com a luz tremendo (ver RELATORIO.md).
func _ensure_torch_nodes() -> void:
	if _torch_holder != null:
		return
	_torch_holder = Node3D.new()
	_torch_holder.name = "Torch"
	_torch_holder.position = Vector3(-0.30, 1.05, 0.05)
	_torch_holder.visible = false
	_visual.add_child(_torch_holder)
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.03
	cyl.bottom_radius = 0.035
	cyl.height = 0.55
	stick.mesh = cyl
	stick.position = Vector3(0, -0.15, 0)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.35, 0.22, 0.10)
	wood.roughness = 0.9
	stick.material_override = wood
	_torch_holder.add_child(stick)
	_torch_flame = MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.09
	flame_mesh.height = 0.22
	_torch_flame.mesh = flame_mesh
	_torch_flame.position = Vector3(0, 0.22, 0)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.55, 0.10)
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.45, 0.05)
	flame_mat.emission_energy_multiplier = 3.0
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_torch_flame.material_override = flame_mat
	_torch_holder.add_child(_torch_flame)
	_torch_light = OmniLight3D.new()
	_torch_light.light_color = Color(1.0, 0.62, 0.28)
	_torch_light.light_energy = TORCH_LIGHT_ENERGY
	_torch_light.omni_range = TORCH_LIGHT_RANGE
	_torch_light.omni_attenuation = 1.2
	_torch_light.shadow_enabled = false
	_torch_light.position = Vector3(0, 0.25, 0)
	_torch_holder.add_child(_torch_light)


## Avança o pavio: a luz treme (flicker suave) e apaga aos 120 s.
## Roda em _physics_process — pausado, o tempo da tocha congela
## junto com o jogo (como fome/sede e o ciclo dia/noite).
func _update_torch(delta: float) -> void:
	if not torch_lit:
		return
	torch_time_left -= delta
	_torch_t += delta
	if torch_time_left <= 0.0:
		torch_time_left = 0.0
		torch_lit = false
		if _torch_holder != null:
			_torch_holder.visible = false
		torch_burned_out.emit()
		return
	if _torch_light != null:
		_torch_light.light_energy = TORCH_LIGHT_ENERGY + sin(_torch_t * 13.0) * 0.25 + sin(_torch_t * 29.0) * 0.15
	if _torch_flame != null:
		var s := 1.0 + sin(_torch_t * 17.0) * 0.12
		_torch_flame.scale = Vector3(s, 1.0 + sin(_torch_t * 23.0) * 0.15, s)


## Repara o taco (+15 de durabilidade, máx. 30). Devolve false sem
## taco equipado ou com o taco já inteiro — o chamador (main) mostra
## o toast e NÃO gasta o kit.
func repair_weapon(amount: int = REPAIR_AMOUNT) -> bool:
	if dead or not weapon_equipped:
		return false
	if weapon_durability >= WEAPON_MAX_DURABILITY:
		return false
	weapon_durability = mini(WEAPON_MAX_DURABILITY, weapon_durability + amount)
	weapon_changed.emit()
	return true


## --- Armas (Fase 2, item 4) ---

## Direção para onde o jogador olha (frente do modelo, -Z local).
## Para os testes (e para o arco do golpe): o zumbi tem que estar
## nesta direção, dentro do alcance.
func facing_dir() -> Vector3:
	var yaw := _facing_yaw
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Equipa o taco (chamado por main.try_collect ao pegar o item).
## Se já tem um taco, o novo substitui: durabilidade volta a 30
## (é um taco novo, não um conserto do velho).
func equip_weapon() -> void:
	if dead:
		return
	if weapon_equipped:
		weapon_durability = WEAPON_MAX_DURABILITY
		weapon_changed.emit()
		return
	weapon_equipped = true
	weapon_name = "Taco de beisebol"
	weapon_durability = WEAPON_MAX_DURABILITY
	_attach_bat()
	weapon_changed.emit()


## Prende o taco na mão direita do jogador. O GLB do taco vem EM PÉ
## (cabo na origem, barril para +Y): o tilt de 180° em X vira o
## barril para cima no espaço do osso (o +Y do osso da mão aponta
## para baixo, ao longo do braço) e a inclinação em Z deita o barril
## para trás, sobre o ombro, na pose de descanso. O pivot varre o
## taco na horizontal durante o golpe (ver _update_attack).
## Sem esqueleto (placeholder): o taco vai para a mão aproximada.
func _attach_bat() -> void:
	var packed: PackedScene = load("res://models/items/taco_beisebol.glb")
	if packed == null:
		push_error("Player: taco_beisebol.glb ausente — arma sem modelo")
		return
	var bat := packed.instantiate() as Node3D
	var skel := CharacterFactory.find_skeleton(_visual)
	if skel != null:
		_bat_attach = BoneAttachment3D.new()
		_bat_attach.bone_name = "mixamorig_RightHand"
		skel.add_child(_bat_attach)
		_bat_pivot = Node3D.new()
		_bat_pivot.name = "BatPivot"
		_bat_attach.add_child(_bat_pivot)
	else:
		_bat_pivot = Node3D.new()
		_bat_pivot.name = "BatPivot"
		_bat_pivot.position = Vector3(-0.25, 1.0, 0.0)
		_visual.add_child(_bat_pivot)
	_bat_tilt = Node3D.new()
	_bat_tilt.name = "BatTilt"
	# Barril quase horizontal: Rz(+1,52) leva o +Y do taco (barril)
	# para (-0,96, 0,05, 0) no espaço do osso — -X (trás), quase
	# sem componente vertical. O giro em Y então varre o barril num
	# plano quase horizontal: ele sobe de -17° (descanso) para +10°
	# (golpe), na altura do peito do zumbi. O tilt anterior (+2,09)
	# deixava o barril 45° para cima no golpe (uppercut, não taco).
	_bat_tilt.rotation = Vector3(0.0, 0.0, 1.52)
	_bat_pivot.add_child(_bat_tilt)
	# A mão segura o taco 0,12 m acima do knob (cabo na origem do GLB).
	bat.position = Vector3(0.0, -0.12, 0.0)
	_bat_tilt.add_child(bat)
	_bat_pivot.rotation.y = BAT_REST_YAW


## Dispara o golpe (botão ATACAR do HUD). Devolve false sem arma,
## morto ou em cooldown — sem spam de dano. Cada golpe gasta 1 de
## durabilidade; o taco quebra no FIM do golpe que zerou a
## durabilidade (o golpe ainda acerta — ver _update_attack).
func try_attack() -> bool:
	if dead or not weapon_equipped or _attack_cooldown > 0.0:
		return false
	_attack_cooldown = ATTACK_COOLDOWN
	_swing_timer = SWING_DURATION
	_swing_hit_done = false
	weapon_durability -= 1
	weapon_changed.emit()
	return true


## Avança o balanço: varre o taco (smoothstep, rápido no meio),
## gira o tronco junto e aplica o dano no instante do golpe
## (0,25 s, quando o barril passa pela frente). Depois do golpe o
## taco volta à pose de descanso em 0,2 s (sem snap). Sem o taco
## equipado não há balanço.
func _update_attack(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _swing_timer > 0.0:
		_swing_timer -= delta
		var progress := clampf(1.0 - _swing_timer / SWING_DURATION, 0.0, 1.0)
		var eased := progress * progress * (3.0 - 2.0 * progress)
		if _bat_pivot != null:
			_bat_pivot.rotation.y = lerpf(SWING_START_YAW, SWING_END_YAW, eased)
		_swing_twist = lerpf(0.35, -0.35, eased)
		if not _swing_hit_done and progress >= SWING_HIT_TIME / SWING_DURATION:
			_swing_hit_done = true
			_apply_swing_hit()
		if _swing_timer <= 0.0:
			_swing_timer = 0.0
			_recover_timer = RECOVER_DURATION
			_recover_from_yaw = SWING_END_YAW
			_recover_from_twist = -0.35
			if weapon_equipped and weapon_durability <= 0:
				_break_weapon()
		return
	if _recover_timer > 0.0:
		_recover_timer -= delta
		var rp := clampf(1.0 - _recover_timer / RECOVER_DURATION, 0.0, 1.0)
		if _bat_pivot != null:
			_bat_pivot.rotation.y = lerpf(_recover_from_yaw, BAT_REST_YAW, rp)
		_swing_twist = lerpf(_recover_from_twist, 0.0, rp)
		if _recover_timer <= 0.0:
			_recover_timer = 0.0
			_swing_twist = 0.0
			if _bat_pivot != null:
				_bat_pivot.rotation.y = BAT_REST_YAW


## O golpe acerta zumbis vivos a até 2,0 m, na frente do jogador
## (arco de ~78° para cada lado). Golpe fora de alcance não acerta
## nada; zumbi atrás não é atingido. Emite attack_hit quando pelo
## menos um zumbi é atingido (o main toca o som de impacto).
func _apply_swing_hit() -> void:
	var hits := 0
	var fwd := facing_dir()
	for z in zombies:
		if not is_instance_valid(z):
			continue
		if not z.alive:
			continue
		var to := z.global_position - global_position
		to.y = 0.0
		var d := to.length()
		if d <= ATTACK_RANGE and d > 0.01 and to.normalized().dot(fwd) > ATTACK_ARC_DOT:
			z.take_damage(ATTACK_DAMAGE)
			hits += 1
	if hits > 0:
		attack_hit.emit(hits)


## O taco quebrou (durabilidade zerada): some da mão e do HUD.
func _break_weapon() -> void:
	weapon_equipped = false
	weapon_name = ""
	weapon_durability = 0
	if _bat_attach != null:
		_bat_attach.queue_free()
		_bat_attach = null
	elif _bat_pivot != null:
		_bat_pivot.queue_free()
	_bat_pivot = null
	_bat_tilt = null
	weapon_changed.emit()
	weapon_broken.emit()
