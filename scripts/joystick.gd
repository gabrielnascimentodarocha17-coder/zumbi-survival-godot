class_name TouchJoystick
extends Control

## Joystick virtual: aparece onde o dedo toca na METADE ESQUERDA da tela.
## Usa InputEventScreenTouch / InputEventScreenDrag (mouse só como apoio
## para teste no desktop). A metade direita fica livre para ações futuras.

const RADIUS := 110.0
const KNOB_RADIUS := 48.0

## Saída normalizada: x = direita, y = baixo. Lida pelo Player.
var output := Vector2.ZERO

var _touch_index := -1
var _mouse_active := false
var _base_pos := Vector2.ZERO
var _knob_pos := Vector2.ZERO
var _active := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if _touch_index == -1 and touch.position.x < get_viewport_rect().size.x * 0.5:
				_touch_index = touch.index
				_begin(touch.position)
		elif touch.index == _touch_index:
			_touch_index = -1
			_end()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _touch_index:
			_update(drag.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not _mouse_active and mb.position.x < get_viewport_rect().size.x * 0.5:
					_mouse_active = true
					_begin(mb.position)
			elif _mouse_active:
				_mouse_active = false
				_end()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _mouse_active:
			_update(mm.position)

func _begin(pos: Vector2) -> void:
	_active = true
	_base_pos = pos
	_knob_pos = pos
	output = Vector2.ZERO
	queue_redraw()

func _update(pos: Vector2) -> void:
	var offset := pos - _base_pos
	if offset.length() > RADIUS:
		offset = offset.normalized() * RADIUS
	_knob_pos = _base_pos + offset
	output = offset / RADIUS
	queue_redraw()

func _end() -> void:
	_active = false
	output = Vector2.ZERO
	queue_redraw()

func _draw() -> void:
	if not _active:
		return
	var base_color := Color(1, 1, 1, 0.18)
	var ring_color := Color(1, 1, 1, 0.45)
	var knob_color := Color(1, 1, 1, 0.5)
	draw_circle(_base_pos, RADIUS, base_color)
	draw_arc(_base_pos, RADIUS, 0, TAU, 48, ring_color, 4.0)
	draw_circle(_knob_pos, KNOB_RADIUS, knob_color)
