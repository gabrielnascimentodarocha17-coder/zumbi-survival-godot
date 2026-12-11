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
## 1.2.0 (Fase 3): o Run agora é o jog da Quaternius (UAL, CC0),
## retargetado para o rig Mixamo (ver RELATORIO.md). O jog tem
## cadência natural de 2,14 passos/s e pé em apoio a 5,2 m/s; a
## 3,0 m/s o passo tem 1,40 m e a excursão do pé no clip é 1,24 m
## — o scale 1,0 casa o passo com o chão. O scale que casaria o
## pé (3,0/5,2 = 0,58) derrubaria a cadência para 1,24 passos/s
## (câmera lenta); o scale 1,0 mantém a cadência e aceita algum
## deslize do pé no apoio. O CMU (1.0.4) precisava de 2,26.
const RUN_SPEED_SCALE := 1.0
## 1.1.0 FLUIDEZ: blend 0,18 -> 0,32 s + rampa de speed_scale (antes o
## scale pulava 1,0 -> 2,26 num frame: o quadril parava/arrancava em
## 1 frame enquanto os pes deslizavam ~12 frames — medido no probe).
## A rampa (6,0/s) leva ~0,21 s de 1,0 a 2,26; somada ao blend, a
## transicao Idle<->Run dura ~0,5 s sem tranco e sem pe patinando.
const ANIM_BLEND := 0.32
const SCALE_RAMP_RATE := 6.0

## --- Fase 3 — pulo / vault (pular janela) / subir em coisas (mantle) ---
## Pulo: JUMP_VELOCITY 6,8 m/s com GRAVITY 22 da 1,05 m de apice
## (v^2/2g) e 0,62 s no ar — altura de um pulo com impulso correndo,
## o bastante para passar por cima do peitoril de 0,90 m da janela.
## Sem pulo duplo: try_jump so aceita no chao (o jogador pediu pulo,
## nao super-poder). A animacao vem de mocap livre Quaternius UAL
## (CC0) retargetada para o rig Mixamo — ver models/characters/
## player_jump.glb e o script de retarget no relatorio da fase.
## Vault: atravessar a janela (peitoril 0,90 m, verga 2,10 m) com a
## capsula encolhida para 1,05 m — a capsula cheia (1,70 m) nunca
## passa na abertura de 1,20 m. So dispara no ar, encostado na
## parede, e so se houver verga acima (poste/cerca nao tem verga e
## continuam bloqueando). Mantle: subir em obstaculo baixo (entulho
## 0,40 m, sucata 0,40 m, pneu 0,50 m, viga 0,58 m, parede caida) ao
## andar contra ele; poste (1,0 m), carro (1,7 m) e parede (3 m+)
## continuam bloqueando.
const JUMP_VELOCITY := 6.8
const JUMP_BLEND := 0.08
const CAPSULE_BOTTOM := 0.10
const VAULT_CAPSULE_HEIGHT := 1.05
const VAULT_DURATION := 0.55
const VAULT_MIN_TOP := 0.65
const VAULT_MAX_TOP := 1.05
const MANTLE_MAX_TOP := 0.75
const MANTLE_DURATION := 0.30
const JUMP_CLIPS := ["Jump_Takeoff", "Jump_Air", "Jump_Land"]

var _jump_queued := false
var _jump_queue_t := 0.0
var _jump_phase := 0 # 0 chao, 1 impulso, 2 no ar, 3 aterrissagem
var _takeoff_t := 0.0
var _land_t := 0.0
var _jump_start_y := 0.0
var _max_air_rise := 0.0
var _ground_y := 0.0 # superficie do chao onde o jogador esta
var _vault_active := false
var _vault_t := 0.0
var _vault_from := Vector3.ZERO
var _vault_to := Vector3.ZERO
var _vault_arc := 0.0
var _vault_dir := Vector3.ZERO
var _vault_count := 0
var _mantle_active := false
var _mantle_t := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_arc := 0.0
var _mantle_dir := Vector3.ZERO
var _mantle_count := 0
var _move_stall := 0
var _anim_jump_takeoff := ""
var _anim_jump_air := ""
var _anim_jump_land := ""
var _col_shape_node: CollisionShape3D = null
var _capsule: CapsuleShape3D = null
var _capsule_base_height := 1.7
var _capsule_base_y := 0.95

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
## O jogador TEM clip de ataque desde a 1.2.0: "Swing" (mocap
## Sword_Attack da Quaternius, subfaixa f4..f20). Antes o balanço
## era procedural — o taco varria na horizontal e o tronco girava
## junto (twist) — e no vídeo o taco "teleportava" de pose em pose,
## sem preparação nem continuação. O procedural foi removido: o
## clip faz o golpe, o taco fica fixo na mão (tilt 35°).
signal weapon_changed
signal attack_hit(hit_count: int)
signal weapon_broken

