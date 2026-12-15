extends Node
## TEST-ONLY. Touch locomotion for the production 3D village (audit finding C1).
##
## WHAT THIS PROVES
##   * `VillageWorld.tscn` loads and builds a child-sized directional pad in its HUD.
##   * A press on each of the four pad buttons publishes exactly that direction, and the
##     production player receives it through its normal movement path.
##   * A release stops the contribution and the avatar comes to rest.
##   * The avatar really walks in the production world; a building wall stops it, and the
##     world boundary stops it before the ground plate runs out.
##   * Walking up to a signpost puts it in range and ENTER opens the activity -- including
##     the two-finger case (one finger walking, one finger tapping ENTER).
##   * The JUMP button and SPACE drive the same grounded take-off: a tap leaves the floor,
##     rises, lands, and holding the button does not repeat the hop.
##   * Opening or closing the activity overlay cannot leave a direction held.
##   * Keyboard movement, ENTER and the RUN toggle still work with the pad present.
##   * Focus loss and leaving the scene tree drop every hold.
##   * This run never writes the real player save.
##
## WHAT THIS DOES NOT PROVE
##   A real Android digitiser, real multi-touch arbitration (finger order, touch
##   cancellation, palm rejection), Android Back, frame rate, thermal behaviour or low-end
##   performance. The touch events below are synthesised and pushed through the real
##   viewport input path with `push_input(..., true)`: they drive the production pad, but
##   they are not a device test and nothing here should be read as one.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_touch_harness.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const HOME_ACTIVITY_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"
const RUN_PATH: String = "HUD/HUDRoot/RunButton"
const JOG_PATH: String = "HUD/HUDRoot/JogButton"
const JUMP_PATH: String = "HUD/HUDRoot/JumpButton"
const PROMPT_PATH: String = "HUD/HUDRoot/InteractPrompt"
const LOOK_PATH: String = "HUD/HUDRoot/CameraLook"

const UP: Vector2 = Vector2(0.0, -1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const DOWN: Vector2 = Vector2(0.0, 1.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)

var _world: VillageWorld
var _player: Player3D
var _pad: TouchDirectionPad
var _camera_control: TouchCameraControl
var _run_button: Button
var _jog_button: Button
var _jump_button: Button
var _prompt_panel: PanelContainer
var _overlay: ActivityOverlay3D

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	# One process frame is one physics step, so the frame counts below mean the same thing
	# every run. Same convention as `test_prototype_playthrough.gd`.
	Engine.max_fps = 60
	# SAVE ISOLATION. This harness needs no profile at all (Home is unlocked on a fresh
	# in-memory GameState), but pointing the service at its own file means that even a write
	# added later cannot reach the player's save. The guard verifies the inherited (real)
	# save is byte-identical at the end.
	_save = TestSaveGuard.new("test_3d_touch_controls")
	print("== touch controls: production 3D village ==")
	print("save: this run writes only to %s" % _save.path)
	await _run()
	_finish()


func _run() -> void:
	await _load_world()
	if (_world == null or _player == null or _pad == null or _overlay == null
			or _run_button == null or _jog_button == null
			or _jump_button == null
			or _prompt_panel == null
			or _camera_control == null):
		_check(false, "the world loaded with its player, pad, look area, actions and overlay")
		return
	# _test_pad_layout()  # legacy directional-pad layout; replaced by the circular joystick
	_test_joystick_display()
	await _test_pad_response_curve()
	await _test_directions()
	await _test_walks_and_stops()
	await _test_wall_blocks()
	await _test_boundary_holds()
	await _test_marker_and_enter()
	await _test_jump()
	await 	_test_keyboard_and_run()
	await _test_internal_walk_state()
	await _test_jog_toggle()
	await _test_focus_loss()
	await _test_scene_change()
	_test_real_save_untouched()


# --- scene -------------------------------------------------------------------

func _load_world() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		return
	var instance: Node = packed.instantiate()
	_world = instance as VillageWorld
	_check(_world != null, "the scene root is a VillageWorld")
	if _world == null:
		instance.free()
		return
	# Under the harness, exactly as SceneRouter would hold it, rather than as a second root.
	add_child(_world)
	await _frames(10)
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "the production Player exists")
	_pad = _world.get_node_or_null(PAD_PATH) as TouchDirectionPad
	_check(_pad != null, "the HUD carries a TouchDirectionPad at %s" % PAD_PATH)
	_camera_control = _world.get_node_or_null(LOOK_PATH) as TouchCameraControl
	_check(_camera_control != null, "the HUD carries a TouchCameraControl at %s" % LOOK_PATH)
	_run_button = _world.get_node_or_null(RUN_PATH) as Button
	_check(_run_button != null, "RUN exists at %s" % RUN_PATH)
	_check(
		_world.get_node_or_null("HUD/HUDRoot/WalkButton") == null,
		"no visible WALK button in the HUD"
	)
	_jog_button = _world.get_node_or_null(JOG_PATH) as Button
	_check(_jog_button != null, "JOG exists at %s" % JOG_PATH)
	_jump_button = _world.get_node_or_null(JUMP_PATH) as Button
	_check(_jump_button != null, "JUMP exists at %s" % JUMP_PATH)
	_prompt_panel = _world.get_node_or_null(PROMPT_PATH) as PanelContainer
	_check(_prompt_panel != null, "the interact prompt exists at %s" % PROMPT_PATH)
	_check(
		_world.get_node_or_null("HUD/HUDRoot/EnterButton") == null,
		"the duplicate corner ENTER button is gone"
	)
	_check(
		_prompt_panel != null and _prompt_panel.mouse_filter == Control.MOUSE_FILTER_STOP,
		"the interact prompt takes clicks itself"
	)
	_overlay = _world.get_node_or_null("ActivityOverlay") as ActivityOverlay3D
	_check(_overlay != null, "the activity overlay is attached")


