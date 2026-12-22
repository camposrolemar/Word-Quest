extends Node
## TEST-ONLY. Leaving the production 3D village without quitting the application.
##
## WHAT THIS PROVES
##   * The village HUD carries a visible HOME control that meets the touch floor and does not
##     overlap the title, movement pad, RUN or the interact prompt at 1280x720, 854x480 or 20:9.
##   * Tapping HOME with a real touch event returns to the production Player Hub through
##     SceneRouter, and a held direction does not survive the transition.
##   * Android Back (the window notification path) returns to the hub.
##   * Escape (`ui_cancel`) returns to the hub.
##   * With the real activity overlay open, Back closes only the overlay and leaves the
##     learner in the village; a second Back returns to the hub.
##   * The avatar cannot be walked behind the overlay, and the controls are restored after
##     the overlay closes.
##   * `quit_on_go_back` is disabled while the village is current and restored when it leaves.
##   * This run writes only to a disposable save.
##
## WHAT THIS DOES NOT PROVE
##   A physical Android Back button. The Back press below is the documented window
##   notification, synthesised in the test; it is not a device test.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_back_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
## Home opens the Day 1 selection screen first; its Discussion and Activity choices load the
## lesson and the activity grid from there.
const HOME_SELECT_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"
const HOME_PATH: String = "HUD/HUDRoot/HomeButton"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"
const RUN_PATH: String = "HUD/HUDRoot/RunButton"
const PROMPT_PATH: String = "HUD/HUDRoot/InteractPrompt"
const ACTIVITY_PATH: String = "ActivityOverlay"

const POSITION_EPSILON: float = 0.05

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	# One process frame is one physics step, so the frame counts below mean the same thing on
	# every run. Same convention as the other scene-driven tests.
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_3d_back_navigation")
	print("== back navigation: production 3D village ==")
	await get_tree().process_frame

	GameState.reset_progress()
	GameState.set_profile("Back Tester", "boy")
	_check(GameState.has_profile(), "a disposable profile exists for the Player Hub")

	# The harness must survive the scene changes it drives. Detaching it from current_scene is
	# what keeps SceneRouter from freeing the test along with the village.
	if get_tree().current_scene == self:
		get_tree().current_scene = null

	_test_layout_sizes()
	await _run()
	_report()


func _run() -> void:
	await _test_home_control()
	await _test_back_notification()
	await _test_escape_cancel()
	await _test_overlay_back()


# --- A. the HOME control -----------------------------------------------------