const ATTACK_RANGE := 2.0
const ATTACK_DAMAGE := 34
const ATTACK_COOLDOWN := 0.6
## 1.2.0 (Fase 3): o golpe agora é um clip REAL de mocap — o
## Sword_Attack da Quaternius (UAL, CC0), subfaixa f4..f20 (0,53 s),
## retargetado como "Swing". Wind-up (mão sobe), golpe diagonal
## para baixo (mão cruza na frente, quadril afunda 0,22 m) e
## continuação; o tronco gira no clip (não há mais twist
## procedural). O dano cai aos 0,27 s, quando a mão passa pelo
## ponto mais baixo do golpe (f12 da fonte = 8/30 s no clip).
const SWING_DURATION := 0.53
const SWING_HIT_TIME := 0.27
const ATTACK_ARC_DOT := 0.2
const WEAPON_MAX_DURABILITY := 30
## Geometria da pegada (medida, não palpite — ver tools/dump_bat.gd):
## o +Y do osso mixamorig_RightHand aponta para BAIXO (ao longo do
## braço). ATENÇÃO: no jogo o esqueleto está girado 180° em Y em
## relação ao GLB cru (mão direita em +0,24 no jogo, -0,24 no GLB):
## no espaço do osso EM JOGO, frente = +X, trás = -X, cima = -Y.
## 1.2.0: o taco NÃO fica mais horizontal atrás do ombro (tilt
## Rz 1,52) — andando ele flutuava na diagonal e mudava de pose a
## cada passo (ver DIAGNOSTICO.md da 1.1.0). Agora o barril aponta
## para BAIXO e para TRÁS ao lado do corpo, a ~35° da vertical
## (Rz 0,61): a ponta fica a ~0,20 m do chão, sem encostar, e o
## taco fica firme na mão enquanto o braço balança. O golpe é o
## clip Swing — não há mais varredura procedural do pivot nem
## twist do tronco; o pivot fica fixo no yaw de descanso.
const BAT_REST_YAW := 0.3
const BAT_TILT_Z := 0.61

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
var _hit_timer := 0.0
var _facing_yaw := 0.0
var _bat_attach: BoneAttachment3D = null
var _bat_pivot: Node3D = null
var _bat_tilt: Node3D = null

var _visual: Node3D
var _anim: AnimationPlayer
var _anim_idle := ""
var _anim_run := ""
var _anim_walk := ""
var _anim_swing := ""
var _anim_hit := ""
var _current_anim := ""
var _scale_cur := 1.0
var _scale_target := 1.0

# Fase 3 (1.2.0) — câmera em TERCEIRA PESSOA: o movimento é RELATIVO
# à câmera, não ao norte fixo do mapa. main.gd passa o yaw da câmera
# todo frame (camera_yaw); joystick para cima = andar para onde a
# câmera olha. Sem rig (testes que instanciam o jogador sozinho), o
# yaw 0 dá frente -Z. Antes: CAM_FORWARD/CAM_RIGHT fixos da isométrica
# (-0,7071, 0, -0,7071) / (0,7071, 0, -0,7071) — removidos.
var camera_yaw := 0.0

## Frente da câmera no plano do chão (para onde o joystick "para
## cima" move o jogador). Para os testes.
func camera_forward() -> Vector3:
	return Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))

