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
##   * Desktop right-mouse drag orbits (and only while held, and never from a UI button), and
##     the mouse wheel zooms smoothly between hard minimum/maximum distances without turning.
##   * A two-finger pinch zooms without rotating, a finger on UI never joins the pinch, and
##     lifting one pinch finger hands single-finger look back to the survivor with no jump.
##   * RESET also restores the authored zoom distance.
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
const JOG_PATH: String = "HUD/HUDRoot/JogButton"
const PROMPT_PATH: String = "HUD/HUDRoot/InteractPrompt"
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
var _jog_button: Button
var _prompt_panel: PanelContainer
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
	await _test_decouple_jog_touch()
	await _test_decouple_run_direct()
	await _test_reset_behind()
	await _test_collision()
	await _test_mouse_orbit()
	await _test_wheel_zoom()
	await _test_pinch_zoom()
	await _test_reset_restores_zoom()
	await _test_indoor_school()
	await _test_indoor_occlusion()
	await _test_indoor_house()
	_test_house_panels_gone()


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
	_jog_button = _world.get_node_or_null(JOG_PATH) as Button
	_prompt_panel = _world.get_node_or_null(PROMPT_PATH) as PanelContainer
	_home_button = _world.get_node_or_null(HOME_PATH) as Button
	_check(_player != null, "the production Player exists")
	_check(_camera != null, "the production FollowCamera3D exists")
	_check(_pad != null, "the movement pad exists")
	_check(_look != null, "the right-thumb CameraLook control exists")
	_check(_reset_button != null, "the camera RESET button exists")
	_check(_run_button != null and _jog_button != null and _prompt_panel != null
			and _home_button != null,
		"the existing action buttons and interact prompt are still present")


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
		_prompt_panel.get_global_rect(),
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

func _vel_angle() -> float:
	var v: Vector3 = _player.velocity
	return atan2(v.x, v.z)


func _await_speed_near(target: float, tolerance: float, max_frames: int) -> bool:
	var settled: int = 0
	for frame: int in max_frames:
		await _frames(1)
		if absf(_player.planar_speed() - target) <= tolerance:
			settled += 1
			if settled >= 5:
				return true
		else:
			settled = 0
	return false


