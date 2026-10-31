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

signal look(delta: Vector2)

## Fraction of the control's width, measured from the right edge, where a touch may start.
@export_range(0.25, 1.0, 0.01) var touch_width_fraction: float = 0.5
## Controls whose rects must never start a drag. The village fills this with the pad and the
## action buttons after it has built them.
var blocked_controls: Array[Control] = []
## Cleared while the activity overlay owns the screen or the village is leaving.
var input_enabled: bool = true

var _active_touch: int = -1
var _mouse_dragging: bool = false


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


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		# One look finger only. A second finger already on the movement pad is expected; a
		# second finger in the look area would otherwise fight the first for the same orbit.
		if _active_touch == -1 and _can_start_touch(event.position):
			_active_touch = event.index
		return
	if event.index == _active_touch:
		_active_touch = -1


func _handle_drag(event: InputEventScreenDrag) -> void:
	if event.index != _active_touch:
		return
	look.emit(event.relative)


func _handle_mouse_button(event: InputEventMouseButton) -> void:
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