func camera_right() -> Vector3:
	return Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))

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
			elif "swing" in lower:
				_anim_swing = anim_name
			elif "hit" in lower:
				_anim_hit = anim_name
		# Os clips de locomoção/idle precisam de loop; o import deixa NONE.
		for n in [_anim_idle, _anim_run, _anim_walk]:
			if n != "":
				_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		# Swing e Hit são one-shot (NONE): tocam 1x e a locomoção retoma.
		_set_anim(_anim_idle, 1.0)
	_load_jump_clips()
	# Fase 3 — capsula propria (duplicada: o SubResource da cena seria
	# compartilhado entre instancias) para encolher no vault e voltar.
	_col_shape_node = $CollisionShape3D
	if _col_shape_node != null and _col_shape_node.shape is CapsuleShape3D:
		_capsule = _col_shape_node.shape.duplicate() as CapsuleShape3D
		_col_shape_node.shape = _capsule
		_capsule_base_height = _capsule.height
		_capsule_base_y = _col_shape_node.position.y

func _physics_process(delta: float) -> void:
	if dead:
		velocity = Vector3.ZERO
		_swing_timer = 0.0
		_hit_timer = 0.0
		_visual.rotation.y = _facing_yaw
		_set_anim(_anim_idle, 1.0)
		# Fase 3: morrer no meio de um vault nao pode deixar a capsula
		# encolhida para o proximo renascimento.
		if _vault_active:
			_end_vault()
		_mantle_active = false
		return
	_tick_needs(delta)
	_update_torch(delta)
	# Fase 3 — vault/mantle: movimento roteirizado (a fisica so
	# resolve colisao); o resto do frame nao roda.
	if _vault_active or _mantle_active:
		_update_scripted_move(delta)
		_update_attack(delta)
		_visual.rotation.y = _facing_yaw
		return
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_input.length() > 0.05:
		input_vec = move_input
	var dir := camera_right() * input_vec.x + camera_forward() * (-input_vec.y)
	dir.y = 0.0
	if dir.length() > 1.0:
		dir = dir.normalized()
	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if is_on_floor():
		velocity.y = -0.5
		# Fase 3: o pulo sai daqui (o try_jump so enfileira; consumir
		# aqui evita que o -0,5 do chao coma a velocidade do pulo).
		# O buffer expira em 0,15 s: pulo pedido no ar nao dispara
		# sozinho ao aterrissar.
		if _jump_queued:
			_jump_queued = false
			_jump_queue_t = 0.0
			velocity.y = JUMP_VELOCITY
			_begin_jump()
	else:
		velocity.y -= GRAVITY * delta
		if _jump_queued:
			_jump_queue_t += delta
			if _jump_queue_t > 0.15:
				_jump_queued = false
				_jump_queue_t = 0.0
	_scale_cur = move_toward(_scale_cur, _scale_target, SCALE_RAMP_RATE * delta)
	if _anim != null and _anim.is_playing():
		_anim.speed_scale = _scale_cur
	move_and_slide()
	# Fase 3: chao de referencia (superficie, nao origem) e altura do pulo.
	if is_on_floor():
		_ground_y = global_position.y + CAPSULE_BOTTOM
	else:
		_max_air_rise = maxf(_max_air_rise, global_position.y - _jump_start_y)
	if dir.length() > 0.1:
		var target_yaw := atan2(-dir.x, -dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, target_yaw, 12.0 * delta)
	# Fase 3: no ar, encostado na parede, tenta o vault; no chao,
	# andando contra obstaculo baixo, tenta o mantle. O vault/mantle
	# assume o movimento no proximo frame (aqui so dispara).
	if not is_on_floor() and is_on_wall():
		_try_vault()
	elif is_on_floor() and is_on_wall() and dir.length() > 0.1:
		_try_mantle(dir)
	_update_jump_anim(delta)
	# Animacao de andar/correr/idle: so quando NAO esta pulando,
	# em vault ou em mantle (o pulo tem os proprios clips).
	if _jump_phase == 0 and not _vault_active and not _mantle_active:
		# Durante o golpe (Swing) ou o flinch (Hit) a locomoção NÃO
		# troca o clip — o one-shot toca até o fim e a locomoção retoma.
		if _swing_timer <= 0.0 and _hit_timer <= 0.0:
			if dir.length() > 0.1:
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
	# Fase 2 — armas: o balanço roda aqui (pausa junto com a árvore).
	_update_attack(delta)
	_hit_timer = maxf(0.0, _hit_timer - delta)
	_visual.rotation.y = _facing_yaw

