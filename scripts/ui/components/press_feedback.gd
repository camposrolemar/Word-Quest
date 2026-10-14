class_name PressFeedback
extends Control
## Shared interaction feedback for every tappable control in WORD QUEST.
##
## One component supplies the six states the design calls for -- idle, hover, pressed,
## focus, selected and disabled -- so no screen has to reinvent them and the whole game
## feels like one instrument. It is presentation only: it never reads or writes
## progression, and it never emits gameplay signals.
##
## WHY A DRAWN OVERLAY RATHER THAN THEME STYLEBOXES.
## Most of the interactive surfaces in this game are transparent hit targets sitting over
## painted reference artwork (the Title screen boards, the Character Select cards, BACK and
## START). A Button in that arrangement draws nothing of its own, so a stylebox-based hover
## or pressed state is invisible. Meanwhile the textured buttons -- UIKit.button(),
## UIKit.answer_card(), the hub menu rows -- already carry hand-authored hover and pressed
## styleboxes from ArtLibrary, and a second stylebox override would fight them.
##
## So PressFeedback draws its own rings on a full-rect, MOUSE_FILTER_IGNORE child control
## layered on top of the target. That works identically over painted art and over
## textured chrome, touches no stylebox the screen owns, and can never swallow a tap.
##
## It also supplies the one thing no stylebox can: a short scale-down while the control is
## held, which is what gives a Grade 3 learner the physical "I pressed it" confirmation on
## a touchscreen.
##
## COMPOSITION RULE. The overlay never writes `modulate` or `scale` at rest. Screens that
## already express selection through those properties (Character Select dims and lifts the
## chosen card) keep working, because the press tween captures the target's current scale
## at the moment the finger goes down and restores exactly that value on release.
##
## USAGE.
##   PressFeedback.attach(button)                              # textured button
##   PressFeedback.attach(button, 34)                          # known corner radius
##   PressFeedback.attach(button, -1, false)                   # no keyboard focus ring
##   press_feedback.set_selected(true)                         # persistent selected ring
##
## attach() is idempotent: calling it twice on the same control returns the first
## instance, so a screen rebuilt on resize cannot stack overlays.

## Pressed scale, applied multiplicatively against whatever scale the screen set, so a
## card already lifted to 1.02 for selection still shrinks a little when tapped.
const PRESS_SCALE: float = 0.96

## Both durations sit inside the 80-150ms window the interaction spec calls for. Press is
## quicker than release so the confirmation arrives before the finger lifts.
const PRESS_DURATION: float = 0.09
const RELEASE_DURATION: float = 0.12

## Ring palette. Gold is the game's keyboard/attention colour (it matches the Title
## screen's existing focus ring); green is the selection colour the reference art uses for
## the chosen card and the primary action.
const RING_HOVER: Color = Color(1.0, 1.0, 1.0, 0.20)
const RING_PRESSED: Color = Color(1.0, 0.75, 0.24, 0.90)
const RING_FOCUS: Color = Color(1.0, 0.85, 0.35, 1.0)
const RING_SELECTED: Color = Color(0.24, 0.58, 0.26, 1.0)

## Translucent dark wash drawn only while the control is held. It reads as the control
## sinking into the board rather than as a grey-out, which would look disabled.
const FILL_PRESSED: Color = Color(0.0, 0.0, 0.0, 0.10)
const FILL_SELECTED: Color = Color(0.0, 0.0, 0.0, 0.06)

const HOVER_WIDTH: int = 4
const PRESSED_WIDTH: int = 5
const FOCUS_WIDTH: int = 6
const SELECTED_WIDTH: int = 7

## Corner radius is derived from the control's own shortest side when the caller does not
## know the painted board's radius, so the ring follows a small chip and a large card
## alike. The clamps stop a wide banner from growing a stadium-shaped ring.
const RADIUS_MIN: int = 10
const RADIUS_MAX: int = 40
const RADIUS_FRACTION: float = 0.22

var _target: Control = null
var _corner_radius: int = -1
var _keyboard_focus: bool = true

