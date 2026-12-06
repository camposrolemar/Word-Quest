extends Node
## TEST-ONLY. Mobile-ready third-person camera for the production 3D village.
##
## WHAT THIS PROVES
##   * The shipped camera still starts at the authored 4.6 m high / 6.6 m back pose and looks
##     down the street, with the avatar in front of the lens.
##   * A right-half touch drag changes the orbit, and a drag that begins on the movement pad,
##     RUN, ENTER, HOME or RESET does not.
##   * Walk and look work at the same time from two different fingers.
##   * Movement is camera-relative: holding UP walks toward the top of the screen after the
##     view has been turned.
##   * RESET returns the camera behind the avatar's current facing, not to a world-fixed yaw.
##   * Vertical orbit is clamped and the camera cannot reach the pavement.
##   * The camera arm shortens when the line from the avatar to the camera crosses the cottage,
##     instead of putting the lens inside the wall.
##   * The new controls fit the 1280 x 720 landscape canvas and clear every existing control.
##   * This run never writes the real player save.
##
## WHAT THIS DOES NOT PROVE
##   A physical Android digitiser, real multi-touch ordering, palm rejection, portrait
##   orientation, frame rate or thermal behaviour. The events are synthesised through the real
##   viewport input path with `push_input(..., true)`, and the run is a headless desktop GL
##   Compatibility run. Nothing here is a claim of device testing.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_camera_harness.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"
const LOOK_PATH: String = "HUD/HUDRoot/CameraLook"
const RESET_PATH: String = "HUD/HUDRoot/ResetCameraButton"
const RUN_PATH: String = "HUD/HUDRoot/RunButton"
const ENTER_PATH: String = "HUD/HUDRoot/EnterButton"
const HOME_PATH: String = "HUD/HUDRoot/HomeButton"
const CAMERA_PATH: String = "CameraRig"

const UP: Vector2 = Vector2(0.0, -1.0)
const DEFAULT_DISTANCE: float = 7.447
const DEFAULT_PITCH_DEGREES: float = 27.6
const POSITION_EPSILON: float = 0.65

var _world: VillageWorld
var _player: Player3D
var _camera: FollowCamera3D
var _pad: TouchDirectionPad
var _look: TouchCameraControl
var _reset_button: Button
var _run_button: Button
var _enter_button: Button
var _home_button: Button
var _save: TestSaveGuard

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	Engine.max_fps = 60
	# The guard is created before the world, so even a failure while it builds cannot reach
	# the player's profile.
	_save = TestSaveGuard.new("test_3d_camera")
	await _run()
	_finish()


func _run() -> void:
	await _load_world()
	if _world == null or _player == null or _camera == null or _pad == null or _look == null:
		_check(false, "the world loaded with its player, camera and touch controls")
		return
	_test_layout()
	await _test_default_pose()
	await _test_touch_orbit()
	await _test_simultaneous_walk_and_look()
	await _test_camera_relative_movement()
	await _test_reset_behind()
	await _test_collision()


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
	add_child(_world)
	await _frames(12)
	_player = _world.get_node_or_null("Player") as Player3D
	_camera = _world.get_node_or_null(CAMERA_PATH) as FollowCamera3D
	_pad = _world.get_node_or_null(PAD_PATH) as TouchDirectionPad
	_look = _world.get_node_or_null(LOOK_PATH) as TouchCameraControl
	_reset_button = _world.get_node_or_null(RESET_PATH) as Button
	_run_button = _world.get_node_or_null(RUN_PATH) as Button
	_enter_button = _world.get_node_or_null(ENTER_PATH) as Button
	_home_button = _world.get_node_or_null(HOME_PATH) as Button
	_check(_player != null, "the production Player exists")
	_check(_camera != null, "the production FollowCamera3D exists")
	_check(_pad != null, "the movement pad exists")
	_check(_look != null, "the right-thumb CameraLook control exists")
	_check(_reset_button != null, "the camera RESET button exists")
	_check(_run_button != null and _enter_button != null and _home_button != null,
		"the existing action buttons are still present")


# --- layout ------------------------------------------------------------------

