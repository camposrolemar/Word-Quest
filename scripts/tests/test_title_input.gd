extends Node
## TEST-ONLY. Proves the title screen's buttons are actually clickable through the GUI
## hit-testing system, not merely that pressing them would work.
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" --script res://scripts/tests/test_title_input.gd
##
## WHY THIS EXISTS: test_title_navigation calls Button.emit_signal("pressed"), which
## bypasses hit-testing completely. It passed for a long time while PLAY, Settings and
## Credits were all unw clickable in the running game, because every button in
## TitleScreen.tscn had mouse_filter = 2 (MOUSE_FILTER_IGNORE). A signal test cannot
## catch that; only dispatching a real InputEventMouseButton through the viewport can.
##
## The check is twofold:
##   1. every interactive control reports a mouse filter that can accept input, and
##   2. the control the viewport reports as hovered at the button's centre is the button
##      itself, so nothing decorative is sitting on top of it swallowing the click.

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

## mouse_filter values that let a control receive input.
const ACCEPTING: Array[int] = [Control.MOUSE_FILTER_STOP, Control.MOUSE_FILTER_PASS]

var _failures: int = 0
## The title flow only changes GameState in memory today, but it is an automated entry point
## that touches the profile, so it gets the same disposable save as every other one.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_title_input")
	print("WORD QUEST - title screen real-input test")
	print("")

	# begin_for takes a CanvasItem; this harness is a plain Node, so the scale is set
	# directly for the viewport size under test.
	UIKit.begin(Vector2(1280, 720))
	GameState.reset_progress()
	GameState.set_profile("Ana", "ana")

	# A real viewport so the GUI system resolves hover targets the same way it does when
	# the game is actually running.
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var title: Node = load(TITLE_SCENE).instantiate()
	viewport.add_child(title)

	# One frame for UIKit's scale, the deferred logo layout and the runtime backdrop.
	for frame: int in 4:
		await get_tree().process_frame

	# The landing page now offers exactly one route -- PLAY -- so that is the only control
	# this test can honestly exercise. Settings lives on the Player Hub, not here.
	await _check_clickable(title, "ButtonContainer/PlayButton", "PLAY")
	_check_no_decorative_blockers(title)

	# Teardown quiesce (not an assertion change): instantiating TitleScreen
	# defers a threaded CharacterSelect prewarm, and Godot offers no cancel for
	# an in-flight threaded load. Quitting mid-compile makes the loader thread
	# emit exit-time SCRIPT ERRORs that the suite runner counts as failures,
	# even though every assertion above passed. A real session sitting on the
	# title screen lets that load finish; do the same before quitting.
	var deadline_ms: int = Time.get_ticks_msec() + 20000
	while not SceneRouter.is_scene_prewarmed(CHARACTER_SELECT_SCENE) \
			and Time.get_ticks_msec() < deadline_ms:
		await get_tree().process_frame

	_report()


## Asserts the control accepts mouse input AND that a hover dispatched to its own centre
## resolves to that control rather than to some decorative node drawn on top of it.
func _check_clickable(root: Node, path: String, label: String) -> void:
	var control: Control = root.get_node_or_null(path) as Control
	if control == null:
		_fail("%s: node '%s' is missing" % [label, path])
		return

	if not ACCEPTING.has(control.mouse_filter):
		_fail("%s: mouse_filter is %d, which makes the control invisible to the mouse (needs STOP=0 or PASS=1)"
			% [label, control.mouse_filter])
	else:
		print("   ok   %s accepts mouse input (mouse_filter=%d)" % [label, control.mouse_filter])

	var rect: Rect2 = Rect2(control.global_position, control.size)
	if rect.size.x < 1.0 or rect.size.y < 1.0:
		_fail("%s: has no size (%s)" % [label, str(rect.size)])
		return

	var viewport: Viewport = control.get_viewport()
	var centre: Vector2 = rect.get_center()

	# Ask the GUI system directly who would receive a click at this point.
	var hovered: Control = viewport.gui_get_hovered_control()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = centre
	motion.global_position = centre
	viewport.push_input(motion, true)
	await get_tree().process_frame
	hovered = viewport.gui_get_hovered_control()

	if hovered == control:
		print("   ok   hover at %s resolves to %s" % [str(centre.round()), control.name])
	else:
		var blocker: String = "nothing" if hovered == null else "%s (%s)" % [hovered.name, hovered.get_class()]
		_fail("%s: a real hover at its centre resolves to %s, not the button" % [label, blocker])


## Sweeps for decorative Controls that would swallow a click anywhere near the action
## band. Reports anything with a blocking filter that overlaps PLAY.
func _check_no_decorative_blockers(root: Node) -> void:
	var play: Control = root.get_node_or_null("ButtonContainer/PlayButton") as Control
	if play == null:
		_fail("PLAY missing, cannot sweep for blockers")
		return
	var play_rect: Rect2 = Rect2(play.global_position, play.size)
	var blockers: PackedStringArray = PackedStringArray()
	_collect_blockers(root, play_rect, blockers, 0)
	if blockers.is_empty():
		print("   ok   no decorative control overlaps PLAY")
		return
	for name: String in blockers:
		_fail("decorative node %s overlaps PLAY and would swallow clicks" % name)


func _collect_blockers(node: Node, play_rect: Rect2, found: PackedStringArray, depth: int) -> void:
	if depth > 12:
		return
	for child: Node in node.get_children():
		if not (child is Control):
			continue
		var control: Control = child
		# Skip the button itself and its own subtree, and anything invisible or empty.
		if control == control.get_node_or_null("../../ButtonContainer/PlayButton"):
			continue
		if not control.visible or control.size.x < 1.0 or control.size.y < 1.0:
			continue
		var rect: Rect2 = Rect2(control.global_position, control.size)
		# A control that accepts input and sits over PLAY is the problem we are hunting.
		if ACCEPTING.has(control.mouse_filter) and rect.intersects(play_rect):
			found.append("%s (%s, mouse_filter=%d)" % [control.name, control.get_class(), control.mouse_filter])
		_collect_blockers(child, play_rect, found, depth + 1)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	if not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("RESULT: PASS - PLAY receives real mouse input.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d assertion(s) failed." % _failures)
	get_tree().quit(1)