func _test_home_control() -> void:
	print("")
	print("== A. HOME returns to the Player Hub ==")
	if not await _goto(VILLAGE_SCENE):
		return
	var world: VillageWorld = get_tree().current_scene as VillageWorld
	_check(world != null, "VillageWorld is the current scene")
	if world == null:
		return

	var home: Button = world.get_node_or_null(HOME_PATH) as Button
	var pad: TouchDirectionPad = world.get_node_or_null(PAD_PATH) as TouchDirectionPad
	var run: Button = world.get_node_or_null(RUN_PATH) as Button
	var prompt: PanelContainer = world.get_node_or_null(PROMPT_PATH) as PanelContainer
	var hud: Control = world.get_node_or_null("HUD/HUDRoot") as Control
	_check(home != null, "the HUD carries a HomeButton at %s" % HOME_PATH)
	_check(pad != null and run != null and prompt != null, "the existing HUD controls are present")
	if home == null or pad == null or run == null or prompt == null or hud == null:
		return

	_check(home.is_visible_in_tree(), "HOME is visible on arrival")
	_check(home.text.strip_edges().to_upper() == "BACK", "BACK carries a readable label")
	_check(home.custom_minimum_size.x >= 87.5 and home.custom_minimum_size.y >= 87.5,
		"HOME meets the 88 px touch floor (%.0f x %.0f)" % [
			home.custom_minimum_size.x, home.custom_minimum_size.y,
		])
	_check(not get_tree().quit_on_go_back,
		"quit_on_go_back is disabled while the village is current")
	_check(not SceneRouter.has_return_host(), "no activity overlay is registered on arrival")

	var canvas: Vector2 = world.get_viewport().get_visible_rect().size
	var home_rect: Rect2 = home.get_global_rect()
	_check(home_rect.position.x >= 0.0 and home_rect.position.y >= 0.0
			and home_rect.end.x <= canvas.x and home_rect.end.y <= canvas.y,
		"HOME is inside the visible canvas at %s" % str(canvas))
	_check(home_rect.position.x <= VillageWorld.HUD_CORNER_MARGIN + 0.5
			and home_rect.position.y <= VillageWorld.HUD_CORNER_MARGIN + 0.5,
		"BACK hugs the top-left corner (left %.1f, top %.1f, margin %.1f)"
			% [home_rect.position.x, home_rect.position.y,
				VillageWorld.HUD_CORNER_MARGIN])
	_check(not home_rect.intersects(pad.get_global_rect()), "HOME does not cover the movement pad")
	_check(not home_rect.intersects(run.get_global_rect()), "HOME does not cover RUN")
	_check(not home_rect.intersects(prompt.get_global_rect()), "HOME does not cover the interact prompt")
	for child: Node in hud.get_children():
		var label: Label = child as Label
		if label == null or not label.visible:
			continue
		_check(not home_rect.intersects(label.get_global_rect()),
			"HOME does not cover the HUD label '%s'" % label.text.left(24))

	var player: Player3D = world.get_node_or_null("Player") as Player3D
	_check(player != null, "the learner avatar exists")
	if player == null:
		return

	# Hold a direction with one finger, then tap HOME with another. This is the real GUI hit
	# path, not `pressed.emit()`, and it proves the held direction is dropped before the
	# deferred scene change.
	var _back_touch: InputEventScreenTouch = InputEventScreenTouch.new()
	_back_touch.index = 0
	_back_touch.position = pad.get_global_rect().get_center() + Vector2(0.0, -pad.extent() * 0.5)
	_back_touch.pressed = true
	get_viewport().push_input(_back_touch, true)
	await _frames(2)
	_check(pad.direction() == Vector2(0.0, -1.0), "a direction is held before HOME is tapped")

	_touch_control(home, 1, true)
	await _frames(1)
	_touch_control(home, 1, false)
	# The scene change is deferred, so the world is still alive for these checks.
	_check(pad.direction() == Vector2.ZERO, "tapping HOME drops the held direction")
	_check(not pad.input_enabled, "tapping HOME stands the movement pad down")
	_check(not player.control_enabled, "tapping HOME stops steering before the scene change")
	_check(player.external_direction == Vector2.ZERO,
		"no direction is carried into the Player Hub")

	var arrived: bool = await _await_scene(HUB_SCENE, 900)
	_check(arrived, "HOME reaches the production Player Hub")
	_check(SceneRouter.current_scene_path() == HUB_SCENE,
		"the router's current scene is PlayerHub.tscn (got '%s')" % SceneRouter.current_scene_path())
	_check(get_tree().quit_on_go_back,
		"leaving the village restores quit_on_go_back to the engine default")


# --- B. the Android Back notification ---------------------------------------

func _test_back_notification() -> void:
	print("")
	print("== B. Android Back notification returns to the hub ==")
	if not await _goto(VILLAGE_SCENE):
		return
	_check(get_tree().current_scene is VillageWorld, "the village is current before Back")
	_check(not get_tree().quit_on_go_back, "Back cannot quit while the village is current")

	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var arrived: bool = await _await_scene(HUB_SCENE, 900)
	_check(arrived, "the Back notification reaches the Player Hub")
	_check(SceneRouter.current_scene_path() == HUB_SCENE,
		"the Back notification did not quit or land elsewhere (got '%s')"
			% SceneRouter.current_scene_path())
	_check(get_tree().quit_on_go_back,
		"quit_on_go_back is restored after the Back navigation")


# --- C. Escape / ui_cancel ---------------------------------------------------

