extends Node
## TEST-ONLY. Joystick magnitude must not throttle movement (MOBA-style direction pad).
##
## Reproduces and pins the complaint "half a swipe walks/runs slowly": in the production
## VillageWorld, with the production TouchDirectionPad driven through the real viewport
## touch path, steady-state planar speed is measured at several radial displacements in
## each gear. Expected: at/below the 14% deadzone = no movement; anywhere beyond it the
## commanded speed is the selected mode speed (WALK 2.0 / JOG 3.5 / RUN 10.0) within
## +/-20% (steady-state sample after the acceleration ramp, so ramp time is excluded).
## Also pins: diagonal has no speed advantage, direction changes while held, the
## camera-yaw latch while held, release stop, animation gear at partial displacement,
## and keyboard-only movement unchanged.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##       res://scenes/ui/test_joystick_magnitude_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/joystick_magnitude/local

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"

const UP: Vector2 = Vector2(0.0, -1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const DOWN: Vector2 = Vector2(0.0, 1.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const DIAG: Vector2 = Vector2(0.7071, -0.7071)

const LANE_SOUTH: Vector3 = Vector3(0.0, 0.2, 20.0)
const MODE_SPEEDS: Dictionary = {"walk": 2.0, "jog": 3.5, "run": 10.0}
const SPEED_TOLERANCE: float = 0.20
const HOLD_FRAMES: int = 110
const SAMPLE_FRAMES: int = 30

var _world: VillageWorld
var _player: Player3D
var _pad: TouchDirectionPad
var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_joystick_magnitude")
	print("== joystick magnitude: production 3D village ==")
	await _run()
	_finish()


func _run() -> void:
	await _load_world()
	if _world == null or _player == null or _pad == null:
		_check(false, "the world loaded with its player and pad")
		return
	await _test_speed_matrix()
	await _test_deadzone_and_centre()
	await _test_directions()
	await _test_diagonal()
	await _test_direction_change_and_latch()
	await _test_release_stop()
	await _test_keyboard_unchanged()


# --- scene --------------------------------------------------------------------

func _load_world() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		return
	_world = packed.instantiate() as VillageWorld
	_check(_world != null, "the scene root is a VillageWorld")
	if _world == null:
		return
	add_child(_world)
	await _frames(10)
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "the production Player exists")
	_pad = _world.get_node_or_null(PAD_PATH) as TouchDirectionPad
	_check(_pad != null, "the HUD carries the TouchDirectionPad")


# --- speed matrix ---------------------------------------------------------------

func _set_mode(mode: String) -> void:
	_player.external_sprint = mode == "run"
	_player.external_jog = mode == "jog"
	_player.external_walk = false


func _test_speed_matrix() -> void:
	var walk_fracs: Array[float] = [0.15, 0.25, 0.50, 0.75, 1.00]
	for frac: float in walk_fracs:
		var result: Dictionary = await _measure(LANE_SOUTH, DOWN, frac, "walk")
		_expect_speed("WALK DOWN at %.0f%% displacement" % (frac * 100.0),
			float(result["avg"]), 2.0)
	var gear_fracs: Array[float] = [0.25, 0.50, 1.00]
	for frac: float in gear_fracs:
		var jog: Dictionary = await _measure(LANE_SOUTH, DOWN, frac, "jog")
		_expect_speed("JOG DOWN at %.0f%% displacement" % (frac * 100.0),
			float(jog["avg"]), 3.5)
		var run: Dictionary = await _measure(LANE_SOUTH, DOWN, frac, "run")
		_expect_speed("RUN DOWN at %.0f%% displacement" % (frac * 100.0),
			float(run["avg"]), 10.0)
	# Animation gear follows the commanded speed, not the thumb position.
	var walk_half: Dictionary = await _measure(LANE_SOUTH, DOWN, 0.50, "walk")
	_check(_clip_in(str(walk_half["clip"]), "WALK_CLIPS"),
		"WALK at 50%% plays the walk clip (got %s)" % str(walk_half["clip"]))
	_check(not _clip_in(str(walk_half["clip"]), "RUN_CLIPS"),
		"WALK at 50%% never plays the run clip")
	var run_half: Dictionary = await _measure(LANE_SOUTH, DOWN, 0.50, "run")
	_check(_clip_in(str(run_half["clip"]), "RUN_CLIPS"),
		"RUN at 50%% plays the run clip, not a reduced gear (got %s)" % str(run_half["clip"]))


func _test_deadzone_and_centre() -> void:
	var below: Dictionary = await _measure(LANE_SOUTH, DOWN, 0.10, "walk")
	_expect_speed("below deadzone (10%)", float(below["avg"]), 0.0)
	var centre: Dictionary = await _measure(LANE_SOUTH, DOWN, 0.0, "walk")
	_expect_speed("centred pad", float(centre["avg"]), 0.0)


func _test_directions() -> void:
	var cases: Array = [
		[Vector3(-6.0, 0.2, 14.0), RIGHT, Vector3(1.0, 0.0, 0.0), "RIGHT"],
		[Vector3(6.0, 0.2, 14.0), LEFT, Vector3(-1.0, 0.0, 0.0), "LEFT"],
		[Vector3(0.0, 0.2, 20.0), UP, Vector3(0.0, 0.0, -1.0), "UP"],
	]
	for entry: Array in cases:
		# Behind-camera stance (north-facing avatar, default south camera): this
		# test isolates magnitude, so keep it out of the front-camera mirror zone.
		_player.rotation.y = PI
		var result: Dictionary = await _measure(
			entry[0] as Vector3, entry[1] as Vector2, 0.50, "walk", 80)
		_expect_speed("WALK %s at 50%%" % str(entry[3]), float(result["avg"]), 2.0)
		var vel_dir: Vector3 = result["vel_dir"] as Vector3
		_check(vel_dir.dot(entry[2] as Vector3) > 0.98,
			"WALK %s faces its commanded direction (dot %.2f)" % [
				str(entry[3]), vel_dir.dot(entry[2] as Vector3)])


func _test_diagonal() -> void:
	var result: Dictionary = await _measure(LANE_SOUTH, DIAG, 0.50, "walk", 80)
	_expect_speed("WALK diagonal at 50%% (no diagonal advantage)", float(result["avg"]), 2.0)
	var vel_dir: Vector3 = result["vel_dir"] as Vector3
	_check(vel_dir.dot(Vector3(0.7071, 0.0, -0.7071)) > 0.98,
		"diagonal velocity points diagonally (dot %.2f)" % vel_dir.dot(Vector3(0.7071, 0.0, -0.7071)))


func _test_direction_change_and_latch() -> void:
	# Hold RIGHT at 50%, then drag the same finger to UP: direction must swing promptly.
	_set_mode("walk")
	await _place_player(Vector3(-6.0, 0.2, 14.0), 10)
	var centre: Vector2 = _pad.get_global_rect().get_center()
	_touch_at(centre + RIGHT * _pad.radius * 0.5, true, 0)
	await _physics_frames(80)
	var before: Vector3 = _player.velocity
	_check(before.length() > 0.5, "held RIGHT is moving before the drag")
	_capture_viewport("partial_50") # rendered runs only; headless dummy image skipped
	_touch_at(centre + RIGHT * _pad.radius * 0.5, false, 0)
	await _physics_frames(10)
	_touch_at(centre + RIGHT * _pad.radius, true, 0)
	await _physics_frames(80)
	_capture_viewport("full_100")
	_touch_at(centre + RIGHT * _pad.radius, false, 0)
	await _physics_frames(15)
	# Re-acquire the 50% hold for the drag/latch sequence below.
	_touch_at(centre + RIGHT * _pad.radius * 0.5, true, 0)
	await _physics_frames(80)
	before = _player.velocity
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 0
	drag.position = centre + UP * _pad.radius * 0.5
	get_viewport().push_input(drag, true)
	await _physics_frames(80)
	var after: Vector3 = _player.velocity
	_check(Vector2(after.x, after.z).dot(Vector2(0.0, -1.0)) > 0.9 * after.length(),
		"dragging the held thumb UP turns the movement promptly (vel %s)" % str(after))
	_expect_speed("speed after held direction change", _player.planar_speed(), 2.0)
	_touch_at(centre + UP * _pad.radius * 0.5, false, 0)
	await _physics_frames(15)

	# Live camera basis (Phase 11B): touch steering follows the active camera
	# every tick, so orbiting while held must steer the command by the orbit.
	_set_mode("walk")
	await _place_player(LANE_SOUTH, 10)
	_touch_at(centre + UP * _pad.radius * 0.5, true, 0)
	await _physics_frames(80)
	var latched_dir: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	var rig: Node = _world.get("_camera_rig")
	if rig != null and rig.has_method("look_by_pixels"):
		rig.call("look_by_pixels", Vector2(260.0, 0.0))
	await _physics_frames(40)
	var still: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	var cam: Camera3D = _world.get_viewport().get_camera_3d()
	var live_fwd: Vector3 = Vector3.ZERO
	if cam != null:
		live_fwd = -cam.global_transform.basis.z
		live_fwd.y = 0.0
		live_fwd = live_fwd.normalized()
	_check(cam != null and still.dot(live_fwd) > 0.98,
		"camera orbit while held steers the touch command (dot %.2f)" % still.dot(live_fwd))
	_check(still.dot(latched_dir) < 0.95,
		"the orbit actually changed the held direction (dot %.2f)" % still.dot(latched_dir))
	_touch_at(centre + UP * _pad.radius * 0.5, false, 0)
	await _physics_frames(15)


func _test_release_stop() -> void:
	var result: Dictionary = await _measure(LANE_SOUTH, DOWN, 0.50, "run")
	_check(float(result["avg"]) > 5.0, "RUN at 50%% was actually moving (%.1f m/s)" % float(result["avg"]))
	await _physics_frames(45)
	_check(_player.planar_speed() < 0.05,
		"release stops promptly (%.3f m/s after 45 physics frames)" % _player.planar_speed())


func _test_keyboard_unchanged() -> void:
	_set_mode("walk")
	await _place_player(LANE_SOUTH, 10)
	Input.action_press("move_down")
	var total: float = 0.0
	var count: int = 0
	for i: int in HOLD_FRAMES:
		await get_tree().physics_frame
		if i >= HOLD_FRAMES - SAMPLE_FRAMES:
			total += _player.planar_speed()
			count += 1
	Input.action_release("move_down")
	_expect_speed("keyboard-only WALK (desktop unchanged)", total / float(maxi(count, 1)), 2.0)
	await _physics_frames(15)


# --- measurement ------------------------------------------------------------------

func _measure(origin: Vector3, screen_dir: Vector2, frac: float, mode: String, hold: int = HOLD_FRAMES) -> Dictionary:
	_set_mode(mode)
	await _place_player(origin, 10)
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + screen_dir * _pad.radius * frac
	_touch_at(pos, true, 0)
	var total: float = 0.0
	var count: int = 0
	var vel: Vector3 = Vector3.ZERO
	var clip_during_hold: String = ""
	for i: int in hold:
		await get_tree().physics_frame
		if i >= hold - SAMPLE_FRAMES:
			total += _player.planar_speed()
			count += 1
			vel = _player.velocity
			clip_during_hold = _short_clip()
	_touch_at(pos, false, 0)
	await _physics_frames(15)
	var vel_dir: Vector3 = Vector3(vel.x, 0.0, vel.z)
	if vel_dir.length() > 0.05:
		vel_dir = vel_dir.normalized()
	else:
		vel_dir = Vector3.ZERO
	return {
		"avg": total / float(maxi(count, 1)),
		"clip": clip_during_hold,
		"vel_dir": vel_dir,
	}


func _expect_speed(label: String, avg: float, expected: float) -> void:
	if expected <= 0.0:
		_check(avg < 0.05, "%s: %.3f m/s (expect ~0)" % [label, avg])
		return
	var within: bool = absf(avg - expected) <= SPEED_TOLERANCE * expected
	_check(within, "%s: %.2f m/s (expect %.1f +/-20%%)" % [label, avg, expected])


func _short_clip() -> String:
	var clip: String = str(_player.get("_current_clip"))
	var sep: int = clip.rfind("|")
	return clip if sep < 0 else clip.substr(sep + 1)


func _clip_in(clip: String, constant_name: String) -> bool:
	var constants: Dictionary = _player.get_script().get_script_constant_map()
	var names: Array = constants.get(constant_name, []) as Array
	for entry: Variant in names:
		if str(entry) == clip:
			return true
	return false


# --- helpers (mirroring test_3d_touch_controls) ------------------------------------

func _touch_at(position: Vector2, pressed: bool, index: int) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _place_player(position: Vector3, settle: int) -> void:
	if _pad != null:
		_pad.release_all()
	if _player == null:
		return
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO
	_player.global_position = position
	await _frames(settle)


## Rendered (windowed) evidence only: saves the live frame next to the isolated save so a
## reviewer can see knob position vs character motion. Headless runs skip (dummy image).
func _capture_viewport(label: String) -> void:
	if DisplayServer.get_name() == "headless" or _save == null:
		return
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		return
	var dir: String = _save.path.get_base_dir()
	image.save_png("%s/%s.png" % [dir, label])
	print("   capture saved: %s/%s.png" % [dir, label])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _physics_frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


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
	print("== joystick magnitude: %d check(s), %d failure(s) ==" % [_checks, _failures])
	if _failures == 0 and save_ok:
		print("RESULT: PASS - joystick displacement no longer throttles WALK/JOG/RUN speed.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - joystick magnitude still throttles movement (or a regression above).")
	get_tree().quit(1)