var _hovered: bool = false
var _down: bool = false
var _selected: bool = false
var _selected_pending: bool = false
var _wired: bool = false
var _tween: Tween = null
## The target's scale at the instant the press began. Restored verbatim on release, which
## is what lets a screen own selection scaling without the overlay fighting it.
var _base_scale: Vector2 = Vector2.ONE


## Adds the overlay to `target` and returns it. Safe to call on any Control; Buttons get
## the full signal wiring, and any other control still gets the drawn rings and press
## scale through gui_input.
##
## `corner_radius` is in design pixels of the painted board the ring should follow. Pass
## -1 to let the component derive it from the target's size.
##
## `keyboard_focus` raises the target to FOCUS_ALL and draws the gold focus ring. Gameplay
## tap targets pass false: a lingering focus ring on an answer card would compete with the
## card's own selected fill.
static func attach(target: Control, corner_radius: int = -1, keyboard_focus: bool = true) -> PressFeedback:
	if target == null:
		push_warning("[PressFeedback] attach() called with a null control.")
		return null
	var existing: PressFeedback = target.get_node_or_null("PressFeedback") as PressFeedback
	if existing != null:
		existing._corner_radius = corner_radius
		existing.queue_redraw()
		return existing
	var node: PressFeedback = PressFeedback.new()
	node.name = "PressFeedback"
	node._target = target
	node._corner_radius = corner_radius
	node._keyboard_focus = keyboard_focus
	target.add_child(node)
	return node


func _ready() -> void:
	if _target == null:
		_target = get_parent() as Control
	if _target == null:
		# A PressFeedback with no Control parent cannot do anything useful. Fail loudly
		# rather than leaving a dead node in the tree.
		push_warning("[PressFeedback] No Control parent; removing.")
		queue_free()
		return

	# Full-rect overlay that draws above the target's own art and above any content
	# children, but never receives input. MOUSE_FILTER_IGNORE is mandatory: with the
	# default PASS this child would sit over the button and eat every tap.
	#
	# Anchors alone are not enough. set_anchors_preset() sets the four anchors but leaves
	# whatever offsets the control already carries, and a freshly added Control can end up
	# with offsets of -parent_size, which collapses the rect to 0x0 and makes every ring
	# invisible. Setting the anchors and then explicitly zeroing the offsets is what
	# actually pins the overlay to the target.
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = Control.CURSOR_ARROW

	_refresh_pivot()
	_wire()
	_apply_pending_selected()
	queue_redraw()


## Wires the target's signals once. The overlay is a child of the target, so it is freed
## automatically with it and needs no teardown.
func _wire() -> void:
	if _wired:
		return
	_wired = true

	_target.resized.connect(_on_target_resized)
	_target.visibility_changed.connect(queue_redraw)

	if _target is Button:
		var button: Button = _target as Button
		button.button_down.connect(_on_button_down)
		button.button_up.connect(_on_button_up)
		button.mouse_entered.connect(_on_mouse_entered)
		button.mouse_exited.connect(_on_mouse_exited)
		button.focus_entered.connect(queue_redraw)
		button.focus_exited.connect(queue_redraw)
		# FOCUS_NONE gives a keyboard user no way to reach the control at all, so the
		# focus ring would be decorative. Raise to FOCUS_ALL unless the caller opted out.
		if _keyboard_focus and button.focus_mode == Control.FOCUS_NONE:
			button.focus_mode = Control.FOCUS_ALL
	else:
		# Non-Button controls (CheckBox is a Button, so this is a rare path) still get the
		# press scale and rings through raw gui_input.
		_target.gui_input.connect(_on_gui_input)


func _on_target_resized() -> void:
	_refresh_pivot()
	queue_redraw()


## Scale happens around the control's centre. Without this a 0.96 shrink would pull the
## button toward its top-left corner and read as a jitter instead of a press.
func _refresh_pivot() -> void:
	if _target == null:
		return
	_target.pivot_offset = _target.size * 0.5


func _on_button_down() -> void:
	if _is_disabled():
		return
	_down = true
	_base_scale = _target.scale
	_tween_scale(_base_scale * PRESS_SCALE, PRESS_DURATION)
	queue_redraw()