func _test_escape_cancel() -> void:
	print("")
	print("== C. Escape (ui_cancel) returns to the hub ==")
	if not await _goto(VILLAGE_SCENE):
		return
	var press: InputEventKey = InputEventKey.new()
	press.keycode = KEY_ESCAPE
	press.physical_keycode = KEY_ESCAPE
	press.pressed = true
	get_tree().root.push_input(press, true)
	var release: InputEventKey = press.duplicate() as InputEventKey
	release.pressed = false
	get_tree().root.push_input(release, true)

	var arrived: bool = await _await_scene(HUB_SCENE, 900)
	_check(arrived, "Escape reaches the Player Hub")
	_check(SceneRouter.current_scene_path() == HUB_SCENE,
		"Escape did not leave the learner in the village (got '%s')"
			% SceneRouter.current_scene_path())


# --- D. Back while the real activity overlay is open -------------------------

func _test_overlay_back() -> void:
	print("")
	print("== D. Back closes the activity overlay first ==")
	if not await _goto(VILLAGE_SCENE):
		return
	var world: VillageWorld = get_tree().current_scene as VillageWorld
	_check(world != null, "VillageWorld is the current scene")
	if world == null:
		return

	var player: Player3D = world.get_node_or_null("Player") as Player3D
	var pad: TouchDirectionPad = world.get_node_or_null(PAD_PATH) as TouchDirectionPad
	var home: Button = world.get_node_or_null(HOME_PATH) as Button
	var prompt: PanelContainer = world.get_node_or_null(PROMPT_PATH) as PanelContainer
	var overlay: ActivityOverlay3D = world.get_node_or_null(ACTIVITY_PATH) as ActivityOverlay3D
	_check(player != null and pad != null and home != null and prompt != null and overlay != null,
		"the avatar, HUD controls and activity overlay exist")
	if player == null or pad == null or home == null or prompt == null or overlay == null:
		return

	var anchor: Vector3 = world.marker_anchor("home")
	_check(anchor != Vector3.ZERO, "the Home signpost publishes an anchor")
	if anchor == Vector3.ZERO:
		return
	player.global_position = anchor + Vector3(0.0, 0.2, 1.4)
	player.velocity = Vector3.ZERO
	for _step: int in 240:
		await get_tree().physics_frame
		if player.is_on_floor() and player.velocity.length() < 0.01:
			break
	await _frames(8)
	_check(world.active_marker_id() == "home",
		"the learner is parked inside the Home interaction ring (got '%s')"
			% world.active_marker_id())
	_check(prompt.visible, "the interact prompt is available at the Home signpost")
	if not prompt.visible:
		return

	var position_before: Vector3 = player.global_position
	_touch_control(prompt, 1, true)
	_touch_control(prompt, 1, false)
	var opened: bool = false
	for _frame: int in 120:
		await _frames(1)
		if overlay.is_open():
			opened = true
			break
	_check(opened, "ENTER opens the real activity overlay")
	if not opened:
		return
	_check(overlay.hosted_screen() == HOME_SELECT_SCENE,
		"the overlay hosts the Day 1 HOME selection (got '%s')" % overlay.hosted_screen())
	_check(GameState.active_session_id == "home",
		"the shipped session handoff ran (active_session_id='%s')" % GameState.active_session_id)
	_check(home.disabled, "HOME is disabled behind the activity")
	_check(not pad.input_enabled, "the movement pad is disabled behind the activity")
	_check(not player.control_enabled and not player.simulate_physics,
		"the avatar is frozen while the activity owns the screen")

	# Keyboard input is the path that is easiest to leave running behind a paused world.
	Input.action_press("move_up")
	await _frames(60)
	Input.action_release("move_up")
	await _frames(2)
	_check(player.global_position.distance_to(position_before) <= POSITION_EPSILON,
		"the avatar cannot walk behind the activity (moved %.4f m)"
			% player.global_position.distance_to(position_before))

	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var closed: bool = false
	for _frame: int in 90:
		await _frames(1)
		if not overlay.is_open():
			closed = true
			break
	_check(closed, "the first Back closes the activity overlay")
	_check(SceneRouter.current_scene_path() == VILLAGE_SCENE,
		"the first Back leaves the learner in the village (got '%s')"
			% SceneRouter.current_scene_path())
	_check(not SceneRouter.has_return_host(), "the router's return host is released")
	_check(GameState.active_session_id == "",
		"aborting the activity clears the half-finished session id")
	_check(GameState.attempts_for("home") == 0, "aborting records no attempt")
	_check(player.control_enabled and player.simulate_physics,
		"the avatar is handed back after the overlay closes")
	_check(pad.input_enabled, "the movement pad listens again after the overlay")
	_check(not home.disabled, "HOME is usable again after the overlay")
	_check(player.global_position.distance_to(position_before) <= POSITION_EPSILON,
		"the learner is still where they were (moved %.4f m)"
			% player.global_position.distance_to(position_before))

	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	var arrived: bool = await _await_scene(HUB_SCENE, 900)
	_check(arrived, "the second Back returns to the Player Hub")
	_check(get_tree().quit_on_go_back,
		"quit_on_go_back is restored after the second Back")