## Troca de animação com blend suave. Se já é o clip atual, só ajusta
## o speed_scale (sem reiniciar o ciclo do zero a cada frame).
## 1.1.0: o speed_scale NÃO pula — ele persegue o alvo numa rampa
## (aplicada em _physics_process), para o pé não arrancar/patinar.
func _set_anim(anim_name: String, speed_scale: float, blend: float = -1.0) -> void:
	if _anim == null or anim_name == "":
		return
	_scale_target = speed_scale
	if _current_anim == anim_name and _anim.is_playing():
		return
	_anim.speed_scale = _scale_cur
	# Fase 3: blend curto opcional (o impulso do pulo precisa ler
	# rapido; o padrao ANIM_BLEND continua para andar/correr/idle).
	_anim.play(anim_name, ANIM_BLEND if blend < 0.0 else blend)
	_current_anim = anim_name

## Para os testes (tools/test_fase1.gd).
func current_anim_name() -> String:
	if _anim == null:
		return ""
	return _anim.current_animation

## --- Fase 3 — pulo / vault / subir em coisas ---
## Tudo deste bloco e so pulo/vault/mantle. Nenhuma outra funcao do
## jogador foi mexida para esta fase (andar/correr/golpe intactos).

## Enxerta os clips de pulo (player_jump.glb, mocap Quaternius UAL
## CC0 retargetado) no AnimationPlayer do jogador. Os caminhos das
## tracks sao identicos aos do player.glb (mixamo_vitruvian/Skeleton3D:
## mixamorig_*, root ".."), entao nao precisa remapear nada. O GLB do
## jogador NAO foi tocado — os clips vivem num arquivo separado.
func _load_jump_clips() -> void:
	if _anim == null:
		return
	if not ResourceLoader.exists("res://models/characters/player_jump.glb"):
		push_warning("Player: player_jump.glb ausente — pulo sem animacao (fisica funciona)")
		return
	var packed: PackedScene = load("res://models/characters/player_jump.glb")
	if packed == null:
		return
	var inst: Node = packed.instantiate()
	var jump_anim := CharacterFactory.find_anim_player(inst)
	if jump_anim == null:
		inst.queue_free()
		return
	var lib := _anim.get_animation_library("")
	for n in JUMP_CLIPS:
		if not jump_anim.has_animation(n):
			continue
		var a := jump_anim.get_animation(n)
		if a == null:
			continue
		if n == "Jump_Air":
			a.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation(n, a)
		match n:
			"Jump_Takeoff":
				_anim_jump_takeoff = n
			"Jump_Air":
				_anim_jump_air = n
			"Jump_Land":
				_anim_jump_land = n
	inst.queue_free()


## Pulo (botao PULAR do HUD / main.try_jump). So sai do chao: no ar,
## morto ou em vault/mantle, devolve false. Sem pulo duplo.
func try_jump() -> bool:
	if dead or _vault_active or _mantle_active:
		return false
	if not is_on_floor():
		return false
	_jump_queued = true
	_jump_queue_t = 0.0
	return true


## Comeco do pulo (consumido em _physics_process, no chao).
func _begin_jump() -> void:
	_jump_phase = 1
	_takeoff_t = 0.13
	_jump_start_y = global_position.y
	_max_air_rise = 0.0
	if _anim_jump_takeoff != "":
		_set_anim(_anim_jump_takeoff, 1.0, JUMP_BLEND)


## Avanca as fases da animacao do pulo: impulso -> ar -> aterrissagem.
func _update_jump_anim(delta: float) -> void:
	if _vault_active or _mantle_active:
		return
	if _jump_phase == 1:
		_takeoff_t -= delta
		if _takeoff_t <= 0.0:
			_jump_phase = 2
			if _anim_jump_air != "":
				_set_anim(_anim_jump_air, 1.0, JUMP_BLEND)
	elif _jump_phase == 2:
		if is_on_floor():
			_jump_phase = 3
			_land_t = 0.45
			if _anim_jump_land != "":
				_set_anim(_anim_jump_land, 1.5, JUMP_BLEND)
	elif _jump_phase == 3:
		_land_t -= delta
		if _land_t <= 0.0:
			_jump_phase = 0


## Raio contra o mundo (mascara 1: estaticos; o proprio jogador fora).
## Devolve o dicionario do hit ou {} vazio.
func _ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	var params := PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(params)


