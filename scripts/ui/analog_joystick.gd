class_name AnalogJoystick
extends Control
## Circular virtual joystick for the production 3D village HUD.
##
## One thumb, one direction. The output is a normalised Vector2 whose length never
## exceeds 1.0, so diagonal movement is never faster than walking straight. A
## configurable dead zone keeps a resting thumb from drifting the avatar, and the
## displacement is proportional to how far the thumb has moved, which is what makes
## small corrections possible for a Grade 3 learner.
##
## Touch handling mirrors TouchDirectionPad: the joystick owns its own per-finger
## table through `_input` rather than relying on `Button`, so a release that lands
## outside the base still stops movement and a finger can be dropped on demand.

signal direction_changed(direction: Vector2)

## Logical radius of the base, in canvas pixels. The village sets this from the
## same touch-target measure as the action buttons.
@export var radius: float = 88.0
## Fraction of `radius` that is ignored. A thumb resting near the centre produces
## no movement, which stops accidental drift.
@export_range(0.0, 0.45, 0.01) var dead_zone: float = 0.14
## Press-acquisition radius as a multiple of the visible radius: generous
## enough for a thumb landing slightly off the drawn base, still far inside
## the left control zone so camera touches on the right are never stolen.
const ACQUISITION_FACTOR: float = 1.30

## Compatibility with the older directional pad: four logical directions, used by the
## existing touch tests and by callers that still ask for a cardinal direction.
const DIRECTIONS: Array[Vector2] = [
	Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0),
]

## The current output, normalised to a unit circle.
var _direction: Vector2 = Vector2.ZERO
## Set false while something else owns the screen. Every hold is dropped when it
## is switched off, so movement cannot be left running behind an overlay.
var input_enabled: bool = true

const MOUSE_INDEX: int = -100

var _active_touch: int = -1
var _mouse_active: bool = false
var _knob: Vector2 = Vector2.ZERO
## Hidden cardinal buttons kept for the older directional-pad tests. They are never
## drawn and never receive input; the joystick owns every touch.
var _compat_buttons: Dictionary = {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT
			or what == NOTIFICATION_APPLICATION_PAUSED
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT):
		release_all()


func _gui_input(event: InputEvent) -> void:
	# `_gui_input` receives positions in this control's local space, while `_input`
	# works in canvas space. Translate so the same handling code serves both.
	var translated: InputEvent = event.duplicate()
	if translated is InputEventScreenTouch:
		(translated as InputEventScreenTouch).position = global_position + (translated as InputEventScreenTouch).position
	elif translated is InputEventScreenDrag:
		(translated as InputEventScreenDrag).position = global_position + (translated as InputEventScreenDrag).position
	elif translated is InputEventMouseButton:
		(translated as InputEventMouseButton).position = global_position + (translated as InputEventMouseButton).position
	elif translated is InputEventMouseMotion:
		(translated as InputEventMouseMotion).position = global_position + (translated as InputEventMouseMotion).position
	_handle_input(translated)


func _input(event: InputEvent) -> void:
	_handle_input(event)


func _handle_input(event: InputEvent) -> void:
	if not input_enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event
		if touch.pressed:
			if _active_touch == -1 and _can_start(touch.position):
				_active_touch = touch.index
				_update_from_position(touch.position)
		else:
			if touch.index == _active_touch or touch.canceled:
				release_all_touch()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event
		if drag.index == _active_touch:
			_update_from_position(drag.position)
	elif event is InputEventMouseButton and not OS.has_feature("mobile"):
		var mouse: InputEventMouseButton = event
		if mouse.button_index != MOUSE_BUTTON_LEFT:
			return
		if mouse.pressed:
			if not _mouse_active and _can_start(mouse.position):
				_mouse_active = true
				_update_from_position(mouse.position)
		else:
			if _mouse_active:
				_mouse_active = false
				release_all_touch()
	elif event is InputEventMouseMotion and not OS.has_feature("mobile"):
		if _mouse_active:
			_update_from_position((event as InputEventMouseMotion).position)


func direction() -> Vector2:
	return _direction


func value() -> Vector2:
	return _direction


## True while a finger (or the desktop mouse hold) owns the joystick, even
## when the knob sits inside the dead zone and direction() is zero. Lets the
## player distinguish a still-held thumb crossing centre from a release.
func is_touch_active() -> bool:
	return _active_touch != -1 or _mouse_active


