class_name PickupItem
extends Area3D

## Item coletável da Fase 2: modelo GLB de verdade (nada de primitiva
## como item final), sem colisão sólida — Area3D com layer 0 (não é
## detectado como obstáculo) e mask 1 (vê o corpo do jogador). A
## proximidade é medida por distância XZ (fonte única, determinística
## nos testes headless); os sinais body_entered/exited do Area3D só
## reforçam o mesmo flag.
##
## O item gira devagar e balança na vertical para ser visível de longe
## na câmera isométrica (9,33 m): parado no chão, um objeto de 0,3 m
## some no meio do asfalto/terra.

## Raio de coleta (metros, distância XZ até o jogador). Registrado:
## 2,0 m — perto o bastante para parecer "pegou do chão", longe o
## bastante para não exigir pisar em cima do modelo.
const PICKUP_RADIUS := 2.0

var item_type := ""
var collected := false
var near_player := false

var _player: Node3D = null
var _visual: Node3D = null
var _base_y := 0.0
var _spin := 0.0


static func create(p_item_type: String, pos: Vector3, player: Node3D) -> PickupItem:
	var item := PickupItem.new()
	item.item_type = p_item_type
	item._player = player
	item.position = pos
	item.name = "Pickup_" + p_item_type
	return item


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = PICKUP_RADIUS
	shape.shape = sphere
	add_child(shape)
	var packed: PackedScene = load("res://models/items/%s.glb" % item_type)
	if packed == null:
		push_error("PickupItem: GLB ausente para '%s'" % item_type)
		return
	_visual = packed.instantiate()
	# Fase 2 — armas: o taco vem EM PÉ no GLB (cabo na origem, barril
	# para cima, para a mão do jogador segurar). No chão ele deita
	# quase todo (77°): o cabo fica no chão e o barril 0,19 m acima,
	# girando como um ponteiro — legível a 9,33 m. A rotação em Y do
	# giro (ver _process) não mexe no X, então a inclinação fica.
	if item_type == "taco_beisebol":
		_visual.rotation.x = 1.35
	add_child(_visual)
	_base_y = _visual.position.y
	_spin = randf() * TAU


func _process(delta: float) -> void:
	if collected:
		return
	# Gira devagar + balanço vertical suave (visibilidade a 9,33 m).
	_spin += delta * 0.7
	if _visual != null:
		_visual.rotation.y = _spin
		_visual.position.y = _base_y + 0.05 + 0.04 * sin(Time.get_ticks_msec() / 1000.0 * 2.0 + _spin)
	_update_proximity()


func _update_proximity() -> void:
	if _player == null:
		near_player = false
		return
	var d := Vector2(global_position.x - _player.global_position.x,
		global_position.z - _player.global_position.z).length()
	near_player = d <= PICKUP_RADIUS


func _on_body_entered(_body: Node3D) -> void:
	_update_proximity()


func _on_body_exited(_body: Node3D) -> void:
	_update_proximity()


## Distância XZ até o jogador (para o main escolher o item mais próximo).
func distance_to_player() -> float:
	if _player == null:
		return INF
	return Vector2(global_position.x - _player.global_position.x,
		global_position.z - _player.global_position.z).length()


func collect() -> void:
	if collected:
		return
	collected = true
	near_player = false
	hide()
	# Libera o nó no fim do frame (o main já removeu da lista).
	queue_free()
