extends Node3D

## Rig de câmera em TERCEIRA PESSOA (Fase 3, 1.2.0 — substitui a
## isométrica da 1.1.0: offset fixo (4,8, 6,4, 4,8), 9,33 m, FOV 50°).
##
## Como funciona:
## - Um pivô suave segue o jogador (altura do peito, 1,7 m). A câmera
##   fica atrás do pivô, a DISTANCE = 5,0 m, com pitch (elevação) de
##   18° por padrão, olhando sempre para o pivô. O jogador aparece de
##   costas, por cima do ombro, com o chão à frente legível — em
##   landscape 1280x720 ele ocupa ~1/4 da altura da tela.
## - GIRO LIVRE: arrastar o dedo na METADE DIREITA da tela (fora do
##   joystick, que é só a esquerda) gira a visão. Arrastar para a
##   direita olha para a direita; arrastar para cima olha para cima.
##   Yaw livre (360°, sem trava); pitch travado entre 5° e 30° — a
##   câmera nunca vai para baixo do chão nem vira vista de cima, e
##   nunca passa por cima do muro de 3,0 m do mapa (ver PITCH_MAX_DEG).
##   Sensibilidade 0,004 rad/px: um arrastar de 400 px gira ~92°.
##   O yaw/pitch perseguem o alvo com taxa 18/s (suave, sem tranco,
##   sem atraso visível); o pivô persegue o jogador com taxa 12/s.
## - OCLUSÃO: um raycast do pivô até a posição desejada da câmera
##   (máscara 1 = paredes/ruínas/carros/chão; o próprio jogador é
##   excluído do ray) encurta a distância quando há algo no caminho
##   — a câmera nunca atravessa parede. Mínimo 1,2 m; a margem de
##   0,35 m mantém a câmera fora da parede. Zumbis no caminho também
##   encurtam (são corpos na camada 1) — aceitável e até desejável.
## - O movimento do jogador é relativo à câmera: ver player.gd
##   (camera_yaw) e main.gd (passa rig.yaw todo frame).
## - Testes: tools/test_fase1.gd, fase 2 (segue/distância) e fase 10
##   (oclusão na parede). O FOV 60° está em scenes/game.tscn.

## Distância câmera–pivô em espaço aberto (m).
const DISTANCE := 5.0
## Distância mínima quando a oclusão encurta (m).
const MIN_DISTANCE := 1.2
## Altura do pivô acima dos pés do jogador (m) — peito/ombro.
const PIVOT_HEIGHT := 1.7
## Pitch (elevação da câmera acima do pivô) em graus.
## MÁXIMO 30°, não 50°: o muro do mapa tem 3,0 m de altura — com pitch
## 35° o raycast de oclusão passava POR CIMA do muro (a 35°, o raio
## cruza x=40 a ~3,0 m de altura, no topo do muro) e a câmera ia parar
## fora do mapa, olhando o vazio. A 30° o raio cruza o muro a no
## máximo 2,75 m de altura e sempre bate nele, mesmo com o jogador
## colado na parede. Medido no vídeo de prova (frames 204+ da 1ª
## gravação: câmera a x=42,1 fora do mapa com pitch 35°).
const PITCH_DEFAULT_DEG := 18.0
const PITCH_MIN_DEG := 5.0
const PITCH_MAX_DEG := 30.0
## Sensibilidade do arrastar (radianos por pixel de arrastar).
const DRAG_SENSITIVITY := 0.004
## Taxas de suavização (1/s): pivô segue o jogador; ângulos seguem o alvo.
const FOLLOW_RATE := 12.0
const ANGLE_RATE := 18.0
## Margem que a câmera mantém da parede ao encurtar (m).
const OCCLUSION_MARGIN := 0.35

var target: Node3D = null
## Yaw atual (rad), em torno de Y. 0 = câmera atrás do jogador
## olhando para -Z (norte do mapa). Aumentar o yaw gira a visão
## para a ESQUERDA (forward vai de -Z para -X).
var yaw := 0.0
## Pitch atual (rad): elevação da câmera acima do pivô.
var pitch := deg_to_rad(PITCH_DEFAULT_DEG)

var _yaw_target := 0.0
var _pitch_target := deg_to_rad(PITCH_DEFAULT_DEG)
var _pivot := Vector3.ZERO
var _cam: Camera3D
var _current_distance := DISTANCE
var _drag_index := -1
var _mouse_dragging := false

func _ready() -> void:
	_cam = $Camera3D