func release_all() -> void:
	_active_touch = -1
	_mouse_active = false
	release_all_touch()


func release_all_touch() -> void:
	_active_touch = -1
	_mouse_active = false
	if _knob == Vector2.ZERO and _direction == Vector2.ZERO:
		return
	_knob = Vector2.ZERO
	var previous: Vector2 = _direction
	_direction = Vector2.ZERO
	if previous != _direction:
		direction_changed.emit(_direction)
	queue_redraw()


func _can_start(position: Vector2) -> bool:
	var centre: Vector2 = global_position + size * 0.5
	# A slightly generous hit area keeps the thumb usable on a small screen without
	# stealing taps that clearly belong to the empty canvas beside it.
	return (position - centre).length() <= radius * ACQUISITION_FACTOR


func _update_from_position(position: Vector2) -> void:
	var centre: Vector2 = global_position + size * 0.5
	var vector: Vector2 = position - centre
	vector = vector.limit_length(radius)
	_knob = vector
	var magnitude: float = 0.0
	if radius > 0.0:
		magnitude = vector.length() / radius
	if magnitude < dead_zone:
		magnitude = 0.0
	else:
		# Rescale the remaining travel to 0..1 so output grows continuously
		# from zero at the dead-zone edge instead of jumping to dead_zone.
		magnitude = clampf(
			(magnitude - dead_zone) / maxf(1.0 - dead_zone, 0.0001), 0.0, 1.0)
	var output: Vector2 = Vector2.ZERO
	if vector.length() > 0.0 and magnitude > 0.0:
		output = vector.normalized() * magnitude
	if output != _direction:
		_direction = output
		direction_changed.emit(_direction)
	queue_redraw()


## The themed button for one direction, for tests and for callers that need its rect.
func button_for(direction: Vector2) -> Button:
	return _compat_buttons.get(direction) as Button


## Whether a cardinal direction is currently held.
func is_held(direction: Vector2) -> bool:
	if _direction == Vector2.ZERO or _direction == Vector2.ZERO:
		return false
	return _direction.dot(direction.normalized()) > 0.5


## The control's edge length, so the owner can anchor it by its own rect.
func extent() -> float:
	return radius * 2.0


func apply_layout(target: float, gap: float) -> void:
	radius = maxf(64.0, target)
	custom_minimum_size = Vector2(extent(), extent())
	size = custom_minimum_size
	# Compatibility buttons for callers and tests that still expect the old
	# four-direction pad. They are invisible hit proxies only.
	var centre: Vector2 = size * 0.5
	for button_direction: Vector2 in DIRECTIONS:
		var button: Button = _compat_buttons.get(button_direction) as Button
		if button == null:
			button = Button.new()
			button.text = ""
			button.focus_mode = Control.FOCUS_NONE
			button.toggle_mode = true
			button.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# These are compatibility hit proxies for the old directional tests, not
			# part of the circular joystick. A Button still paints its theme normally
			# even with empty text, so leaving it visible drew four blank button faces
			# over the base and thumb. Keep it out of the draw pass while retaining its
			# rect for callers that still ask `button_for()`.
			button.visible = false
			add_child(button)
			_compat_buttons[button_direction] = button
		button.visible = false
		button.size = Vector2(target, target)
		button.position = centre + button_direction * (radius * 0.6) - button.size * 0.5
	queue_redraw()


func _draw() -> void:
	var centre: Vector2 = size * 0.5
	# Outer base. Pale translucent ink so the village shows through.
	draw_circle(centre, radius, Color(0.286, 0.239, 0.188, 0.30))
	draw_arc(centre, radius, 0.0, TAU, 64, Color(0.961, 0.933, 0.863, 0.85), maxf(3.0, radius * 0.05))
	# Dead-zone ring, so a learner can see where movement starts.
	draw_arc(centre, radius * dead_zone, 0.0, TAU, 48, Color(0.961, 0.933, 0.863, 0.35), 2.0)
	# Thumb.
	var knob_radius: float = radius * 0.36
	draw_circle(centre + _knob, knob_radius, Color(0.961, 0.933, 0.863, 0.96))
	draw_arc(centre + _knob, knob_radius, 0.0, TAU, 48, Color(0.286, 0.239, 0.188, 0.95), 3.0)