## Raio horizontal a frente, a uma altura absoluta. true se bateu em
## ate `dist` metros.
func _ray_ahead(fwd: Vector3, y_abs: float, dist: float) -> bool:
	var from := Vector3(global_position.x, y_abs, global_position.z)
	return not _ray_hit(from, from + fwd * dist).is_empty()


## Perfil da parede a frente: [topo do peitoril, base da verga] ou
## [-1, -1] se nao for uma janela (solido embaixo, aberto no meio,
## solido em cima). Medido com raios, nao com valores do mapa.
func _profile_window(fwd: Vector3, floor_y: float) -> Vector2:
	if not _ray_ahead(fwd, floor_y + 0.45, 1.6):
		return Vector2(-1, -1)
	if _ray_ahead(fwd, floor_y + 1.50, 1.6):
		return Vector2(-1, -1)
	if not _ray_ahead(fwd, floor_y + 2.50, 1.6):
		return Vector2(-1, -1)
	var lo := floor_y + 0.45
	var hi := floor_y + 1.50
	for _i in 6:
		var mid := (lo + hi) * 0.5
		if _ray_ahead(fwd, mid, 1.6):
			lo = mid
		else:
			hi = mid
	var sill_top := (lo + hi) * 0.5
	lo = floor_y + 1.50
	hi = floor_y + 2.50
	for _i in 6:
		var mid := (lo + hi) * 0.5
		if _ray_ahead(fwd, mid, 1.6):
			hi = mid
		else:
			lo = mid
	var lintel_bottom := (lo + hi) * 0.5
	return Vector2(sill_top, lintel_bottom)


## Vault (pular janela): no ar, encostado na parede de uma janela.
## A capsula encolhe para 1,05 m e o jogador atravessa a abertura
## (peitoril 0,90 m, verga 2,10 m) num arco roteirizado. Sem verga
## acima (poste, cerca) nao dispara — esses continuam bloqueando.
func _try_vault() -> bool:
	if _vault_active or _mantle_active or dead:
		return false
	if not is_on_wall():
		return false
	var n := get_wall_normal()
	var fwd := Vector3(-n.x, 0.0, -n.z)
	if fwd.length() < 0.5:
		return false
	fwd = fwd.normalized()
	var floor_y := _ground_y
	var prof := _profile_window(fwd, floor_y)
	if prof.x < 0.0:
		return false
	var sill_top: float = prof.x
	var lintel_bottom: float = prof.y
	var sill_h := sill_top - floor_y
	if sill_h < VAULT_MIN_TOP or sill_h > VAULT_MAX_TOP:
		return false
	# A capsula encolhida (1,05 m) tem que caber na abertura, com folga.
	if lintel_bottom - sill_top < VAULT_CAPSULE_HEIGHT + 0.08:
		return false
	# Pouso do outro lado: chao a 1,9 m alem, ate 0,6 m de diferenca.
	var land_from := global_position + fwd * 1.9 + Vector3(0.0, 2.2, 0.0)
	var land := _ray_hit(land_from, land_from + Vector3(0.0, -3.5, 0.0))
	if land.is_empty():
		return false
	var land_y: float = (land["position"] as Vector3).y
	if absf(land_y - floor_y) > 0.6:
		return false
	_vault_active = true
	_vault_t = 0.0
	_vault_from = global_position
	_vault_to = global_position + fwd * 1.9
	_vault_to.y = land_y - CAPSULE_BOTTOM
	_vault_arc = (sill_top - 0.05) - (_vault_from.y + _vault_to.y) * 0.5
	_vault_dir = fwd
	_facing_yaw = atan2(-fwd.x, -fwd.z)
	_move_stall = 0
	_vault_count += 1
	_set_capsule(VAULT_CAPSULE_HEIGHT)
	if _anim_jump_air != "":
		_set_anim(_anim_jump_air, 1.0, JUMP_BLEND)
	return true