func _on_button_up() -> void:
	_down = false
	# Always restore, even when the pointer left the control before release: button_up
	# still fires, so a tap that slides off can never leave the control stuck shrunk.
	_tween_scale(_base_scale, RELEASE_DURATION)
	queue_redraw()


func _on_gui_input(event: InputEvent) -> void:
	var mouse_button: InputEventMouseButton = event as InputEventMouseButton
	var screen_touch: InputEventScreenTouch = event as InputEventScreenTouch
	var went_down: bool = (mouse_button != null and mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT) \
		or (screen_touch != null and screen_touch.pressed)
	var went_up: bool = (mouse_button != null and not mouse_button.pressed and mouse_button.button_index == MOUSE_BUTTON_LEFT) \
		or (screen_touch != null and not screen_touch.pressed)
	if went_down:
		_on_button_down()
	elif went_up:
		_on_button_up()


func _on_mouse_entered() -> void:
	_hovered = true
	queue_redraw()


func _on_mouse_exited() -> void:
	_hovered = false
	queue_redraw()


## Persistent selection. Screens that already show selection another way (the green fill
## on an answer card) simply never call this; Character Select calls it to give its
## transparent cards a ring, which the old dim-and-lift could not do because dimming an
## invisible button changes nothing a learner can see.
func set_selected(value: bool) -> void:
	if _selected == value:
		return
	_selected = value
	if is_node_ready():
		_apply_pending_selected()
	else:
		# Not in the tree yet (a UIKit.button() that has not been added to a parent). Hold
		# the value and apply it in _ready().
		_selected_pending = true


func _apply_pending_selected() -> void:
	if _selected_pending:
		_selected_pending = false
	queue_redraw()


func _is_disabled() -> bool:
	if _target is Button:
		return (_target as Button).disabled
	return false


func _tween_scale(target: Vector2, duration: float) -> void:
	if _target == null:
		return
	if not is_inside_tree():
		_target.scale = target
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_target, "scale", target, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Draws the state rings. The focus ring is painted first so a control that is both
## selected and focused shows its green selection on top with only a thin gold halo
## outside it -- selection is the stronger signal and must not be buried under the
## keyboard ring. Exactly one of pressed / selected / hover is shown, in that priority.
func _draw() -> void:
	if _target == null:
		return
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	if rect.size.x < 2.0 or rect.size.y < 2.0:
		return

	# A keyboard user can focus a control without ever hovering or pressing it, so the
	# focus ring is independent of the hover/press states.
	if _target is Button and (_target as Button).has_focus():
		_draw_ring(rect, Color(0, 0, 0, 0), RING_FOCUS, FOCUS_WIDTH)

	if _down and not _is_disabled():
		_draw_ring(rect, FILL_PRESSED, RING_PRESSED, PRESSED_WIDTH)
	elif _selected:
		_draw_ring(rect, FILL_SELECTED, RING_SELECTED, SELECTED_WIDTH)
	elif _hovered and not _is_disabled():
		_draw_ring(rect, Color(0, 0, 0, 0), RING_HOVER, HOVER_WIDTH)


func _draw_ring(rect: Rect2, fill: Color, border: Color, width: int) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.set_border_width_all(width)
	box.border_color = border
	box.set_corner_radius_all(_radius())
	# Inset by half the border width so the stroke stays inside the control rect and can
	# never clip into a neighbour or spill outside the hit area.
	var inset: float = float(width) * 0.5
	var inset_rect: Rect2 = Rect2(rect.position + Vector2(inset, inset), rect.size - Vector2(inset * 2.0, inset * 2.0))
	draw_style_box(box, inset_rect)


func _radius() -> int:
	if _corner_radius >= 0:
		return _corner_radius
	if size.x < 1.0 or size.y < 1.0:
		return RADIUS_MIN
	var shortest: float = minf(size.x, size.y)
	return clampi(int(round(shortest * RADIUS_FRACTION)), RADIUS_MIN, RADIUS_MAX)