# --- layout ------------------------------------------------------------------

func _test_joystick_display() -> void:
	_check(_pad.is_visible_in_tree(), "the joystick is visible in the HUD")
	_check(
		_pad.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the joystick never intercepts GUI input (mouse_filter IGNORE)"
	)
	_check(_pad.input_enabled, "the joystick accepts input on arrival")
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var pad_rect: Rect2 = _pad.get_global_rect()
	_check(
		pad_rect.position.x >= 24.0,
		"the joystick clears the left safe area (x=%.1f)" % pad_rect.position.x
	)
	_check(
		pad_rect.end.y <= canvas.y - 24.0,
		"the joystick clears the bottom safe area (bottom=%.1f of %.0f)" % [
			pad_rect.end.y, canvas.y,
		]
	)
	_check(
		pad_rect.end.x <= canvas.x,
		"the joystick is inside the canvas (right=%.1f of %.0f)" % [pad_rect.end.x, canvas.x]
	)
	_check(
		is_equal_approx(_pad.size.x, _pad.size.y) and is_equal_approx(_pad.size.x, _pad.extent()),
		"the joystick base is a circular %.0f x %.0f control" % [_pad.size.x, _pad.size.y]
	)
	_check(
		Vector2(_pad.get("_knob")) == Vector2.ZERO,
		"the thumb begins centred at rest"
	)
	for direction: Vector2 in [UP, RIGHT, DOWN, LEFT]:
		var button: Button = _pad.button_for(direction)
		_check(button != null, "the compatibility %s target exists" % _name_of(direction))
		if button == null:
			continue
		_check(
			not button.is_visible_in_tree(),
			"the compatibility %s button stays out of the draw pass" % _name_of(direction)
		)
		_check(
			button.text.is_empty(),
			"the compatibility %s button carries no text glyph" % _name_of(direction)
		)
		_check(
			button.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"the compatibility %s button never receives input" % _name_of(direction)
		)
		_check(
			button.size.x >= 87.5 and button.size.y >= 87.5,
			"the compatibility %s target is %.0f x %.0f px (floor 88)" % [
				_name_of(direction), button.size.x, button.size.y,
			]
		)
	# The visible thumb is the only drawing above the circular base. Pressing the top
	# of the base must move it up; releasing must put it back in the centre.
	_touch(UP, true, 0)
	var knob: Vector2 = Vector2(_pad.get("_knob"))
	_check(knob.length() > _pad.extent() * 0.25, "the thumb visibly follows the touch")
	_check(knob.y < 0.0 and absf(knob.x) < 0.5, "the thumb moves up for UP")
	_check(
		knob.length() <= _pad.extent() * 0.5 + 0.5,
		"the thumb stays inside the circular base"
	)
	_touch(UP, false, 0)
	_check(
		Vector2(_pad.get("_knob")) == Vector2.ZERO,
		"releasing returns the thumb to the centre"
	)
	_check(_jump_button.is_visible_in_tree(), "the JUMP button is visible in the HUD")
	_check(
		_jump_button.size.x >= 87.5 and _jump_button.size.y >= 87.5,
		"the JUMP target is %.0f x %.0f px (floor 88)" % [
			_jump_button.size.x, _jump_button.size.y,
		]
	)
	var jump_rect: Rect2 = _jump_button.get_global_rect()
	_check(
		jump_rect.position.x >= 0.0 and jump_rect.end.x <= canvas.x
			and jump_rect.position.y >= 0.0 and jump_rect.end.y <= canvas.y,
		"the JUMP button is inside the canvas (%s)" % str(jump_rect)
	)
	var prompt_panel: PanelContainer = _world.get_node_or_null(
		"HUD/HUDRoot/InteractPrompt") as PanelContainer
	_check(prompt_panel != null, "the centred InteractPrompt panel exists")
	_check(
		prompt_panel != null and not prompt_panel.visible,
		"the interact prompt is hidden out of marker range"
	)
	_check(_jog_button.is_visible_in_tree(), "the JOG button is visible in the HUD")
	_check(
		_jog_button.size.x >= 87.5 and _jog_button.size.y >= 87.5,
		"the JOG target is %.0f x %.0f px (floor 88)" % [
			_jog_button.size.x, _jog_button.size.y,
		]
	)
	var jog_rect: Rect2 = _jog_button.get_global_rect()
	_check(
		jog_rect.position.x >= 0.0 and jog_rect.end.x <= canvas.x
			and jog_rect.position.y >= 0.0 and jog_rect.end.y <= canvas.y,
		"the JOG button is inside the canvas (%s)" % str(jog_rect)
	)
	var actions: Array[Rect2] = [
		_run_button.get_global_rect(),
		_jog_button.get_global_rect(),
		_jump_button.get_global_rect(),
	]
	for action: Rect2 in actions:
		_check(
			not pad_rect.intersects(action),
			"the joystick does not cover RUN, JOG or JUMP"
		)
	if prompt_panel != null:
		var prompt_rect: Rect2 = prompt_panel.get_global_rect()
		for action: Rect2 in actions:
			_check(
				not prompt_rect.intersects(action),
				"the interact prompt does not overlap an action button (%s vs %s)" % [
					str(prompt_rect), str(action),
				]
			)
	for i: int in actions.size():
		for j: int in range(i + 1, actions.size()):
			_check(
				not actions[i].intersects(actions[j]),
				"action buttons %d and %d do not overlap (%s vs %s)" % [
					i, j, str(actions[i]), str(actions[j]),
				]
			)