## Mantle (subir em coisa baixa): no chao, andando contra um
## obstaculo com topo ate 0,75 m e espaco livre acima. O jogador
## sobe em cima dele num arco curto, em vez de ficar preso.
## `dir` e a direcao do input: a velocidade apos o move_and_slide
## ja vem zerada pela parede, entao nao serve para saber para onde
## o jogador esta andando.
func _try_mantle(dir: Vector3) -> bool:
	if _vault_active or _mantle_active or dead:
		return false
	if not is_on_floor() or not is_on_wall():
		return false
	var n := get_wall_normal()
	var fwd := Vector3(-n.x, 0.0, -n.z)
	if fwd.length() < 0.5:
		return false
	fwd = fwd.normalized()
	if dir.dot(fwd) < 0.5:
		return false
	var floor_y := _ground_y
	# Obstaculo alto (parede, carro, poste) nao e mantle: raio a
	# 0,90 m tem que passar livre por cima dele.
	if _ray_ahead(fwd, floor_y + 0.9, 0.6):
		return false
	# Topo do obstaculo: raio para baixo 0,45 m a frente do jogador.
	var probe := global_position + fwd * 0.45 + Vector3(0.0, 1.6, 0.0)
	var down := _ray_hit(probe, probe + Vector3(0.0, -2.2, 0.0))
	if down.is_empty():
		return false
	var top_y: float = (down["position"] as Vector3).y
	var top_h := top_y - floor_y
	if top_h < 0.05 or top_h > MANTLE_MAX_TOP:
		return false
	# Espaco livre acima do pouso (sem teto baixo).
	if _ray_ahead(fwd, top_y + 1.5, 1.6):
		return false
	_mantle_active = true
	_mantle_t = 0.0
	_mantle_from = global_position
	var hit_pos := down["position"] as Vector3
	_mantle_to = Vector3(hit_pos.x, top_y - CAPSULE_BOTTOM, hit_pos.z) + fwd * 0.15
	_mantle_arc = (top_y - 0.05) - (_mantle_from.y + _mantle_to.y) * 0.5
	_mantle_dir = fwd
	_facing_yaw = atan2(-fwd.x, -fwd.z)
	_move_stall = 0
	_mantle_count += 1
	if _anim_jump_air != "":
		_set_anim(_anim_jump_air, 1.0, JUMP_BLEND)
	return true


## Posicao no arco do vault/mantle: lerp + parabola (pico em t=0,5).
func _scripted_pos(from: Vector3, to: Vector3, arc: float, t: float) -> Vector3:
	var p := from.lerp(to, t)
	p.y += 4.0 * arc * t * (1.0 - t)
	return p


## Avanca o vault/mantle: segue a curva com a fisica resolvendo
## colisao; se travar (parede no caminho), aborta sem teleporte.
func _update_scripted_move(delta: float) -> void:
	var dur := VAULT_DURATION if _vault_active else MANTLE_DURATION
	var from: Vector3 = _vault_from if _vault_active else _mantle_from
	var to: Vector3 = _vault_to if _vault_active else _mantle_to
	var arc: float = _vault_arc if _vault_active else _mantle_arc
	var t := 0.0
	if _vault_active:
		_vault_t += delta / dur
		t = clampf(_vault_t, 0.0, 1.0)
	else:
		_mantle_t += delta / dur
		t = clampf(_mantle_t, 0.0, 1.0)
	var want := _scripted_pos(from, to, arc, t)
	var vel := (want - global_position) / delta
	if vel.length() > 9.0:
		vel = vel.normalized() * 9.0
	velocity = vel
	move_and_slide()
	if (want - global_position).length() > 0.45:
		_move_stall += 1
	else:
		_move_stall = 0
	if _move_stall >= 8:
		_abort_scripted_move()
		return
	if t >= 1.0:
		if _vault_active:
			_end_vault()
		else:
			_end_mantle()


## Fim do vault: capsula volta ao normal e cai a animacao de pouso.
func _end_vault() -> void:
	_vault_active = false
	_set_capsule(_capsule_base_height)
	_jump_phase = 3
	_land_t = 0.45
	if _anim_jump_land != "":
		_set_anim(_anim_jump_land, 1.5, JUMP_BLEND)


## Fim do mantle: o jogador fica em pe em cima do obstaculo.
func _end_mantle() -> void:
	_mantle_active = false
	_jump_phase = 0


## Aborto do vault/mantle (travou no caminho): volta a capsula e a
## fisica normal, sem teleporte — o jogador fica onde esta.
func _abort_scripted_move() -> void:
	_vault_active = false
	_mantle_active = false
	_set_capsule(_capsule_base_height)
	_jump_phase = 2 if not is_on_floor() else 0