func _test_decouple_jog_touch() -> void:
	# Held joystick (index 80) + JOG: Phase 11B makes touch steering follow the
	# live camera basis, so orbiting with a second finger (index 81) must steer
	# the held command by exactly the orbit, while facing keeps following it.
	await _park(Vector3(0.0, 0.2, 26.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var look_start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	_touch(look_start, true, 81)
	_drag(look_start + Vector2(190.0, 0.0), Vector2(190.0, 0.0), 81)
	_touch(look_start + Vector2(190.0, 0.0), false, 81)
	await _frames(4)
	var yaw_at_begin: float = _camera.orbit_yaw
	await _tap_control(_jog_button, 82)
	var hold_pos: Vector2 = _pad.get_global_rect().get_center() + UP * _pad.extent() * 0.5
	_touch(hold_pos, true, 80)
	var plateau: bool = await _await_speed_near(Player3D.JOG_SPEED, 0.20, 150)
	_check(plateau, "jog plateau reached before camera drag (%.2f m/s)" % _player.planar_speed())
	_check(
		_player.current_clip() == Player3D.JOG_CLIP_NAME,
		"jog clip playing before drag (%s)" % _player.current_clip()
	)
	var base_pos: Vector3 = _player.global_position
	_touch(look_start, true, 81)
	_drag(look_start + Vector2(300.0, 0.0), Vector2(300.0, 0.0), 81)
	await _frames(45)
	_check(
		absf(angle_difference(_camera.orbit_yaw, yaw_at_begin)) > deg_to_rad(30.0),
		"camera really orbited while joystick held (%.1f degrees)" % rad_to_deg(
			angle_difference(_camera.orbit_yaw, yaw_at_begin))
	)
	var live_forward: Vector3 = -_camera.global_transform.basis.z
	live_forward.y = 0.0
	live_forward = live_forward.normalized()
	var held_dir: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(
		held_dir.dot(live_forward) >= 0.98,
		"held jog direction follows the camera orbit (dot %.3f)" % held_dir.dot(live_forward)
	)
	var travelled: Vector3 = _player.global_position - base_pos
	travelled.y = 0.0
	_check(
		travelled.length() > 1.0,
		"the learner keeps travelling during the orbit (%.2f m)" % travelled.length()
	)
	var facing: Vector3 = Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	_check(
		facing.dot(held_dir) >= 0.90,
		"facing follows the live-camera velocity (dot %.2f)" % facing.dot(held_dir)
	)
	_touch(look_start + Vector2(300.0, 0.0), false, 81)
	await _frames(30)
	var released_dir: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(
		released_dir.dot(live_forward) >= 0.98,
		"releasing the camera drag keeps the live-basis heading"
	)
	_check(_pad.is_held(UP), "joystick still held after camera release")
	_touch(hold_pos, false, 80)
	await _frames(45)
	_check(
		_player.planar_speed() < 0.10,
		"releasing the joystick stops movement (%.2f m/s)" % _player.planar_speed()
	)
	_check(_pad.direction() == Vector2.ZERO, "pad direction released")


func _test_decouple_run_direct() -> void:
	# Direct rig orbit (no digitizer arbitration) + RUN tapped mid-hold: the
	# live touch basis follows the orbit, and the RUN tap must not steer again.
	await _park(Vector3(0.0, 0.2, 26.0), PI)
	var hold_pos: Vector2 = _pad.get_global_rect().get_center() + UP * _pad.extent() * 0.5
	_touch(hold_pos, true, 80)
	var plateau: bool = await _await_speed_near(Player3D.WALK_SPEED, 0.20, 120)
	_check(plateau, "default travel plateau before direct orbit (%.2f m/s)" % _player.planar_speed())
	var yaw_before: float = _camera.orbit_yaw
	_camera.look_by_pixels(Vector2(300.0, 0.0))
	await _frames(45)
	_check(
		absf(angle_difference(_camera.orbit_yaw, yaw_before)) > deg_to_rad(30.0),
		"direct orbit really turned the camera (%.1f degrees)" % rad_to_deg(
			angle_difference(_camera.orbit_yaw, yaw_before))
	)
	var live_forward: Vector3 = -_camera.global_transform.basis.z
	live_forward.y = 0.0
	live_forward = live_forward.normalized()
	var held_dir: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(
		held_dir.dot(live_forward) >= 0.98,
		"held direction follows the direct camera orbit (dot %.3f)" % held_dir.dot(live_forward)
	)
	var angle_after_orbit: float = _vel_angle()
	await _tap_control(_run_button, 82)
	await _frames(45)
	_check(_player.planar_speed() > 6.0, "RUN engages mid-hold (%.2f m/s)" % _player.planar_speed())
	_check(
		absf(angle_difference(_vel_angle(), angle_after_orbit)) <= deg_to_rad(5.0),
		"RUN tap mid-hold does not steer (drift %.1f degrees)" % rad_to_deg(
			angle_difference(_vel_angle(), angle_after_orbit))
	)
	_touch(hold_pos, false, 80)
	await _frames(45)
	_check(_player.planar_speed() < 0.10, "release stops the run (%.2f m/s)" % _player.planar_speed())
	# Recapture: a NEW hold after orbiting aims along the NEW camera forward.
	var forward: Vector3 = -_camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var start: Vector3 = _player.global_position
	_touch(hold_pos, true, 80)
	await _await_speed_near(Player3D.WALK_SPEED, 0.35, 150)
	_touch(hold_pos, false, 80)
	await _frames(10)
	var travelled2: Vector3 = _player.global_position - start
	travelled2.y = 0.0
	_check(
		travelled2.dot(forward) > 0.8,
		"new hold recaptures the current camera yaw (dot=%.2f)" % travelled2.dot(forward)
	)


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


# --- desktop mouse orbit -----------------------------------------------------

func _test_mouse_orbit() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	var before_yaw: float = _camera.orbit_yaw
	var before_pitch: float = _camera.orbit_pitch

	_mouse_motion(Vector2(150.0, 0.0))
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, before_yaw),
		"mouse motion without the right button held does not turn the camera")

	_mouse_button(start, MOUSE_BUTTON_RIGHT, true)
	await _frames(1)
	_check(is_equal_approx(_camera.orbit_yaw, before_yaw),
		"pressing the right button alone does not turn the camera")
	_mouse_motion(Vector2(120.0, -35.0))
	await _frames(2)
	_check(absf(_camera.orbit_yaw - before_yaw) > deg_to_rad(10.0),
		"a right-mouse drag turns the orbit (%.1f degrees)" % (
			rad_to_deg(_camera.orbit_yaw - before_yaw)
		))
	_check(_camera.orbit_pitch < before_pitch,
		"an upward right-mouse drag lowers the pitch (%.1f -> %.1f)" % [
			rad_to_deg(before_pitch), rad_to_deg(_camera.orbit_pitch),
		])
	_mouse_button(start, MOUSE_BUTTON_RIGHT, false)
	await _frames(1)
	var released_yaw: float = _camera.orbit_yaw
	_mouse_motion(Vector2(150.0, 0.0))
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, released_yaw),
		"releasing the right button stops rotation")

	var run_center: Vector2 = _run_button.get_global_rect().get_center()
	before_yaw = _camera.orbit_yaw
	_mouse_button(run_center, MOUSE_BUTTON_RIGHT, true)
	_mouse_motion(Vector2(180.0, 0.0))
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, before_yaw),
		"a right-mouse drag starting on RUN does not turn the camera")
	_mouse_button(run_center, MOUSE_BUTTON_RIGHT, false)
	await _frames(1)