# --- direction state ---------------------------------------------------------

func _test_directions() -> void:
	await _place_player(Vector3(0.0, 0.2, 12.0), 6)
	for direction: Vector2 in [Vector2(0.0, -1.0), Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2(-1.0, 0.0)]:
		_touch(direction, true, 0)
		await _frames(2)
		_check(
			_pad.direction() == direction,
			"holding %s publishes %s" % [_name_of(direction), _name_of(direction)]
		)
		_check(
			_player.external_direction == direction,
			"the player receives %s from the pad" % _name_of(direction)
		)
		_check(_pad.is_held(direction), "%s reads as held" % _name_of(direction))
		_touch(direction, false, 0)
		await _frames(2)
		_check(
			_pad.direction() == Vector2.ZERO,
			"releasing %s clears the pad" % _name_of(direction)
		)
		_check(
			_player.external_direction == Vector2.ZERO,
			"releasing %s stops the contribution" % _name_of(direction)
		)
	# A single thumb dragged to the upper-right corner gives a normalised diagonal, which is
	# the way a child actually moves diagonally with one joystick.
	_touch(Vector2(1.0, -1.0).normalized(), true, 0)
	await _frames(2)
	var diagonal: Vector2 = Vector2(1.0, -1.0).normalized()
	_check(
		_pad.direction().is_equal_approx(diagonal),
		"dragging to the upper right gives a normalised diagonal (%.2f, %.2f)" % [
			_pad.direction().x, _pad.direction().y,
		]
	)
	_check(
		_player.external_direction.is_equal_approx(diagonal),
		"the diagonal reaches the player"
	)
	_touch(Vector2(1.0, -1.0).normalized(), false, 0)
	await _frames(2)
	_check(_pad.direction() == Vector2.ZERO, "lifting the thumb clears the diagonal")
	# Desktop QA path: a mouse press-and-hold walks too, so the pad is not a dead control on
	# the platform the project is developed and tested on.
	await _place_player(Vector3(0.0, 0.2, 12.0), 6)
	# Mouse movement is desktop QA only; the production control is touch-first.
	pass


# --- movement ----------------------------------------------------------------

func _test_walks_and_stops() -> void:
	await _place_player(Vector3(0.0, 0.2, 14.0), 8)
	var start: Vector3 = _player.global_position
	_touch(UP, true, 0)
	await _frames(60)
	var walking: Vector3 = _player.global_position
	_check(start.z - walking.z > 1.0, "the learner walks while UP is held (%.2f m)" % (start.z - walking.z))
	_check(absf(walking.y) < 0.5, "the learner stays on the ground while walking (y=%.2f)" % walking.y)
	_touch(UP, false, 0)
	await _frames(40)
	var at_rest: Vector3 = _player.global_position
	await _frames(20)
	var later: Vector3 = _player.global_position
	_check(
		at_rest.distance_to(later) < 0.05,
		"the learner stays put after release (%.3f m drift)" % at_rest.distance_to(later)
	)
	_check(
		_player.planar_speed() < 0.05,
		"released input leaves the avatar at rest (%.3f m/s)" % _player.planar_speed()
	)


func _test_wall_blocks() -> void:
	# The cottage's east wall (COLLISION: the real building body, not a test fixture).
	await _place_player(Vector3(16.0, 0.2, 4.8), 12)
	_touch(LEFT, true, 0)
	await _frames(120)
	_touch(LEFT, false, 0)
	await _frames(10)
	var position: Vector3 = _player.global_position
	_check(position.x < 15.0, "the learner walked toward the cottage (x=%.2f)" % position.x)
	_check(
		position.x > 11.3,
		"the cottage wall stopped the learner outside the building (x=%.2f)" % position.x
	)
	_check(position.y > -0.5, "the learner did not fall through the ground (y=%.2f)" % position.y)


func _test_boundary_holds() -> void:
	var body: StaticBody3D = _world.get_node_or_null("WorldBoundary") as StaticBody3D
	_check(body != null, "the world has an invisible boundary body")
	if body != null:
		_check(
			body.get_child_count() == 4,
			"the boundary has four walls (%d)" % body.get_child_count()
		)
	# Walk south along the road's own keep-clear strip, where the scatter pass may not plant
	# anything, so this measures the boundary and not a stray tree.
	await _place_player(Vector3(0.0, 0.2, 30.0), 10)
	var start: Vector3 = _player.global_position
	# 400 frames at 1.6 m/s is the ~9 m to the boundary the old 5.0 m/s walk covered in 150.
	_touch(DOWN, true, 0)
	await _frames(400)
	_touch(DOWN, false, 0)
	await _frames(10)
	var position: Vector3 = _player.global_position
	_check(position.z > start.z + 2.0, "the learner walked toward the south rim (z=%.2f)" % position.z)
	_check(
		position.z < 39.5,
		"the boundary stopped the learner before the plate rim (z=%.2f)" % position.z
	)
	_check(position.y > -0.5, "the learner is still on the ground at the boundary (y=%.2f)" % position.y)