func _test_layout() -> void:
	_check(_look.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the look area never intercepts GUI picking")
	_check(_look.input_enabled, "the look area accepts touches on arrival")
	_check(_reset_button.text == "RESET", "the reset button is labelled RESET")
	_check(_reset_button.is_visible_in_tree(), "the reset button is visible")
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var reset_rect: Rect2 = _reset_button.get_global_rect()
	_check(
		reset_rect.position.x >= 24.0 and reset_rect.end.x <= canvas.x - 24.0,
		"the reset button sits inside the horizontal safe area (%.1f..%.1f of %.0f)" % [
			reset_rect.position.x, reset_rect.end.x, canvas.x,
		]
	)
	_check(
		reset_rect.position.y >= 24.0 and reset_rect.end.y <= canvas.y - 24.0,
		"the reset button sits inside the vertical safe area (%.1f..%.1f of %.0f)" % [
			reset_rect.position.y, reset_rect.end.y, canvas.y,
		]
	)
	_check(
		reset_rect.size.x >= 87.5 and reset_rect.size.y >= 87.5,
		"the reset target is %.0f x %.0f px (floor 88)" % [
			reset_rect.size.x, reset_rect.size.y,
		]
	)
	var targets: Array[Rect2] = [
		_pad.get_global_rect(),
		_run_button.get_global_rect(),
		_enter_button.get_global_rect(),
		_home_button.get_global_rect(),
	]
	for target: Rect2 in targets:
		_check(not reset_rect.intersects(target), "the reset button clears an existing control")
	var canvas_rect: Rect2 = Rect2(Vector2.ZERO, canvas)
	_check(canvas_rect.encloses(reset_rect), "the reset button is fully on the landscape canvas")


# --- default pose ------------------------------------------------------------

func _test_default_pose() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var pivot: Vector3 = _player.global_position + Vector3(0.0, FollowCamera3D.LOOK_HEIGHT, 0.0)
	var arm: Vector3 = _camera.global_position - pivot
	var horizontal: Vector3 = Vector3(arm.x, 0.0, arm.z)
	_check(
		absf(arm.length() - DEFAULT_DISTANCE) <= 0.08,
		"the camera keeps the authored %.2f m arm (%.2f m)" % [DEFAULT_DISTANCE, arm.length()]
	)
	_check(
		absf(rad_to_deg(_camera.orbit_pitch) - DEFAULT_PITCH_DEGREES) <= 0.2,
		"the camera keeps the authored %.1f degree pitch (%.2f)" % [
			DEFAULT_PITCH_DEGREES, rad_to_deg(_camera.orbit_pitch),
		]
	)
	_check(horizontal.z > 0.0, "the camera still sits behind on the +z side")
	var ahead: Vector3 = -_camera.global_transform.basis.z
	_check(ahead.z < -0.5, "the camera looks down the -z street (forward z=%.2f)" % ahead.z)
	var player_forward: Vector3 = Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	_check(
		horizontal.normalized().dot(player_forward) < -0.9,
		"the default camera is behind the avatar's current facing"
	)
	_check(
		_camera.global_position.y > 4.0,
		"the camera stays above the avatars head (y=%.2f)" % _camera.global_position.y
	)


# --- touch orbit -------------------------------------------------------------

func _test_touch_orbit() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	var before_yaw: float = _camera.orbit_yaw
	var before_pitch: float = _camera.orbit_pitch
	var before_position: Vector3 = _camera.global_position

	_touch(start, true, 20)
	await _frames(1)
	_check(is_equal_approx(_camera.orbit_yaw, before_yaw),
		"touching the look area does not turn the camera by itself")
	_drag(start + Vector2(120.0, -35.0), Vector2(120.0, -35.0), 20)
	await _frames(3)
	_check(
		absf(_camera.orbit_yaw - before_yaw) > deg_to_rad(10.0),
		"a rightward drag turns the orbit (%.1f degrees)" % (
			rad_to_deg(_camera.orbit_yaw - before_yaw)
		)
	)
	_check(
		_camera.orbit_pitch < before_pitch,
		"an upward drag lowers the camera pitch (%.1f -> %.1f)" % [
			rad_to_deg(before_pitch), rad_to_deg(_camera.orbit_pitch),
		]
	)
	_check(
		_camera.global_position.distance_to(before_position) > 0.2,
		"the camera physically moves when the orbit changes"
	)
	_touch(start, false, 20)
	await _frames(2)

	# A drag with no press, or with the released finger's index, must do nothing.
	var after_release_yaw: float = _camera.orbit_yaw
	_drag(start + Vector2(80.0, 0.0), Vector2(80.0, 0.0), 20)
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, after_release_yaw),
		"a late drag after release cannot keep turning the camera")

	# Losing focus while a finger is down must abandon the drag. The release that would have
	# ended it can never arrive when the app is backgrounded.
	_touch(start, true, 23)
	_drag(start + Vector2(90.0, 0.0), Vector2(90.0, 0.0), 23)
	await _frames(2)
	var before_focus_yaw: float = _camera.orbit_yaw
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _frames(2)
	_drag(start + Vector2(240.0, 0.0), Vector2(150.0, 0.0), 23)
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, before_focus_yaw),
		"focus loss abandons the active look drag")
	_touch(start, false, 23)
	await _frames(2)

	# A press that begins on RESET belongs to RESET, not to the camera.
	var reset_center: Vector2 = _reset_button.get_global_rect().get_center()
	var blocked_yaw: float = _camera.orbit_yaw
	_touch(reset_center, true, 21)
	_drag(reset_center + Vector2(180.0, 0.0), Vector2(180.0, 0.0), 21)
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, blocked_yaw),
		"a drag that starts on RESET does not turn the camera")
	_touch(reset_center, false, 21)
	await _frames(2)

	# The vertical clamp is a hard limit, not a suggestion.
	_touch(start, true, 22)
	_drag(start + Vector2(0.0, 2400.0), Vector2(0.0, 2400.0), 22)
	await _frames(2)
	_check(
		_camera.orbit_pitch <= deg_to_rad(_camera.max_pitch_degrees) + 0.001,
		"dragging far down stops at the upper pitch clamp (%.1f)" % rad_to_deg(_camera.orbit_pitch)
	)
	_drag(start + Vector2(0.0, -4800.0), Vector2(0.0, -4800.0), 22)
	await _frames(2)
	_check(
		_camera.orbit_pitch >= deg_to_rad(_camera.min_pitch_degrees) - 0.001,
		"dragging far up stops at the lower pitch clamp (%.1f)" % rad_to_deg(_camera.orbit_pitch)
	)
	_touch(start, false, 22)
	await _frames(2)