# --- wheel zoom ----------------------------------------------------------------

func _test_wheel_zoom() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var yaw0: float = _camera.orbit_yaw
	var d0: float = _arm_distance()
	_check(absf(d0 - DEFAULT_DISTANCE) <= 0.15,
		"zoom starts at the authored distance (%.2f m)" % d0)

	_wheel(false, 1)
	await _frames(2)
	var d1: float = _arm_distance()
	_check(d1 < d0 - 0.02 and d1 > d0 - 0.50,
		"one wheel-up notch eases the arm in, not instantly (%.2f m)" % d1)
	await _frames(50)
	var d2: float = _arm_distance()
	_check(d2 < d1 - 0.10 and absf(d2 - DEFAULT_DISTANCE * 0.90) <= 0.20,
		"wheel-up settles one notch closer (%.2f m)" % d2)
	_check(is_equal_approx(_camera.orbit_yaw, yaw0), "zooming does not turn the camera")

	_wheel(false, 30)
	await _frames(90)
	var d3: float = _arm_distance()
	_check(d3 >= _camera.min_zoom_distance - 0.15 and d3 <= _camera.min_zoom_distance + 0.35,
		"wheel-up stops at the minimum zoom distance (%.2f m)" % d3)

	_wheel(true, 40)
	await _frames(100)
	var d4: float = _arm_distance()
	_check(d4 <= _camera.max_zoom_distance + 0.05 and d4 >= _camera.max_zoom_distance - 0.80,
		"wheel-down stops at the maximum zoom distance (%.2f m)" % d4)
	_check(is_equal_approx(_camera.orbit_yaw, yaw0),
		"zooming to both limits never turned the camera")


# --- pinch zoom ------------------------------------------------------------------