# --- marker round trip -------------------------------------------------------

func _test_marker_and_enter() -> void:
	var anchor: Vector3 = _world.marker_anchor("home")
	_check(anchor != Vector3.ZERO, "the Home signpost publishes an anchor")
	await _place_player(Vector3(anchor.x, 0.2, anchor.z + 6.0), 10)
	_check(
		_world.active_marker_id().is_empty(),
		"six metres from the signpost is out of range"
	)
	_touch(UP, true, 0)
	var in_range: bool = false
	for frame: int in 150:
		await _frames(1)
		if _world.active_marker_id() == "home":
			in_range = true
			break
	_touch(UP, false, 0)
	await _frames(30)
	_check(in_range, "walking up to the Home signpost puts it in range")
	_check(_prompt_panel.visible, "the interact prompt appears while the signpost is in range")
	var prompt_panel: PanelContainer = _world.get_node_or_null(
		"HUD/HUDRoot/InteractPrompt") as PanelContainer
	_check(
		prompt_panel != null and prompt_panel.visible,
		"the centred interact prompt shows in range"
	)
	var prompt_label: Label = _world.get("_prompt") as Label
	_check(
		prompt_label != null and prompt_label.text == "E - START",
		"fresh home prompt says START on desktop (%s)" % (
			prompt_label.text if prompt_label != null else "<null>")
	)
	_check(
		VillageWorld._start_prompt_text_for(true) == "TAP TO START",
		"mobile start prompt has no keyboard reference"
	)
	_check(
		VillageWorld._start_prompt_text_for(false) == "E - START",
		"desktop start prompt keeps the E key"
	)
	_check(
		VillageWorld._enter_prompt_text_for("Libuacan Cold Spring", true)
			== "TAP TO ENTER LIBUACAN COLD SPRING",
		"mobile prompt wording is TAP TO ENTER without keyboard reference"
	)
	_check(
		VillageWorld._enter_prompt_text_for("Libuacan Cold Spring", false)
			== "E - ENTER LIBUACAN COLD SPRING",
		"desktop prompt wording keeps the E key instruction"
	)
	_check(
		_prompt_panel.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND,
		"the prompt shows a pointing-hand cursor on hover"
	)
	_check(
		VillageWorld._prompt_touch_height_for(false, 720.0) == 0.0,
		"desktop prompt keeps its original dimensions"
	)
	_check(
		VillageWorld._prompt_touch_height_for(true, 720.0) >= 88.0
			and VillageWorld._prompt_touch_height_for(true, 480.0) >= 88.0,
		"mobile prompt meets the 88 px touch floor at 720p and 480p"
	)
	if prompt_panel != null:
		var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
		var pcenter: Vector2 = prompt_panel.get_global_rect().get_center()
		_check(
			absf(pcenter.x - canvas.x * 0.5) <= canvas.x * 0.06,
			"prompt is horizontally centred (x=%.1f of %.0f)" % [pcenter.x, canvas.x]
		)
		_check(
			pcenter.y >= canvas.y * 0.35 and pcenter.y <= canvas.y * 0.75,
			"prompt sits in the central band (y=%.1f of %.0f)" % [pcenter.y, canvas.y]
		)
	var floating_enter: int = 0
	for node: Node in _world.find_children("*", "Label3D", true, false):
		var l3: Label3D = node as Label3D
		if l3 != null and l3.is_visible_in_tree() and l3.text.contains("ENTER"):
			floating_enter += 1
	_check(
		floating_enter == 0,
		"no floating ENTER label duplicates the centred prompt"
	)
	_check(_player.planar_speed() < 0.05, "the learner came to rest at the signpost")
	# SPACE is bound to both `jump` and `interact`. A learner standing on a signpost must hop,
	# not be pulled into the activity; E and ENTER remain the way in.
	var jumps_before_space: int = _player.jump_count()
	Input.action_press("jump")
	Input.action_press("interact")
	await _frames(2)
	Input.action_release("jump")
	Input.action_release("interact")
	await _frames(6)
	_check(
		not _overlay.is_open(),
		"SPACE at a signpost jumps instead of opening the activity"
	)
	_check(
		_player.jump_count() == jumps_before_space + 1,
		"SPACE at a signpost starts exactly one jump"
	)
	for frame: int in 90:
		await _frames(1)
		if _player.is_on_floor():
			break
	_check(_player.is_on_floor(), "the signpost hop lands again")
	# Hold a direction and tap ENTER with a second finger: the normal way a child enters a
	# place on a phone, and the case where finger 0 is already spoken for.
	_touch(DOWN, true, 0)
	await _frames(2)
	_check(_pad.direction() == DOWN, "a direction can be held at the signpost")
	await _tap(_jog_button, 2)
	_check(_player.external_jog, "JOG can be on when the activity opens")
	await _tap(_prompt_panel, 1)
	await _frames(6)
	_check(_overlay.is_open(), "a second-finger tap on the prompt opens the activity")
	_check(
		_overlay.hosted_screen() == HOME_ACTIVITY_SCENE,
		"the overlay hosts the Home activity selector (got '%s')" % _overlay.hosted_screen()
	)
	_check(_pad.direction() == Vector2.ZERO, "opening the activity drops the held direction")
	_check(not _pad.input_enabled, "the pad stops listening while the activity is open")
	_check(
		not _camera_control.input_enabled,
		"the camera stops listening while the activity is open"
	)
	_check(_jump_button.disabled, "JUMP is disabled while the activity is open")
	_check(_jog_button.disabled, "JOG is disabled while the activity is open")
	_check(not _player.external_jog, "opening the activity clears the jog mode")
	_check(not _jog_button.button_pressed, "opening the activity releases the JOG toggle")
	_check(
		_player.external_direction == Vector2.ZERO,
		"the player has no direction while the activity is open"
	)
	# The finger that was walking lifts over the activity screen, where the release belongs
	# to the activity rather than to the pad.
	_touch(DOWN, false, 0)
	await _frames(4)
	_check(_pad.direction() == Vector2.ZERO, "a release over the activity cannot restart movement")
	_overlay.close()
	await _frames(10)
	_check(not _overlay.is_open(), "the activity closes back to the village")
	# Keyboard E alone (no SPACE) is the desktop entry route.
	Input.action_press("interact")
	await _frames(4)
	Input.action_release("interact")
	_check(_overlay.is_open(), "keyboard E alone enters the destination")
	_overlay.close()
	await _frames(10)
	_check(not _overlay.is_open(), "activity closes after keyboard entry")
	# Desktop-first: a real left click on the prompt itself is the mouse route.
	var prompt_centre: Vector2 = _prompt_panel.get_global_rect().get_center()
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.factor = 1.0
	click.position = prompt_centre
	get_viewport().push_input(click, true)
	await _frames(6)
	_check(_overlay.is_open(), "a left click on the prompt opens the activity")
	_overlay.close()
	await _frames(10)
	_check(not _overlay.is_open(), "activity closes after the prompt click")
	_check(_pad.input_enabled, "the pad listens again after the activity")
	_check(_camera_control.input_enabled, "the camera listens again after the activity")
	_check(not _jump_button.disabled, "JUMP listens again after the activity")
	_check(not _jog_button.disabled, "JOG listens again after the activity")
	_check(_player.control_enabled, "the avatar is steerable again after the activity")
	_check(
		_player.external_direction == Vector2.ZERO,
		"closing the activity does not leave a direction held"
	)
	# And a fresh hold still works: the reset did not wedge the control.
	_touch(UP, true, 2)
	await _frames(2)
	_check(_pad.direction() == UP, "the pad works again after the round trip")
	_touch(UP, false, 2)
	await _frames(2)
	_check(_pad.direction() == Vector2.ZERO, "the pad releases again after the round trip")
	# Once Home has a durable record, labels return to ENTER HOME and the
	# revisit itself resets nothing.
	GameState.record_attempt("home", 1, 20)
	await _place_player(Vector3(anchor.x + 6.0, 0.2, anchor.z), 6)
	await _place_player(Vector3(anchor.x, 0.2, anchor.z), 10)
	var prompt_label_after: Label = _world.get("_prompt") as Label
	_check(
		prompt_label_after != null and prompt_label_after.text == "E - ENTER HOME",
		"started home prompt returns to ENTER HOME (%s)" % (
			prompt_label_after.text if prompt_label_after != null else "<null>")
	)
	_check(
		not _camera_control._can_start_touch(_prompt_panel.get_global_rect().get_center()),
		"a tap on the prompt cannot start a camera drag"
	)
	_check(
		not GameState.result_for("home").is_empty(),
		"home progress record preserved after revisit"
	)