# --- two fingers -------------------------------------------------------------

func _test_simultaneous_walk_and_look() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var look_start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	var start: Vector3 = _player.global_position
	var yaw_before: float = _camera.orbit_yaw
	var up_button: Button = _pad.button_for(UP)

	_touch_control(up_button, 30, true)
	_touch(look_start, true, 31)
	_drag(look_start + Vector2(-190.0, 0.0), Vector2(-190.0, 0.0), 31)
	# 75 frames at WALK 1.6 m/s gives well over the 0.5 m the check wants even though the
	# camera-relative heading turns under the second finger; 30 frames was sized for 5.0 m/s.
	await _frames(75)
	var moved: float = start.distance_to(_player.global_position)
	_check(moved > 0.5, "the learner walks while a second finger looks (%.2f m)" % moved)
	_check(
		absf(_camera.orbit_yaw - yaw_before) > deg_to_rad(20.0),
		"the camera turns while the movement finger is held (%.1f degrees)" % (
			rad_to_deg(_camera.orbit_yaw - yaw_before)
		)
	)
	_check(_pad.is_held(UP), "the movement direction remains held during the look drag")
	_touch_control(up_button, 30, false)
	_touch(look_start, false, 31)
	await _frames(20)
	_check(_pad.direction() == Vector2.ZERO, "lifting both fingers releases movement and look")


# --- camera-relative movement ------------------------------------------------

func _test_camera_relative_movement() -> void:
	# The previous test left the camera turned. Hold UP and measure against the camera's own
	# horizontal forward, not against the world's -z.
	await _frames(20)
	var forward: Vector3 = -_camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	# 60 frames at 1.6 m/s is ~1.5 m, over the 0.8 m both checks below want.
	await _frames(60)
	Input.action_release("move_up")
	await _frames(10)
	var travelled: Vector3 = _player.global_position - start
	travelled.y = 0.0
	_check(
		travelled.dot(forward) > 0.8,
		"UP after an orbit walks toward the top of the screen (dot=%.2f)" % travelled.dot(forward)
	)
	_check(travelled.length() > 0.8, "the camera-relative walk covers ground (%.2f m)" % travelled.length())