## Troca a altura da capsula mantendo o pe no mesmo lugar (a base
## fica a CAPSULE_BOTTOM da origem).
func _set_capsule(height: float) -> void:
	if _capsule == null or _col_shape_node == null:
		return
	_capsule.height = height
	_col_shape_node.position.y = CAPSULE_BOTTOM + height * 0.5


## --- Leituras para os testes (tools/test_fase1.gd) ---
func is_airborne() -> bool:
	return not is_on_floor()


func jump_phase() -> int:
	return _jump_phase


func jump_peak_rise() -> float:
	return _max_air_rise


func is_vaulting() -> bool:
	return _vault_active


func is_mantling() -> bool:
	return _mantle_active


func vault_count() -> int:
	return _vault_count


func mantle_count() -> int:
	return _mantle_count


func capsule_height() -> float:
	return _capsule.height if _capsule != null else 0.0


func anim_jump_takeoff() -> String:
	return _anim_jump_takeoff


func anim_jump_air() -> String:
	return _anim_jump_air


func anim_jump_land() -> String:
	return _anim_jump_land

func anim_speed_scale() -> float:
	if _anim == null:
		return 0.0
	return _anim.speed_scale

## 1.2.0 (Fase 3): dano de zumbi toca o flinch — o clip Hit
## (mocap Hit_Chest da Quaternius, 0,33 s, one-shot). A locomoção
## não troca o clip enquanto ele toca (ver o guarda em
## _physics_process). Dano de fome/sede não toca o flinch
## (from_zombie=false) — senão o boneco tremeria 1x por segundo.
func take_damage(amount: int, from_zombie: bool = false) -> void:
	if dead:
		return
	health = maxi(0, health - amount)
	health_changed.emit(health, max_health)
	if from_zombie and not dead and _anim_hit != "":
		_hit_timer = 0.33
		_set_anim(_anim_hit, 1.0)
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
## (cabo na origem, barril para +Y): o tilt de 35° em Z (0,61 rad)
## deixa o barril para BAIXO e para TRÁS ao lado do corpo, na pose
## de descanso — a ponta fica a ~0,20 m do chão, sem encostar, e o
## taco fica firme na mão enquanto o braço balança (o tilt antigo,
## Rz 1,52, deixava o barril horizontal atrás do ombro e ele
## flutuava na diagonal a cada passo). O pivot fica FIXO no yaw de
## descanso: o golpe é o clip Swing, não há varredura procedural.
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
	# Barril para baixo/trás a 35° da vertical: Rz(+0,61) leva o +Y
	# do taco (barril) para (-0,57, 0,82, 0) no espaço do osso — -X
	# (trás) e +Y (baixo, ao longo do braço). O tilt antigo (+1,52)
	# deixava o barril horizontal, flutuando atrás do ombro.
	_bat_tilt.rotation = Vector3(0.0, 0.0, BAT_TILT_Z)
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
	# 1.2.0: o golpe é o clip Swing (one-shot, 0,53 s) — a
	# locomoção não troca o clip enquanto ele toca (ver o guarda
	# em _physics_process). Sem clip Swing (GLB antigo), o golpe
	# continua valendo (dano/arco) sem animação.
	if _anim_swing != "":
		_set_anim(_anim_swing, 1.0)
	return true


## Avança o balanço: o clip Swing faz o golpe (wind-up, arco,
## continuação, giro do tronco) — aqui só marcamos o tempo e
## aplicamos o dano no instante do golpe (0,27 s, quando a mão
## passa pelo ponto mais baixo). Não há mais varredura procedural
## do pivot nem twist do tronco, nem retorno do taco (o pivot
## fica fixo no yaw de descanso). Sem o taco equipado não há balanço.
func _update_attack(delta: float) -> void:
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	if _swing_timer > 0.0:
		_swing_timer -= delta
		var progress := clampf(1.0 - _swing_timer / SWING_DURATION, 0.0, 1.0)
		if not _swing_hit_done and progress >= SWING_HIT_TIME / SWING_DURATION:
			_swing_hit_done = true
			_apply_swing_hit()
		if _swing_timer <= 0.0:
			_swing_timer = 0.0
			if weapon_equipped and weapon_durability <= 0:
				_break_weapon()
		return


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