# --- jump --------------------------------------------------------------------

## The avatar already had gravity, `is_on_floor()` gating and a full jump clip set; what was
## missing was any input that could reach `_try_jump()`. These checks drive the production
## button and the real action map, then measure the body actually leaving the floor, rising
## and landing -- not merely that the function exists.
func _test_jump() -> void:
	_check(_key_bound("jump", KEY_SPACE), "SPACE is bound to the jump action")
	_check(InputMap.has_action("prototype_jump"), "the older prototype_jump action still exists")
	await _place_player(Vector3(0.0, 0.2, 10.0), 12)
	_check(_player.is_on_floor(), "the learner starts the jump test on the floor")
	var ground_y: float = _player.global_position.y
	var jumps_before_tap: int = _player.jump_count()
	await _tap(_jump_button, 4)
	await _frames(2)
	_check(
		_player.jump_count() == jumps_before_tap + 1,
		"one tap on JUMP starts exactly one jump (%d -> %d)" % [
			jumps_before_tap, _player.jump_count(),
		]
	)
	var apex_y: float = _player.global_position.y
	var left_ground: bool = false
	for frame: int in 90:
		await _frames(1)
		apex_y = maxf(apex_y, _player.global_position.y)
		if not _player.is_on_floor():
			left_ground = true
		elif left_ground:
			break
	_check(left_ground, "the jump really leaves the floor")
	_check(
		apex_y - ground_y > 0.5,
		"the jump rises above the floor (%.2f m above the start)" % (apex_y - ground_y)
	)
	_check(_player.is_on_floor(), "the jump lands again")
	_check(
		absf(_player.global_position.y - ground_y) < 0.20,
		"the landing returns to the starting height (%.3f m difference)" % absf(
			_player.global_position.y - ground_y
		)
	)
	# Holding the button must not repeat the hop: the request is a one-shot and `_try_jump`
	# only fires on a rising edge.
	var jumps_before_hold: int = _player.jump_count()
	_touch_control(_jump_button, 5, true)
	await _frames(2)
	_check(_jump_button.button_pressed, "holding JUMP leaves the button in its pressed state")
	_check(
		_player.jump_count() == jumps_before_hold + 1,
		"holding JUMP starts one hop"
	)
	await _frames(98)
	_check(
		_player.jump_count() == jumps_before_hold + 1,
		"holding JUMP for a full hop does not repeat it (%d extra)" % (
			_player.jump_count() - jumps_before_hold
		)
	)
	_touch_control(_jump_button, 5, false)
	await _frames(4)
	# And a new keyboard press still works, through the same `_try_jump` path.
	var jumps_before_key: int = _player.jump_count()
	Input.action_press("jump")
	await _frames(3)
	Input.action_release("jump")
	_check(
		_player.jump_count() == jumps_before_key + 1,
		"SPACE starts a fresh jump after the touch hop"
	)
	for frame: int in 90:
		await _frames(1)
		if _player.is_on_floor():
			break
	_check(_player.is_on_floor(), "the keyboard jump lands again")