func _test_pinch_zoom() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var pa: Vector2 = Vector2(canvas.x * 0.62, canvas.y * 0.45)
	var pb: Vector2 = Vector2(canvas.x * 0.86, canvas.y * 0.45)
	var yaw0: float = _camera.orbit_yaw
	var d0: float = _arm_distance()

	_touch(pa, true, 60)
	_touch(pb, true, 61)
	await _frames(1)
	_drag(pb + Vector2(170.0, 0.0), Vector2(170.0, 0.0), 61)
	await _frames(60)
	var d1: float = _arm_distance()
	_check(d1 < d0 - 1.0, "pinching outward zooms in (%.2f -> %.2f m)" % [d0, d1])
	_check(is_equal_approx(_camera.orbit_yaw, yaw0),
		"a pinch does not rotate the camera")

	_drag(pb + Vector2(30.0, 30.0), Vector2(-140.0, 30.0), 61)
	await _frames(70)
	var d2: float = _arm_distance()
	_check(d2 > d1 + 1.0, "pinching inward zooms back out (%.2f -> %.2f m)" % [d1, d2])
	_check(is_equal_approx(_camera.orbit_yaw, yaw0),
		"the inward pinch still does not rotate the camera")

	# Lifting one finger hands single-finger look to the survivor: the next drag turns
	# by roughly its own worth (120 px ~= 19 degrees), with no positional snap.
	_touch(pb, false, 61)
	await _frames(1)
	_drag(pa + Vector2(120.0, 0.0), Vector2(120.0, 0.0), 60)
	await _frames(2)
	var turned: float = rad_to_deg(absf(_camera.orbit_yaw - yaw0))
	_check(turned > 8.0 and turned < 35.0,
		"after pinch release the survivor finger looks with no jump (%.1f degrees)" % turned)
	_touch(pa, false, 60)
	await _frames(2)

	# A second finger on a UI button never joins the pinch: the look finger keeps
	# single-finger behaviour and the button finger adds no zoom.
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	yaw0 = _camera.orbit_yaw
	d0 = _arm_distance()
	var run_center: Vector2 = _run_button.get_global_rect().get_center()
	_touch(pa, true, 62)
	_touch(run_center, true, 63)
	_drag(run_center + Vector2(160.0, 0.0), Vector2(160.0, 0.0), 63)
	await _frames(2)
	_check(is_equal_approx(_camera.orbit_yaw, yaw0),
		"a drag from a finger resting on RUN does not turn the camera")
	_drag(pa + Vector2(90.0, 0.0), Vector2(90.0, 0.0), 62)
	await _frames(2)
	_check(_camera.orbit_yaw != yaw0,
		"the look finger still rotates while a second finger rests on RUN")
	_touch(pa, false, 62)
	_touch(run_center, false, 63)
	await _frames(2)
	_check(absf(_arm_distance() - d0) <= 0.35,
		"a UI finger never joined a pinch (distance %.2f -> %.2f m)" % [d0, _arm_distance()])


# --- reset restores zoom --------------------------------------------------------

func _test_reset_restores_zoom() -> void:
	await _park(Vector3(0.0, 0.2, 18.0), PI)
	_wheel(true, 8)
	await _frames(70)
	var zoomed: float = _arm_distance()
	_check(zoomed > DEFAULT_DISTANCE + 1.5,
		"wheel-down zoomed out before RESET (%.2f m)" % zoomed)
	_tap_control(_reset_button, 71)
	await _frames(45)
	_check(absf(_arm_distance() - DEFAULT_DISTANCE) <= 0.45,
		"RESET restores the authored zoom distance (%.2f m)" % _arm_distance())


# --- indoor mode + occlusion ---------------------------------------------------

func _a_building() -> Node3D:
	return _world.get_node_or_null("SchoolCampus/A_Building") as Node3D


func _school_local(local_point: Vector3) -> Vector3:
	return _a_building().global_transform * local_point


func _test_indoor_school() -> void:
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var look_start: Vector2 = Vector2(canvas.x * 0.78, canvas.y * 0.45)
	await _park(_school_local(Vector3(-7.0, 0.15, -2.0)), PI)
	await _frames(90)
	_check(_camera.indoor_blend() > 0.9,
		"entering a classroom blends the camera indoors (%.2f)" % _camera.indoor_blend())
	_check(_arm_distance() <= 5.3,
		"the indoor arm settles at classroom distance (%.2f m)" % _arm_distance())

	# Manual rotation indoors is retained: drag turns the view, and the indoor profile
	# does not swing it back afterward.
	_touch(look_start, true, 70)
	_drag(look_start + Vector2(120.0, 0.0), Vector2(120.0, 0.0), 70)
	_touch(look_start, false, 70)
	await _frames(60)
	var yaw_after_drag: float = _camera.orbit_yaw
	_check(absf(wrapf(yaw_after_drag, -PI, PI)) > deg_to_rad(8.0),
		"manual yaw indoors is retained after settling (%.1f degrees)" % rad_to_deg(yaw_after_drag))
	_check(_camera.indoor_blend() > 0.9, "still indoors after the manual drag")

	# Zooming out indoors stops at the indoor profile distance, not the outdoor max.
	_wheel(true, 10)
	await _frames(70)
	_check(_arm_distance() <= 5.0,
		"wheel zoom-out indoors is capped at the room distance (%.2f m)" % _arm_distance())

	# RESET indoors recentres at the indoor pitch, still capped.
	_tap_control(_reset_button, 71)
	await _frames(45)
	var pitch_deg: float = rad_to_deg(_camera.orbit_pitch)
	_check(pitch_deg >= 15.0 and pitch_deg <= 30.0,
		"RESET indoors restores the indoor pitch (%.1f degrees)" % pitch_deg)
	_check(_arm_distance() <= 5.3,
		"RESET indoors keeps the room distance (%.2f m)" % _arm_distance())

	# Classroom -> corridor never leaves the zone, so the profile cannot flicker.
	await _park(_school_local(Vector3(-7.0, 0.15, 3.70)), PI)
	await _frames(50)
	_check(_camera.indoor_blend() > 0.9,
		"the corridor stays indoors (no doorway flicker, %.2f)" % _camera.indoor_blend())

	# Leaving the building restores the authored outdoor framing smoothly.
	await _park(_school_local(Vector3(-7.0, 0.15, 10.0)), PI)
	await _frames(90)
	_check(_camera.indoor_blend() < 0.1,
		"leaving the building blends back outdoors (%.2f)" % _camera.indoor_blend())
	_check(_arm_distance() >= 6.2,
		"the authored outdoor distance is restored outside (%.2f m)" % _arm_distance())

	# The end stair bays are outside the building zone and keep the outdoor profile.
	var bay: Node3D = _a_building().get_node_or_null("Stair2_Staircase") as Node3D
	await _park(bay.global_transform * Vector3(12.0, 1.86, 0.70), PI)
	await _frames(60)
	_check(_camera.indoor_blend() < 0.25,
		"the staircase landing keeps the outdoor profile (%.2f)" % _camera.indoor_blend())


