class_name TouchCameraControl
extends Control
## Right-hand look area for the production 3D village.
##
## The left thumb owns `TouchDirectionPad`; this control owns a drag on the right half of
## the screen and nothing else. It reads raw touch events itself for the same reasons the
## movement pad does: a release can arrive over a different control than the press did, and
## a finger can be taken away when the app loses focus. Both have to clear the drag without
## waiting for a button to tell us.
##
## It only *starts* a drag on empty right-hand screen. A press that begins on RUN, ENTER,
## HOME, RESET or the movement pad is left for that control, so lifting a finger after a
## button tap can never spin the camera. Once a drag has started it follows that finger
## even if it crosses another control; the initial hit test is what protects the buttons.
##
## Desktop QA uses the right mouse button. The movement pad's left-button hold is untouched,
## and right-click has no other meaning in the village. On Android the mouse branch is off,
## exactly as it is in the pad, because Android emulates a mouse from the first touch.
##
## Zoom shares this control: the mouse wheel on desktop, and a two-finger pinch on touch
## (both fingers must start in the look area; a finger on the pad or a button never joins
## a pinch). The wheel needs no button held and never rotates the camera — the cursor is
## never captured, so it stays visible at all times, held or not.

signal look(delta: Vector2)
## Multiplicative zoom step: < 1 zooms in, > 1 zooms out. Emitted by the mouse wheel
## (desktop) and by a two-finger pinch (touch). The rig owns the limits and smoothing.
signal zoom(factor: float)

## Arm-scale change per mouse-wheel notch. 0.90 keeps one notch a readable step without
## making the full travel take a dozen scrolls.
const WHEEL_ZOOM_FACTOR: float = 0.90

## Fraction of the control's width, measured from the right edge, where a touch may start.
@export_range(0.25, 1.0, 0.01) var touch_width_fraction: float = 0.5
## Controls whose rects must never start a drag. The village fills this with the pad and the
## action buttons after it has built them.
var blocked_controls: Array[Control] = []
## Cleared while the activity overlay owns the screen or the village is leaving.
var input_enabled: bool = true

var _active_touch: int = -1
var _mouse_dragging: bool = false
## Latest known position of the look finger, so a pinch can start from where the first
## finger actually is rather than from its touchdown point.
var _active_position: Vector2 = Vector2.ZERO
## Two-finger pinch (touch only): the look finger plus a second finger that also started
## in the look area. While both are down, their distance change drives `zoom` and look
## rotation is suppressed, so a pinch never also spins the camera. Lifting either finger
## ends the pinch and the survivor resumes as the look finger — no jump, because the
## survivor's next drag is measured from its own motion, as a normal drag is.
var _pinch_index_a: int = -1
var _pinch_index_b: int = -1
var _pinch_position_a: Vector2 = Vector2.ZERO
var _pinch_position_b: Vector2 = Vector2.ZERO
var _pinch_distance: float = 0.0


func _init() -> void:
	# The control draws nothing and must never intercept GUI picking. `_input` still receives
	# every event, which is where the per-finger table lives.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _notification(what: int) -> void:
	# Same interruption paths as the movement pad: a backgrounded app cannot deliver the
	# release, so the drag has to be abandoned here or it resumes when the learner returns.
	if (what == NOTIFICATION_APPLICATION_FOCUS_OUT
			or what == NOTIFICATION_APPLICATION_PAUSED
			or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT):
		release_all()


func _input(event: InputEvent) -> void:
	if not input_enabled or not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton and not OS.has_feature("mobile"):
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion and not OS.has_feature("mobile"):
		_handle_mouse_motion(event as InputEventMouseMotion)


## Drops the active drag without emitting movement. The village calls this when the activity
## opens, when it navigates away, and on focus loss.
func release_all() -> void:
	_active_touch = -1
	_mouse_dragging = false
	_pinch_index_a = -1
	_pinch_index_b = -1
	_pinch_distance = 0.0


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _active_touch == -1:
			if _can_start_touch(event.position):
				_active_touch = event.index
				_active_position = event.position
			return
		# A second finger landing in the look area starts a pinch with the look finger.
		# A second finger anywhere else (the movement pad, a button) is untouched, and
		# the look drag carries on exactly as before.
		if _pinch_index_b == -1 and _can_start_touch(event.position):
			_pinch_index_a = _active_touch
			_pinch_index_b = event.index
			_pinch_position_a = _active_position
			_pinch_position_b = event.position
			_pinch_distance = _pinch_position_a.distance_to(_pinch_position_b)
			if _pinch_distance < 1.0:
				_pinch_index_a = -1
				_pinch_index_b = -1
				_pinch_distance = 0.0
		return
	if _pinch_index_b != -1 and (event.index == _pinch_index_a or event.index == _pinch_index_b):
		# Pinch ends: the finger still down becomes the look finger, so its next drag
		# rotates from its own motion with no positional jump.
		if event.index == _pinch_index_a:
			_active_touch = _pinch_index_b
			_active_position = _pinch_position_b
		else:
			_active_touch = _pinch_index_a
			_active_position = _pinch_position_a
		_pinch_index_a = -1
		_pinch_index_b = -1
		_pinch_distance = 0.0
		return
	if event.index == _active_touch:
		_active_touch = -1


func _handle_drag(event: InputEventScreenDrag) -> void:
	if _pinch_index_b != -1:
		if event.index == _pinch_index_a:
			_pinch_position_a = event.position
		elif event.index == _pinch_index_b:
			_pinch_position_b = event.position
		else:
			return
		var new_distance: float = _pinch_position_a.distance_to(_pinch_position_b)
		if _pinch_distance > 0.001 and new_distance > 0.001:
			# Fingers apart (new > old) must zoom in (factor < 1), so invert the ratio.
			zoom.emit(_pinch_distance / new_distance)
		_pinch_distance = new_distance
		return
	if event.index != _active_touch:
		return
	_active_position = event.position
	look.emit(event.relative)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		zoom.emit(pow(WHEEL_ZOOM_FACTOR, event.factor))
		return
	if event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		zoom.emit(pow(1.0 / WHEEL_ZOOM_FACTOR, event.factor))
		return
	if event.button_index != MOUSE_BUTTON_RIGHT:
		return
	if event.pressed:
		if _mouse_dragging:
			return
		if _can_start_mouse(event.position):
			_mouse_dragging = true
		return
	_mouse_dragging = false


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if not _mouse_dragging:
		return
	look.emit(event.relative)


## A touch starts in the right-hand part of the control, outside every reserved control.
func _can_start_touch(position: Vector2) -> bool:
	var rect: Rect2 = get_global_rect()
	if not rect.has_point(position):
		return false
	var left_edge: float = rect.position.x + rect.size.x * (1.0 - touch_width_fraction)
	if position.x < left_edge:
		return false
	return not _over_blocked_control(position)


## The desktop look is a right-drag anywhere empty. That is convenient without touching the
## left-button movement pad or any of the screen's buttons.
func _can_start_mouse(position: Vector2) -> bool:
	if not get_global_rect().has_point(position):
		return false
	return not _over_blocked_control(position)


func _over_blocked_control(point: Vector2) -> bool:
	for control: Control in blocked_controls:
		if control == null or not is_instance_valid(control):
			continue
		if not control.is_visible_in_tree():
			continue
		if control is BaseButton and (control as BaseButton).disabled:
			continue
		if control.get_global_rect().has_point(point):
			return true
	return false