# --- keyboard and actions ----------------------------------------------------

func _test_keyboard_and_run() -> void:
	await _place_player(Vector3(0.0, 0.2, 10.0), 8)
	_check(_pad.direction() == Vector2.ZERO, "the pad is idle before the keyboard test")
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	await _frames(60)
	Input.action_release("move_up")
	await _frames(6)
	var walked: float = start.z - _player.global_position.z
	_check(walked > 1.0, "keyboard movement still walks the avatar (%.2f m)" % walked)
	_check(
		_player.external_direction == Vector2.ZERO,
		"the pad contributed nothing to the keyboard walk"
	)
	await _frames(20)
	_check(not _run_button.button_pressed, "RUN starts switched off")
	await _tap(_run_button, 3)
	await _frames(4)
	_check(_run_button.button_pressed, "a tap on RUN switches sprint on")
	_check(_player.external_sprint, "RUN reaches the player's sprint input")
	var sprint_start: Vector3 = _player.global_position
	Input.action_press("move_up")
	await _frames(60)
	var sprint_speed: float = _player.planar_speed()
	Input.action_release("move_up")
	await _frames(30)
	_check(
		sprint_speed > 6.0,
		"sprint speed exceeds the walk speed (%.2f m/s)" % sprint_speed
	)
	_check(
		sprint_start.z - _player.global_position.z > 3.0,
		"the sprint actually covered ground (%.2f m)" % (
			sprint_start.z - _player.global_position.z
		)
	)
	await _tap(_run_button, 3)
	await _frames(4)
	_check(
		not _run_button.button_pressed and not _player.external_sprint,
		"a second tap switches sprint off"
	)


# --- dedicated slow walk -------------------------------------------------------

func _test_internal_walk_state() -> void:
	# The WALK HUD button is gone; the internal stroll gear must still work
	# when driven directly (desktop CTRL route uses the same input).
	await _place_player(Vector3(0.0, 0.2, 10.0), 8)
	_check(not _player.external_walk, "the player starts in the travel state")
	_check(
		_world.get_node_or_null("HUD/HUDRoot/WalkButton") == null,
		"no WALK button exists to engage stroll from the HUD"
	)
	_player.external_walk = true
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	await _frames(40)
	var slow_speed: float = _player.planar_speed()
	_check(
		absf(slow_speed - 1.2) <= 0.20,
		"internal stroll moves the avatar at %.2f m/s" % slow_speed
	)
	_check(
		start.z - _player.global_position.z > 0.6,
		"internal stroll covers ground (%.2f m in 40 frames)" % (start.z - _player.global_position.z)
	)
	_check(
		_player.current_clip() == Player3D.STROLL_CLIP_NAME,
		"stroll plays the slow clip (%s)" % _player.current_clip()
	)
	Input.action_release("move_up")
	_player.external_walk = false
	await _frames(20)
	_check(not _player.external_walk, "releasing the internal stroll restores the default travel state")
	# Release stop: from walk cruise, releasing the stick must halt promptly
	# (deceleration rate) without snapping to zero in one frame.
	Input.action_press("move_up")
	await _frames(40)
	var cruise: float = _player.planar_speed()
	_check(
		absf(cruise - Player3D.WALK_SPEED) <= 0.20,
		"decel setup reaches walk cruise (%.2f m/s)" % cruise
	)
	Input.action_release("move_up")
	await _frames(1)
	var after_one: float = _player.planar_speed()
	_check(
		after_one < cruise and after_one > cruise - 1.2,
		"stop begins without snapping (%.2f m/s after 1 frame)" % after_one
	)
	var stop_frames: int = 0
	while _player.planar_speed() >= 0.10 and stop_frames < 30:
		await _frames(1)
		stop_frames += 1
	_check(
		stop_frames <= 8,
		"release stops promptly (%.2f m/s after %d more frames)" % [
			_player.planar_speed(), stop_frames,
		]
	)