# --- layout at more than one aspect ratio -----------------------------------

## The headless display driver cannot resize its window, so the two non-native sizes are
## checked as geometry. The formulas mirror `VillageWorld._apply_hud_layout()` and read the
## production band constants, while the 1280x720 case is also measured on the real controls in
## section A.
func _test_layout_sizes() -> void:
	print("")
	print("== HUD layout at four aspect ratios ==")
	# The canvases are the LOGICAL sizes the project's canvas_items + expand stretch
	# produces for each window: 16:9 windows always map to 1280x720, a 1024x600
	# window to 1280x750, a 20:9 window to 1600x720 and a 600x800 portrait window
	# to 1280x1707.
	var cases: Array[Dictionary] = [
		{"label": "1280x720 (16:9)", "canvas": Vector2(1280.0, 720.0), "window_height": 720.0},
		{"label": "854x480 (16:9)", "canvas": Vector2(1280.0, 720.0), "window_height": 480.0},
		{"label": "1024x600 (16:9.4)", "canvas": Vector2(1280.0, 750.0), "window_height": 600.0},
		{"label": "1600x720 (20:9)", "canvas": Vector2(1600.0, 720.0), "window_height": 720.0},
		{"label": "600x800 (portrait)", "canvas": Vector2(1280.0, 1707.0), "window_height": 800.0},
	]
	for entry: Dictionary in cases:
		var label: String = str(entry["label"])
		var canvas: Vector2 = entry["canvas"] as Vector2
		var scale: float = clampf(
			minf(canvas.x / UIKit.DESIGN_SIZE.x, canvas.y / UIKit.DESIGN_SIZE.y),
			UIKit.MIN_SCALE,
			UIKit.MAX_SCALE
		)
		var target: float = maxf(
			UIKit.touch_size_for_window_height(float(entry["window_height"])),
			96.0 * scale
		)
		var gap: float = maxf(
			UIKit.MIN_CLEARANCE, target * UIKit.MIN_CLEARANCE / UIKit.MIN_TOUCH_PHYSICAL)
		var rects: Dictionary = _hud_rects(canvas, target, scale)
		var home: Rect2 = rects["home"] as Rect2
		_check(target >= 87.5 and home.size.y >= 87.5,
			"HOME's target meets the touch floor at %s (%.0f x %.0f)" % [label, target, target])
		_check(home.position.x >= 0.0 and home.position.y >= 0.0
				and home.end.x <= canvas.x and home.end.y <= canvas.y,
			"HOME is inside the canvas at %s" % label)
		var corner: float = VillageWorld.HUD_CORNER_MARGIN * scale
		_check(home.position.x <= corner + 0.5 and home.position.y <= corner + 0.5,
			"BACK hugs the top-left corner at %s (left %.1f, top %.1f, margin %.1f)"
				% [label, home.position.x, home.position.y, corner])
		for key: String in ["pad", "run", "enter", "jump", "prompt", "reset", "cam"]:
			var other: Rect2 = rects[key] as Rect2
			_check(not home.intersects(other),
				"HOME does not overlap %s at %s" % [key, label])
		var reset: Rect2 = rects["reset"] as Rect2
		var cam: Rect2 = rects["cam"] as Rect2
		_check(is_equal_approx(reset.end.x, canvas.x - corner)
				and is_equal_approx(reset.position.y, corner),
			"RESET hugs the top-right corner at %s (top %.1f, right margin %.1f)"
				% [label, reset.position.y, canvas.x - reset.end.x])
		_check(is_equal_approx(cam.end.x + gap, reset.position.x)
				and is_equal_approx(cam.position.y, reset.position.y),
			"1ST PERSON sits immediately left of RESET at %s (top %.1f, gap %.1f)"
				% [label, cam.position.y, reset.position.x - cam.end.x])
		_check(not reset.intersects(cam),
			"RESET and 1ST PERSON do not overlap at %s" % label)
		for key: String in ["pad", "run", "enter", "jump", "prompt"]:
			var other: Rect2 = rects[key] as Rect2
			_check(not reset.intersects(other) and not cam.intersects(other),
				"RESET / 1ST PERSON do not overlap %s at %s" % [key, label])