## Para onde a câmera olha, no plano do chão (unitário).
func camera_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

## Direita da câmera, no plano do chão (unitário).
func camera_right() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))

## Distância atual câmera–pivô (encurtada pela oclusão, se houver).
func current_distance() -> float:
	return _current_distance

## Posição que a câmera teria sem oclusão (para os testes).
func desired_camera_position() -> Vector3:
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var horiz := cos(pitch) * DISTANCE
	var vert := sin(pitch) * DISTANCE
	return _pivot + back * horiz + Vector3(0.0, vert, 0.0)

## Define o yaw (e o pitch, opcional) de imediato — usado pelos
## testes e por outros sistemas; o valor é travado nos limites.
func set_yaw_pitch(new_yaw: float, new_pitch_deg: float) -> void:
	_yaw_target = new_yaw
	yaw = new_yaw
	_pitch_target = clampf(deg_to_rad(new_pitch_deg), deg_to_rad(PITCH_MIN_DEG), deg_to_rad(PITCH_MAX_DEG))
	pitch = _pitch_target

func set_yaw(new_yaw: float) -> void:
	_yaw_target = new_yaw
	yaw = new_yaw

## Aplica um arrastar de `delta_px` pixels na tela (x: direita,
## y: baixo). Arrastar para a direita olha para a direita; para
## cima olha para cima. Usado pelo _unhandled_input e pelos testes.
func drag_by(delta_px: Vector2) -> void:
	_yaw_target -= delta_px.x * DRAG_SENSITIVITY
	_pitch_target = clampf(_pitch_target + delta_px.y * DRAG_SENSITIVITY,
		deg_to_rad(PITCH_MIN_DEG), deg_to_rad(PITCH_MAX_DEG))

func snap_to_target() -> void:
	if target == null:
		return
	_pivot = target.global_position + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	yaw = _yaw_target
	pitch = _pitch_target
	_update_camera(0.0, true)

func _process(delta: float) -> void:
	if target == null:
		return
	var goal := target.global_position + Vector3(0.0, PIVOT_HEIGHT, 0.0)
	var t := 1.0 - exp(-FOLLOW_RATE * delta)
	_pivot = _pivot.lerp(goal, t)
	var at := 1.0 - exp(-ANGLE_RATE * delta)
	yaw = lerp_angle(yaw, _yaw_target, at)
	pitch = lerpf(pitch, _pitch_target, at)
	_update_camera(delta, false)

## Posiciona a câmera atrás do pivô e olha para ele, encurtando a
## distância se o raycast de oclusão bater em algo no caminho.
func _update_camera(_delta: float, snap: bool) -> void:
	var back := Vector3(sin(yaw), 0.0, cos(yaw))
	var horiz := cos(pitch) * DISTANCE
	var vert := sin(pitch) * DISTANCE
	var desired := _pivot + back * horiz + Vector3(0.0, vert, 0.0)
	var dist := DISTANCE
	if not snap:
		dist = _occluded_distance(desired)
	_current_distance = dist
	var cam_pos := _pivot + back * (cos(pitch) * dist) + Vector3(0.0, sin(pitch) * dist, 0.0)
	global_position = cam_pos
	_cam.look_at(_pivot, Vector3.UP)

## Raycast do pivô até a posição desejada: se bater em parede/ruína/
## carro/chão, devolve a distância até o impacto menos a margem
## (nunca menos que MIN_DISTANCE). Sem impacto, devolve DISTANCE.
func _occluded_distance(desired: Vector3) -> float:
	var from := _pivot
	var to := desired
	var dir := to - from
	var length := dir.length()
	if length < 0.01:
		return DISTANCE
	var space := get_world_3d().direct_space_state
	if space == null:
		return DISTANCE
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	if target != null:
		query.exclude = [target.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return DISTANCE
	var hit_dist: float = (hit["position"] as Vector3).distance_to(from)
	return clampf(hit_dist - OCCLUSION_MARGIN, MIN_DISTANCE, DISTANCE)

func _unhandled_input(event: InputEvent) -> void:
	if target == null:
		return
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _drag_index == -1 and touch.position.x > vp.x * 0.5:
				_drag_index = touch.index
		elif touch.index == _drag_index:
			_drag_index = -1
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _drag_index:
			drag_by(drag.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not _mouse_dragging and mb.position.x > vp.x * 0.5:
					_mouse_dragging = true
			elif _mouse_dragging:
				_mouse_dragging = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _mouse_dragging:
			drag_by(mm.relative)
