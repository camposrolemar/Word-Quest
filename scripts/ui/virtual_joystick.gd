class_name TouchJoystick
extends Control
## Touch joystick for Android play, drawn in code so no texture is needed.
##
## Presentation layer only: it publishes a normalised `value` and the map feeds that into
## PlayerCharacter each frame. Every action has a keyboard equivalent (WASD / arrows), so
## nothing here is a drag-only interaction.

const RADIUS: float = 110.0
const KNOB_RADIUS: float = 50.0
const DEAD_ZONE: float = 0.16

## Set by the map each frame; when false the stick recentres and ignores touches.
var active: bool = true

var _touch_index: int = -1
var _knob: Vector2 = Vector2.ZERO
var _centre: Vector2 = Vector2.ZERO
var _held: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_centre = size * 0.5


## Normalised, dead-zoned direction. Returns ZERO while the stick is idle so the
## keyboard keeps full control when nobody is touching the screen.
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
			accept_event()


func _release() -> void:
	_touch_index = -1
	_held = false
	_knob = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var base: Vector2 = size * 0.5 if not _held else _centre
	var radius: float = minf(size.x, size.y) * 0.46
	var knob: Vector2 = base + _knob

	# wooden base ring
	draw_circle(base, radius, Color(0.28, 0.18, 0.10, 0.42))
	draw_arc(base, radius, 0.0, TAU, 44, UITheme.COLOR_WOOD_DARK, 5.0)
	draw_arc(base, radius - 7.0, 0.0, TAU, 44, Color(0.82, 0.64, 0.42, 0.55), 2.5)
	draw_circle(base, radius * 0.62, Color(0.97, 0.93, 0.82, 0.14))

	# cardinal hints
	for offset: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_circle(base + offset * (radius * 0.78), 4.0, Color(1, 1, 1, 0.30))

	# knob
	var fill: Color = UITheme.COLOR_GREEN_PRIMARY if active else UITheme.COLOR_DISABLED
	draw_circle(knob + Vector2(0, 4), knob_radius(radius), Color(0, 0, 0, 0.22))
	draw_circle(knob, knob_radius(radius), fill)
	draw_arc(knob, knob_radius(radius), 0.0, TAU, 36, UITheme.COLOR_WOOD_DARK, 4.5)
	draw_circle(knob, knob_radius(radius) * 0.55, Color(1, 1, 1, 0.22))
	draw_circle(knob, knob_radius(radius) * 0.26, Color(1, 1, 1, 0.35))


func knob_radius(radius: float) -> float:
	return radius * 0.44