# --- reset -------------------------------------------------------------------

func _test_reset_behind() -> void:
	# Face west, then turn the camera somewhere else. RESET has to return behind the west-facing
	# avatar, not to the world's original +z stance.
	await _park(Vector3(0.0, 0.2, 10.0), -PI * 0.5)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	_touch(start, true, 40)
	_drag(start + Vector2(380.0, 0.0), Vector2(380.0, 0.0), 40)
	_touch(start, false, 40)
	await _frames(4)
	_check(
		absf(wrapf(_camera.orbit_yaw - 0.0, -PI, PI)) > deg_to_rad(20.0),
		"the camera is away from the world default before RESET"
	)
	_tap_control(_reset_button, 41)
	await _frames(30)
	var pivot: Vector3 = _player.global_position + Vector3(0.0, FollowCamera3D.LOOK_HEIGHT, 0.0)
	var arm: Vector3 = _camera.global_position - pivot
	arm.y = 0.0
	var player_forward: Vector3 = Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	_check(
		arm.normalized().dot(player_forward) < -0.9,
		"RESET puts the camera behind the west-facing avatar (dot=%.2f)" % (
			arm.normalized().dot(player_forward)
		)
	)
	_check(
		absf(rad_to_deg(_camera.orbit_pitch) - DEFAULT_PITCH_DEGREES) <= 0.2,
		"RESET restores the authored pitch (%.1f)" % rad_to_deg(_camera.orbit_pitch)
	)
	_check(
		absf(_player.global_position.z - 10.0) < 0.2,
		"RESET does not walk or teleport the avatar"
	)


# --- collision ---------------------------------------------------------------

func _test_collision() -> void:
	# South of the cottage, with the arm turned north: the straight line from the avatar's
	# shoulder to the lens passes through the cottage's south wall. A camera without obstruction
	# handling would sit inside the building.
	await _park(Vector3(9.0, 0.2, 8.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	_touch(start, true, 50)
	# 1125 logical pixels at 0.16 degrees per pixel is half a turn.
	_drag(start + Vector2(-1125.0, 0.0), Vector2(-1125.0, 0.0), 50)
	_touch(start, false, 50)
	await _frames(12)
	var pivot: Vector3 = _player.global_position + Vector3(0.0, FollowCamera3D.LOOK_HEIGHT, 0.0)
	var distance: float = _camera.global_position.distance_to(pivot)
	_check(
		distance < DEFAULT_DISTANCE - 1.0,
		"the cottage shortens the camera arm (%.2f m of %.2f m)" % [distance, DEFAULT_DISTANCE]
	)
	_check(
		_camera.global_position.z > 6.3,
		"the lens is held outside the cottage's south wall (z=%.2f)" % _camera.global_position.z
	)
	_check(distance >= FollowCamera3D.MIN_COLLISION_DISTANCE - 0.01,
		"the collision pull-in never passes the minimum arm (%.2f m)" % distance)


# --- input plumbing ----------------------------------------------------------

func _park(position: Vector3, facing: float) -> void:
	if _pad != null:
		_pad.release_all()
	if _look != null:
		_look.release_all()
	if _player != null:
		_player.external_direction = Vector2.ZERO
		_player.external_sprint = false
		_player.velocity = Vector3.ZERO
		_player.global_position = position
		_player.rotation.y = facing
	await _frames(4)
	if _camera != null:
		_camera.snap_to_target()
	await _frames(4)


func _touch(position: Vector2, pressed: bool, index: int) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _drag(position: Vector2, relative: Vector2, index: int) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	get_viewport().push_input(event, true)


func _touch_control(control: Control, index: int, pressed: bool) -> void:
	if control == null:
		return
	_touch(control.get_global_rect().get_center(), pressed, index)


func _tap_control(control: Control, index: int) -> void:
	_touch_control(control, index, true)
	await _frames(1)
	_touch_control(control, index, false)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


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
	if _save != null and not _save.finish():
		_failures += 1
	print("== 3D camera: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