func _test_indoor_occlusion() -> void:
	# Upper classroom: above its ceiling is open roof void (no floor slab to stop the
	# arm), so at the indoor pitch maximum the lens genuinely rises through the
	# ceiling plane and the sight line crosses it. (On the ground floor the arm ray
	# legitimately stops the camera just under the slab — no fade needed there.)
	var ceiling: MeshInstance3D = _a_building().find_child(
		"A_0_F1_Ceiling", true, false
	) as MeshInstance3D
	_check(ceiling != null, "the upper classroom ceiling mesh exists")
	if ceiling == null:
		return
	var orig_mat: Material = ceiling.material_override
	_check(orig_mat != null, "the ceiling carries its authored material")
	_check(ceiling.is_in_group("camera_occluders"),
		"the ceiling is a registered camera occluder")

	await _park(_school_local(Vector3(-7.0, 3.75, -2.0)), PI)
	await _frames(80)
	_camera.orbit_yaw = -PI * 0.5
	_camera.look_by_pixels(Vector2(0.0, 6000.0))
	await _frames(50)
	var faded_mat: Material = ceiling.material_override
	_check(faded_mat != orig_mat
		and faded_mat is StandardMaterial3D
		and (faded_mat as StandardMaterial3D).albedo_color.a < 0.5,
		"the ceiling fades while it blocks the indoor camera")
	_check(_player.is_on_floor(),
		"the learner still stands on the floor while the ceiling is faded")

	# Stepping back outside restores the authored material instance exactly.
	await _park(_school_local(Vector3(-7.0, 0.15, 12.0)), PI)
	await _frames(110)
	_check(ceiling.material_override == orig_mat,
		"the ceiling material is restored exactly after leaving")


func _test_indoor_house() -> void:
	var cottage: Vector3 = _world.COTTAGE
	var slope: MeshInstance3D = _world.find_child(
		"RoofSouthSlope", true, false
	) as MeshInstance3D
	_check(slope != null, "the house south roof slope exists")
	if slope == null:
		return
	var orig_mat: Material = slope.material_override
	# The slope is registered as a camera occluder (its layer-2 body sits beside it).
	# With the indoor caps working, real sight lines rarely reach the slope itself —
	# the school ceiling test proves the shared fade machinery; here we pin the
	# house registration and the restore path.
	_check(slope.is_in_group("camera_occluders"),
		"the house roof slope is a registered camera occluder")
	_check(_world.find_child("RoofSouthSlope_OccluderBody", true, false) != null,
		"the house roof slope carries its occluder collider")

	await _park(cottage + Vector3(0.0, 0.30, 0.0), PI)
	await _frames(90)
	_check(_camera.indoor_blend() > 0.9,
		"entering the provincial house blends indoors (%.2f)" % _camera.indoor_blend())
	_check(_arm_distance() <= 3.9,
		"the small-house arm settles at house distance (%.2f m)" % _arm_distance())
	_check(slope.material_override == orig_mat,
		"the house roof material is restored once the camera is inside")

	await _park(cottage + Vector3(0.0, 0.30, 16.0), PI)
	await _frames(110)
	_check(_camera.indoor_blend() < 0.1,
		"leaving the house blends back outdoors (%.2f)" % _camera.indoor_blend())
	_check(slope.material_override == orig_mat,
		"the house roof material stays restored after leaving")


