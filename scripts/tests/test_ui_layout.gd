extends Node
## Responsive layout regression test for every WORD QUEST screen.
##
## TEST-ONLY. The earlier version of this project had an oversized map HUD, clipped
## right-hand buttons and a joystick sitting on top of important text. Those are layout
## bugs, so they are asserted here rather than left to a human eye: every screen is
## built at both 1280x720 and a small landscape 854x480, and the test fails if any
## interactive control leaves the viewport, overlaps another control, or shrinks below
## the project's minimum touch target.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 900 scenes/ui/test_ui_layout_harness.tscn

const SCREENS: Array = [
	"res://scenes/ui/TitleScreen.tscn",
	"res://scenes/ui/CharacterSelect.tscn",
	"res://scenes/ui/VillageMap.tscn",
	"res://scenes/ui/LocationPreview.tscn",
	"res://scenes/gameplay/ActivitySession.tscn",
	"res://scenes/ui/LevelComplete.tscn",
	"res://scenes/ui/MyProgressScreen.tscn",
	"res://scenes/ui/InProgressScreen.tscn",
	"res://scenes/ui/SettingsScreen.tscn",
	"res://scenes/ui/CreditsScreen.tscn",
]

## The two resolutions the game must survive: laptop, and a small Android landscape.
const RESOLUTIONS: Array = [
	Vector2(1280, 720),
	Vector2(854, 480),
]

## Smallest acceptable control, already allowing for the 0.68 scale floor.
const MIN_TOUCH_SCALED: float = 56.0

var _failures: int = 0


func _ready() -> void:
	get_tree().current_scene = null

	# A real profile and a mid-journey state so screens render their full contents
	# instead of their empty or locked fallbacks.
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")
	GameState.record_attempt("home", 5, 5)
	GameState.record_attempt("road", 4, 4)
	GameState.active_session_id = "church"
	await get_tree().process_frame

	for size: Vector2 in RESOLUTIONS:
		print("")
		print("== %d x %d ==" % [int(size.x), int(size.y)])
		for path: String in SCREENS:
			await _check_screen(path, size)

	print("")
	if _failures == 0:
		print("RESULT: PASS - every screen fits and stays tappable at both sizes.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d layout error(s)." % _failures)
	get_tree().quit(1)


func _check_screen(path: String, size: Vector2) -> void:
	var label: String = path.get_file()
	UIKit.forced_viewport_size = size
	UIKit.begin(size)

	var packed: PackedScene = load(path)
	if packed == null:
		_fail(label, "scene failed to load")
		return

	# Each screen is built inside its own SubViewport of the target size. This is what
	# makes the measurement real: anchors, containers and size flags all resolve against
	# the SubViewport's own size rather than against the headless window, so a genuinely
	# clipped control is reported instead of being compared against a size we never used.
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = false
	add_child(viewport)

	var screen: Node = packed.instantiate()
	viewport.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var bounds: Rect2 = Rect2(Vector2.ZERO, size)
	var buttons: Array[Rect2] = []
	var button_labels: Array[String] = []
	_collect(screen, bounds, buttons, button_labels)

	# The screen root must genuinely fill the viewport. A Control scene saved without an
	# anchor block stays 0x0, which is exactly how the Day 1 activity once collapsed into
	# the top-left corner; the layout test missed it because a Control parented straight to
	# a SubViewport is auto-sized. This assertion closes that blind spot.
	# Only Control roots apply: the village map is a Node2D world, not a screen.
	if screen is Control:
		var root_rect: Rect2 = Rect2((screen as Control).get_global_rect())
		_check(root_rect.size.x >= size.x - 2.0 and root_rect.size.y >= size.y - 2.0,
			"%s: root fills the viewport at %dx%d (got %.0fx%.0f)" % [
				label, int(size.x), int(size.y), root_rect.size.x, root_rect.size.y])

	if buttons.is_empty():
		# A screen with no buttons still has to paint something.
		var painted: int = _count_painted(screen)
		_check(painted > 0, "%s: renders visible content at %dx%d" % [label, int(size.x), int(size.y)])
	else:
		_check(buttons.size() > 0, "%s: has %d interactive control(s) at %dx%d" % [
			label, buttons.size(), int(size.x), int(size.y)])

	# Overlap between interactive controls is the exact defect that clipped the old menu.
	var overlaps: int = 0
	for i: int in buttons.size():
		for j: int in range(i + 1, buttons.size()):
			var intersection: Rect2 = buttons[i].intersection(buttons[j])
			if intersection.size.x > 2.0 and intersection.size.y > 2.0:
				overlaps += 1
				if overlaps <= 3:
					_fail(label, "'%s' overlaps '%s' by %d px at %dx%d" % [
						button_labels[i], button_labels[j],
						int(mini(intersection.size.x, intersection.size.y)),
						int(size.x), int(size.y)])
	_check(overlaps == 0, "%s: no interactive control overlaps another at %dx%d" % [
		label, int(size.x), int(size.y)])

	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


## Walks the control tree, recording every visible interactive control and reporting
## anything that spills outside the viewport.
##
## Controls inside a ScrollContainer are exempt from the bounds check: sitting below the
## fold is exactly what a scroll view is for. They are still checked against each other
## for overlap, because overlapping buttons break whether or not they are scrolled.
func _collect(node: Node, bounds: Rect2, buttons: Array[Rect2], labels: Array[String]) -> void:
	var scrolled: bool = node is ScrollContainer
	for child: Node in node.get_children():
		if child is Control:
			var control: Control = child
			if control.visible and control.size.length_squared() > 1.0:
				var rect: Rect2 = Rect2(control.global_position, control.size)
				var name: String = control.get("text") if control.get("text") != null else control.name
				var inside_scroll: bool = scrolled or _has_scroll_ancestor(control)
				if control is Button or control is CheckBox or control is LineEdit:
					if not inside_scroll and not bounds.encloses(rect):
						_fail(control.name, "'%s' spills outside the screen (x %.0f..%.0f, y %.0f..%.0f)" % [
							name, rect.position.x, rect.end.x, rect.position.y, rect.end.y])
					if control is Button and not (control as Button).disabled:
						if rect.size.x < MIN_TOUCH_SCALED or rect.size.y < MIN_TOUCH_SCALED:
							_fail(control.name, "'%s' is only %.0fx%.0f px, below the touch minimum" % [
								name, rect.size.x, rect.size.y])
						buttons.append(rect)
						labels.append(str(name))
		_collect(child, bounds, buttons, labels)


func _has_scroll_ancestor(node: Node) -> bool:
	var parent: Node = node.get_parent()
	while parent != null:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false


func _count_painted(node: Node) -> int:
	var total: int = 0
	for child: Node in node.get_children():
		if child is Control and (child as Control).visible:
			total += 1
		total += _count_painted(child)
	return total


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)


func _fail(node_name: String, message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
