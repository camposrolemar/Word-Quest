class_name TouchJoystick
extends Control
## Touch joystick for Android play, drawn in code so no texture is needed.
##
## Presentation layer only: it publishes a normalised `value` and the map feeds that into
## PlayerCharacter. Every drag has a tap equivalent elsewhere (the on-screen PAD buttons),
## which satisfies the accessibility rule that no interaction is drag-only.

const RADIUS: float = 110.0
const KNOB_RADIUS: float = 52.0
const DEAD_ZONE: float = 0.18

## Set by the map each frame; when true the stick recentres and ignores touches.
var active: bool = true

var _touch_index: int = -1
var _knob: Vector2 = Vector2.ZERO
var _centre: Vector2 = Vector2.ZERO
var _held: bool = false

signal joystick_moved(value: Vector2)


func _ready() -> void:
	custom_minimum_size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_centre = size * 0.5


func value() -> Vector2:
	if not active or not _held:
		return Vector2.ZERO
	var strength: float = clampf(_knob.length() / RADIUS, 0.0, 1.0)
	if strength < DEAD_ZONE:
		return Vector2.ZERO
	# Rescale past the dead zone so the first responsive movement is not a jump.
	var scaled: float = (strength - DEAD_ZONE) / (1.0 - DEAD_ZONE)
	return (_knob.normalized() * scaled).limit_length(1.0)


func set_active(enabled: bool) -> void:
	active = enabled
	if not active:
		_release()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_centre = size * 0.5


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed and _touch_index == -1:
			_touch_index = touch.index
			_centre = touch.position
			_held = true
			_knob = Vector2.ZERO
			queue_redraw()
			_emit()
			accept_event()
		elif not touch.pressed and touch.index == _touch_index:
			_release()
			accept_event()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if _held and drag.index == _touch_index:
			_knob = drag.position - _centre
			if _knob.length() > RADIUS:
				_knob = _knob.normalized() * RADIUS
			queue_redraw()
			_emit()
			accept_event()


func _release() -> void:
	_touch_index = -1
	_held = false
	_knob = Vector2.ZERO
	queue_redraw()
	_emit()


func _emit() -> void:
	joystick_moved.emit(value())


func _draw() -> void:
	var base: Vector2 = size * 0.5 if not _held else _centre
	draw_circle(base, RADIUS, Color(0.20, 0.12, 0.06, 0.30))
	draw_arc(base, RADIUS, 0.0, TAU, 48, UITheme.COLOR_WOOD_DARK, 5.0)
	draw_circle(base, RADIUS - 14.0, Color(0.95, 0.90, 0.78, 0.16))
	var knob: Vector2 = base + _knob
	draw_circle(knob, KNOB_RADIUS, UITheme.COLOR_GREEN_PRIMARY if active else UITheme.COLOR_DISABLED)
	draw_arc(knob, KNOB_RADIUS, 0.0, TAU, 32, UITheme.COLOR_WOOD_DARK, 5.0)
	draw_circle(knob, KNOB_RADIUS - 16.0, Color(1, 1, 1, 0.18))