# --- house panel regressions -----------------------------------------------------

## The Filipino house once carried a jalousie mounted on its solid back wall (sill and
## jambs poking through the exterior), and the store's two shutter pieces were placed with
## store-relative z but no STORE.z offset, landing inside the house. The back-wall fault
## must stay gone (the rear jalousie now sits in a genuine segmented opening — exactly one
## frame on the back wall, centred on the house axis), and every kit shutter piece sits at
## the store site (world z ~ -52..-56), never inside the house footprint.
func _test_house_panels_gone() -> void:
	var cottage: Node3D = _world.find_child("Cottage", true, false) as Node3D
	_check(cottage != null, "the Filipino house exists for the panel regression")
	if cottage == null:
		return
	# Jalousie frames are counted structurally (a WindowGlass child): the second
	# frame's node name is auto-generated on the duplicate sibling name, so a name
	# pattern only ever finds the first one.
	var frames: Array[Node3D] = []
	var stack: Array[Node] = [cottage]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var node3d: Node3D = n as Node3D
		if node3d != null and node3d != cottage:
			for child: Node in node3d.get_children():
				if String(child.name).begins_with("WindowGlass"):
					frames.append(node3d)
					break
		for c: Node in n.get_children():
			stack.append(c)
	_check(frames.size() == 3,
		"two front jalousies plus the genuine rear jalousie (%d frames)" % frames.size())
	var front_frames: int = 0
	var rear_frames: int = 0
	for frame_node: Node3D in frames:
		if frame_node.global_position.z < 6.5:
			rear_frames += 1
			_check(is_equal_approx(frame_node.rotation.y, PI),
				"the rear jalousie faces the back yard (yaw PI)")
		else:
			front_frames += 1
	_check(front_frames == 2 and rear_frames == 1,
		"exactly two front frames and one rear frame (%d front, %d rear)" % [front_frames, rear_frames])
	var shutters: Array[Node] = _world.find_children("WindowShutters*", "MeshInstance3D", true, false)
	_check(not shutters.is_empty(), "the store shutter pieces exist at the store")
	var stray_shutter: bool = false
	for shutter_node: Node in shutters:
		var mesh: MeshInstance3D = shutter_node as MeshInstance3D
		var centre: Vector3 = mesh.global_transform * mesh.get_aabb().get_center()
		if centre.x > 4.0 and centre.x < 14.0 and centre.z > 0.0 and centre.z < 8.0:
			stray_shutter = true
	_check(not stray_shutter, "no kit shutter piece lands inside the house footprint")


# --- input plumbing ----------------------------------------------------------

func _park(position: Vector3, facing: float) -> void:
	if _pad != null:
		_pad.release_all()
	if _look != null:
		_look.release_all()
	if _player != null:
		_player.external_direction = Vector2.ZERO
		_player.external_sprint = false
		_player.external_jog = false
		_player.velocity = Vector3.ZERO
		_player.global_position = position
		_player.rotation.y = facing
	await _frames(4)
	if _camera != null:
		_camera.snap_to_target()
	await _frames(4)


func _mouse_button(position: Vector2, button_index: int, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = position
	event.button_index = button_index
	event.pressed = pressed
	event.factor = 1.0
	get_viewport().push_input(event, true)


func _mouse_motion(relative: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = relative
	get_viewport().push_input(event, true)


## `down` true scrolls out (wheel down), false scrolls in (wheel up), `notches` events.
func _wheel(down: bool, notches: int) -> void:
	var button: int = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	for _i: int in notches:
		_mouse_button(Vector2.ZERO, button, true)


func _arm_distance() -> float:
	var pivot: Vector3 = _player.global_position + Vector3(0.0, FollowCamera3D.LOOK_HEIGHT, 0.0)
	return _camera.global_position.distance_to(pivot)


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