func _hud_rects(canvas: Vector2, target: float, scale: float) -> Dictionary:
	var gap: float = maxf(
		UIKit.MIN_CLEARANCE,
		target * UIKit.MIN_CLEARANCE / UIKit.MIN_TOUCH_PHYSICAL
	)
	var margin_x: float = UIKit.safe_inset(canvas.x, true)
	var margin_y: float = UIKit.safe_inset(canvas.y, false)
	var pad_edge: float = target * 2.0
	# Conservative dynamic ENTER width (longest label "ENTER LIBUACAN COLD SPRING"
	# at the action font size, plus stylebox margins); production measures the
	# real control at native size in section A.
	var enter_font_size: float = float(maxi(20, int(round(target * 0.26))))
	var enter_width: float = maxf(target, 26.0 * enter_font_size * 0.55 + 60.0)
	var corner: float = VillageWorld.HUD_CORNER_MARGIN * scale
	# The real button can be wider than its target because "HOME" needs room at the minimum
	# font. Use the observed ratio as a conservative width; the 1280x720 section measures the
	# actual control, and the right edge stays on the safe inset in every case.
	var home_width: float = maxf(target, target * 1.4)
	# Conservative widths for the top-right group; the live controls are measured
	# separately in the 1280x720 section and by the corner probe.
	var reset_width: float = maxf(target, target * 1.1)
	var cam_width: float = maxf(target, target * 1.15)
	return {
		"reset": Rect2(
			canvas.x - corner - reset_width,
			corner,
			reset_width,
			target
		),
		"cam": Rect2(
			canvas.x - corner - reset_width - gap - cam_width,
			corner,
			cam_width,
			target
		),
		"pad": Rect2(margin_x, canvas.y - margin_y - pad_edge, pad_edge, pad_edge),
		"run": Rect2(
			canvas.x - margin_x - target,
			canvas.y - margin_y - target,
			target,
			target
		),
		"enter": Rect2(
			canvas.x - margin_x - target - gap - enter_width,
			canvas.y - margin_y - target,
			enter_width,
			target
		),
		"jump": Rect2(
			canvas.x - margin_x - target - gap - enter_width - gap - target,
			canvas.y - margin_y - target,
			target,
			target
		),
		"prompt": Rect2(
			canvas.x * 0.5 - 280.0 * scale,
			canvas.y * 0.66 - 48.0 * scale,
			560.0 * scale,
			96.0 * scale
		),
		"home": Rect2(
			corner,
			corner,
			home_width,
			target
		),
	}


# --- helpers -----------------------------------------------------------------

func _goto(path: String) -> bool:
	if not SceneRouter.goto_scene(path):
		_check(false, "SceneRouter accepted '%s'" % path)
		return false
	var arrived: bool = await _await_scene(path, 900)
	_check(arrived, "scene change to '%s' completed" % path)
	return arrived


func _await_scene(path: String, max_frames: int) -> bool:
	for _frame: int in max_frames:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene() and SceneRouter.current_scene_path() == path:
			await _frames(4)
			return true
	return false


func _touch_control(control: Control, index: int, pressed: bool) -> void:
	if control == null or not is_instance_valid(control):
		return
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = control.get_global_rect().get_center()
	event.pressed = pressed
	# `true` = the position is already in this viewport's canvas space, which is the space
	# `get_global_rect()` and the production hit tests both use.
	get_viewport().push_input(event, true)


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("   %d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - HOME, Back and Escape return to the hub without quitting.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