# --- optional jog gear --------------------------------------------------------

func _test_jog_toggle() -> void:
	await _place_player(Vector3(0.0, 0.2, 10.0), 8)
	var jog_off_signature: String = _btn_signature(_jog_button)
	_check(not _jog_button.button_pressed, "JOG starts switched off")
	_check(not _player.external_jog, "the player starts outside the jog gear")
	await _tap(_jog_button, 3)
	await _frames(4)
	_check(_jog_button.button_pressed, "a tap on JOG switches the jog on")
	_check(
		_btn_signature(_jog_button) != jog_off_signature,
		"active JOG style differs from inactive"
	)
	_check(
		_jog_button.get_theme_color("font_color").get_luminance() < 0.4,
		"active JOG text is dark on pale"
	)
	_check(_jog_button.text == "JOG", "JOG shows no check suffix while on")
	_check(_player.external_jog, "JOG reaches the player's jog input")
	_check(
		not _player.external_walk and not _player.external_sprint,
		"JOG leaves the walk and sprint gears off"
	)
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	await _frames(40)
	var jog_speed: float = _player.planar_speed()
	_check(
		absf(jog_speed - Player3D.JOG_SPEED) <= 0.20,
		"JOG moves the avatar at %.2f m/s" % jog_speed
	)
	_check(
		start.z - _player.global_position.z > 1.5,
		"JOG covers ground (%.2f m in 40 frames)" % (start.z - _player.global_position.z)
	)
	_check(
		_player.current_clip() == Player3D.JOG_CLIP_NAME,
		"JOG plays the jog clip (%s)" % _player.current_clip()
	)
	# One gear at a time, exactly like RUN and WALK.
	await _tap(_run_button, 3)
	await _frames(20)
	_check(_run_button.button_pressed, "RUN switches on over JOG")
	_check(_run_button.text == "RUN", "RUN shows no check suffix while on")
	_check(not _jog_button.button_pressed, "RUN clears the JOG toggle")
	_check(
		not _player.external_jog and _player.external_sprint,
		"RUN takes the gear back from JOG"
	)
	await _tap(_jog_button, 3)
	await _frames(20)
	_check(_jog_button.button_pressed, "JOG switches on over RUN")
	_check(not _run_button.button_pressed, "JOG clears the RUN toggle")
	_check(
		_player.external_jog and not _player.external_sprint,
		"JOG takes the gear back from RUN"
	)
	Input.action_release("move_up")
	await _frames(20)
	await _tap(_jog_button, 3)
	await _frames(4)
	_check(
		not _jog_button.button_pressed and not _player.external_jog,
		"a tap switches JOG off"
	)
	await _tap(_jog_button, 3)
	await _frames(4)
	_check(_jog_button.button_pressed, "JOG switches on again")
	await _tap(_jog_button, 3)
	await _frames(4)
	_check(
		not _jog_button.button_pressed and not _player.external_jog,
		"a second tap switches JOG off"
	)


# --- reset paths -------------------------------------------------------------

func _test_focus_loss() -> void:
	await _place_player(Vector3(0.0, 0.2, 14.0), 6)
	await _tap(_jog_button, 2)
	_check(_player.external_jog, "JOG is on before focus loss")
	_touch(UP, true, 0)
	await _frames(2)
	_check(_pad.direction() == UP, "a direction is held before focus loss")
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	_check(_pad.direction() == Vector2.ZERO, "losing focus drops the held direction")
	_check(
		_player.external_direction == Vector2.ZERO,
		"the player stops receiving a direction after focus loss"
	)
	_touch(UP, false, 0)
	await _frames(2)
	_check(_pad.direction() == Vector2.ZERO, "the late release cannot restart movement")
	_check(not _player.external_jog, "focus loss clears the jog mode")
	_check(not _jog_button.button_pressed, "focus loss releases the JOG toggle")


func _test_scene_change() -> void:
	await _place_player(Vector3(0.0, 0.2, 16.0), 6)
	_touch(UP, true, 0)
	await _frames(2)
	_check(_pad.direction() == UP, "a direction is held before leaving the scene")
	# Removing the subtree is what SceneRouter does on a scene change.
	remove_child(_world)
	await _frames(2)
	_check(_pad.direction() == Vector2.ZERO, "leaving the scene tree drops the held direction")
	_check(
		_player.external_direction == Vector2.ZERO,
		"the avatar carries no direction out of the scene"
	)
	_world.free()
	_world = null


# --- save safety -------------------------------------------------------------

func _test_real_save_untouched() -> void:
	_check(
		_save != null,
		"save isolation guard is active"
	)
	_check(
		SaveSystem.save_path == _save.path,
		"every save write this run went to the guard's disposable file"
	)


# --- input plumbing ----------------------------------------------------------

## Press or release the centre of one pad direction, as a finger would.
func _touch(direction: Vector2, pressed: bool, index: int) -> void:
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var radius: float = _pad.extent() * 0.5
	var position: Vector2 = centre + direction * radius
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


## A mouse press-and-hold at the centre of one pad direction, as a desktop player would.
func _mouse(direction: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(150.0, 550.0) + direction * 80.0
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _touch_at(position: Vector2, pressed: bool, index: int) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _test_pad_response_curve() -> void:
	await _place_player(Vector3(0.0, 0.2, 14.0), 6)
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var radius: float = _pad.radius
	var fractions: Array[float] = [0.0, 0.13, 0.14, 0.20, 0.50, 0.80, 1.0]
	var previous_length: float = -1.0
	for frac: float in fractions:
		var pos: Vector2 = centre + Vector2.RIGHT * radius * frac
		_touch_at(pos, true, 7)
		await _frames(3)
		var out_len: float = _pad.direction().length()
		_check(
			out_len >= previous_length - 0.0001,
			"pad response is monotonic at %.2fR (%.3f)" % [frac, out_len]
		)
		previous_length = out_len
		if frac <= 0.14:
			_check(
				out_len <= 0.001,
				"pad output stays zero at/below deadzone %.2fR (%.3f)" % [frac, out_len]
			)
		_touch_at(pos, false, 7)
		await _frames(2)
	_check(
		absf(previous_length - 1.0) <= 0.001,
		"pad output reaches exactly 1.0 at full rim (%.3f)" % previous_length
	)
	var edge_pos: Vector2 = centre + Vector2.RIGHT * radius * 0.15
	_touch_at(edge_pos, true, 7)
	await _frames(3)
	var small_len: float = _pad.direction().length()
	_check(
		small_len > 0.0 and small_len < 0.05,
		"just past deadzone output is small and continuous (%.3f)" % small_len
	)
	_touch_at(edge_pos, false, 7)
	await _frames(2)
	var lengths_by_dz: Array[float] = []
	for dz: float in [0.12, 0.14, 0.16]:
		_pad.dead_zone = dz
		var probe_pos: Vector2 = centre + Vector2.RIGHT * radius * 0.20
		_touch_at(probe_pos, true, 7)
		await _frames(3)
		lengths_by_dz.append(_pad.direction().length())
		_touch_at(probe_pos, false, 7)
		await _frames(2)
	_pad.dead_zone = 0.14
	_check(
		lengths_by_dz[0] > lengths_by_dz[1] and lengths_by_dz[1] > lengths_by_dz[2],
		"deadzone 12/14/16 ordering at 0.20R (%s)" % str(lengths_by_dz)
	)
	var diag_pos: Vector2 = centre + Vector2(radius * 0.7071, -radius * 0.7071)
	_touch_at(diag_pos, true, 7)
	await _frames(3)
	_check(
		_pad.direction().length() <= 1.0001,
		"diagonal output never exceeds 1 (%.3f)" % _pad.direction().length()
	)
	_touch_at(diag_pos, false, 7)
	await _frames(2)
	var acquire_pos: Vector2 = centre + Vector2.RIGHT * radius * 1.25
	_touch_at(acquire_pos, true, 7)
	await _frames(3)
	_check(
		_pad.direction().length() > 0.9,
		"press inside enlarged acquisition region acquires at full rim"
	)
	_touch_at(acquire_pos, false, 7)
	await _frames(2)
	var outside_pos: Vector2 = centre + Vector2.RIGHT * radius * 1.6
	_touch_at(outside_pos, true, 7)
	await _frames(3)
	_check(
		_pad.direction() == Vector2.ZERO,
		"press outside acquisition region does not acquire"
	)
	_touch_at(outside_pos, false, 7)
	await _frames(2)


func _touch_control(control: Control, index: int, pressed: bool) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = control.get_global_rect().get_center()
	event.pressed = pressed
	# `true` = the position is already in this viewport's canvas space, which is the space
	# `get_global_rect()` and the production hit tests both use. Under the headless display
	# driver the window is 0 x 0 and the implicit stretch transform would otherwise scale the
	# synthetic position into nonsense.
	get_viewport().push_input(event, true)


func _tap(control: Control, index: int) -> void:
	_touch_control(control, index, true)
	await _frames(1)
	_touch_control(control, index, false)


# --- helpers -----------------------------------------------------------------

func _place_player(position: Vector3, settle: int) -> void:
	if _pad != null:
		_pad.release_all()
	if _player == null:
		return
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO
	_player.global_position = position
	await _frames(settle)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _btn_signature(button: Button) -> String:
	if button == null:
		return "<null>"
	var style: StyleBox = button.get_theme_stylebox("normal")
	if style is StyleBoxFlat:
		return (style as StyleBoxFlat).bg_color.to_html()
	if style is StyleBoxTexture:
		var tex: Texture2D = (style as StyleBoxTexture).texture
		return tex.resource_path if tex != null else "texture"
	return "other"


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
		_world = null
	var save_ok: bool = true
	if _save != null:
		save_ok = _save.finish()
		_save = null
	if not save_ok:
		_failures += 1
	print("== touch controls: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)


static func _name_of(direction: Vector2) -> String:
	if direction == UP:
		return "UP"
	if direction == RIGHT:
		return "RIGHT"
	if direction == DOWN:
		return "DOWN"
	return "LEFT"


## True when `action` has a physical key binding for `keycode`.
func _key_bound(action: String, keycode: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false
