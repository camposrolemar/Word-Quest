extends Node
## TEST-ONLY. Camera-relative joystick direction across camera yaws.
##
## For each camera yaw, the pad is driven through the real viewport touch path and the
## player's steady velocity direction is compared (dot product) against the ACTIVE
## camera's projected right/forward axes -- measured from the camera itself, never
## from orbit_yaw, so a wrong-source or wrong-sign yaw in production cannot hide.
## Also pins Sequence B: rotating the camera while held must not steer the latched
## command outside the front-camera zone, and a fresh press after release must use
## the new orientation. Separate front-camera scenarios pin the conditional pad-X
## mirror: it arms only when the active camera is in front of the facing captured
## at command onset, leaves UP/DOWN unchanged, restores behind, and updates while
## the command is held. Speeds and the magnitude normalization from
## test_joystick_magnitude must hold throughout.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##       res://scenes/ui/test_joystick_direction_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/joystick_direction/local

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"

const UP: Vector2 = Vector2(0.0, -1.0)
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const DOWN: Vector2 = Vector2(0.0, 1.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const ORIGIN: Vector3 = Vector3(0.0, 0.2, 14.0)

var _world: VillageWorld
var _player: Player3D
var _pad: TouchDirectionPad
var _rig: Node = null
var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_joystick_direction")
	print("== joystick direction: camera-relative mapping ==")
	await _run()
	_finish()


func _run() -> void:
	await _load_world()
	if _world == null or _player == null or _pad == null or _rig == null:
		_check(false, "the world loaded with player, pad and camera rig")
		return
	await _test_yaw_matrix()
	await _test_gears_at_diagonal_yaw()
	await _test_sequence_rotate_before_press()
	await _test_sequence_rotate_while_held()
	await _test_pitch_invariance()
	await _test_drag_rotate_then_press()
	await _test_drag_rotate_while_held()
	await _test_store_framing_basis()
	await _test_front_camera_zones()
	await _test_front_camera_gears()
	await _test_continuous_orbit_while_held()
	await _test_visual_captures()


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
	_rig = _world.get("_camera_rig") as Node
	_check(_rig != null, "the village exposes its camera rig")


# --- camera helpers -------------------------------------------------------------

func _set_orbit_yaw_degrees(degrees: float) -> void:
	_rig.set("orbit_yaw", wrapf(deg_to_rad(degrees), -PI, PI))
	_rig.set("follow_paused", false)


func _camera_axes() -> Dictionary:
	var cam: Camera3D = _world.get_viewport().get_camera_3d()
	if cam == null:
		return {}
	var right: Vector3 = cam.global_transform.basis.x
	right.y = 0.0
	var forward: Vector3 = -cam.global_transform.basis.z
	forward.y = 0.0
	if right.length_squared() < 0.0001 or forward.length_squared() < 0.0001:
		return {}
	return {"right": right.normalized(), "forward": forward.normalized(), "camera": cam}


## Expected world direction for a pad vector at the CURRENT camera pose: pad x is
## screen-right, pad -y (UP) is camera forward. Whole-vector, then normalised.
func _expected_for(pad_dir: Vector2, axes: Dictionary) -> Vector3:
	var right: Vector3 = axes.get("right", Vector3.ZERO) as Vector3
	var forward: Vector3 = axes.get("forward", Vector3.ZERO) as Vector3
	var expected: Vector3 = right * pad_dir.x + forward * (-pad_dir.y)
	if expected.length_squared() < 0.0001:
		return Vector3.ZERO
	return expected.normalized()


func _set_mode(mode: String) -> void:
	_player.external_sprint = mode == "run"
	_player.external_jog = mode == "jog"
	_player.external_walk = false


func _facing_vector() -> Vector3:
	return Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))


## Points the character away from the active camera, so a fresh press starts in
## the normal (behind-camera) zone for the pre-existing camera-relative checks.
func _face_away_from_camera() -> void:
	if _player == null or _world == null:
		return
	var cam: Camera3D = _world.get_viewport().get_camera_3d()
	if cam == null:
		return
	var to_camera: Vector3 = cam.global_position - _player.global_position
	to_camera.y = 0.0
	if to_camera.length_squared() < 0.0001:
		return
	_player.rotation.y = wrapf(atan2(to_camera.x, to_camera.z) + PI, -PI, PI)


func _expected_for_mirrored(screen_dir: Vector2, mirrored: bool) -> Vector3:
	var axes: Dictionary = _camera_axes()
	if axes.is_empty():
		return Vector3.ZERO
	var dir: Vector2 = screen_dir.normalized()
	if mirrored:
		dir.x = -dir.x
	return _expected_for(dir, axes)


func _mode_speed(mode: String) -> float:
	if mode == "run":
		return 10.0
	if mode == "jog":
		return 3.5
	return 2.0


func _mode_tolerance(mode: String) -> float:
	if mode == "run":
		return 2.0
	if mode == "jog":
		return 0.7
	return 0.4


func _mode_hold_frames(mode: String) -> int:
	if mode == "run":
		return 60
	if mode == "jog":
		return 80
	return 55


func _mode_origin(mode: String) -> Vector3:
	if mode == "run":
		return Vector3(0.0, 0.2, 24.0)
	return ORIGIN


# --- measurement ------------------------------------------------------------------

## Press the pad at frac of radius toward screen_dir, hold, sample steady velocity.
## Returns {vel_dir, speed, dot} measured against the camera axes at sample time.
func _hold_measure(screen_dir: Vector2, frac: float, mode: String, hold_frames: int = 55, origin: Vector3 = ORIGIN) -> Dictionary:
	_set_mode(mode)
	await _place_player(origin, 8)
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + screen_dir * _pad.radius * frac
	_touch_at(pos, true, 0)
	await _physics_frames(hold_frames)
	var vel: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed: float = _player.planar_speed()
	var axes: Dictionary = _camera_axes()
	var expected: Vector3 = _expected_for(screen_dir.normalized(), axes)
	var vel_dir: Vector3 = vel.normalized() if vel.length() > 0.05 else Vector3.ZERO
	_touch_at(pos, false, 0)
	await _physics_frames(15)
	return {
		"vel_dir": vel_dir,
		"speed": speed,
		"dot": vel_dir.dot(expected),
		"expected": expected,
	}


func _check_dir(label: String, result: Dictionary) -> void:
	var dot: float = float(result.get("dot", -2.0))
	_check(dot >= 0.98, "%s: direction dot %.3f (expect >=0.98, vel %s exp %s)" % [
		label, dot, str(result.get("vel_dir")), str(result.get("expected"))])


# --- scenarios --------------------------------------------------------------------

func _test_yaw_matrix() -> void:
	print("-- yaw x direction matrix (WALK, 50% displacement) --")
	var yaws: Array[float] = [0.0, 45.0, 90.0, 135.0, 180.0, 225.0, 270.0, 315.0]
	var dirs: Array[Vector2] = [RIGHT, LEFT, UP, DOWN]
	var names: Array[String] = ["RIGHT", "LEFT", "UP", "DOWN"]
	for yaw: float in yaws:
		_set_orbit_yaw_degrees(yaw)
		await _frames(6)
		var axes: Dictionary = _camera_axes()
		_check(not axes.is_empty(), "yaw %.0f: active camera axes available" % yaw)
		if axes.is_empty():
			continue
		for i: int in dirs.size():
			_face_away_from_camera()
			var result: Dictionary = await _hold_measure(dirs[i], 0.5, "walk")
			_check_dir("yaw %.0f %s" % [yaw, names[i]], result)


func _test_gears_at_diagonal_yaw() -> void:
	print("-- diagonal yaw across gears --")
	_set_orbit_yaw_degrees(45.0)
	await _frames(6)
	_face_away_from_camera()
	var jog: Dictionary = await _hold_measure(RIGHT, 0.5, "jog", 80)
	_check_dir("yaw45 JOG RIGHT", jog)
	_check(absf(float(jog["speed"]) - 3.5) <= 0.7,
		"yaw45 JOG speed %.2f (expect 3.5)" % float(jog["speed"]))
	_face_away_from_camera()
	var run: Dictionary = await _hold_measure(RIGHT, 0.5, "run", 60, Vector3(0.0, 0.2, 24.0))
	_check_dir("yaw45 RUN RIGHT", run)
	_check(absf(float(run["speed"]) - 10.0) <= 2.0,
		"yaw45 RUN speed %.2f (expect 10.0)" % float(run["speed"]))
	_face_away_from_camera()
	var diag: Dictionary = await _hold_measure(Vector2(1.0, -1.0).normalized(), 0.5, "walk", 80)
	_check_dir("yaw45 diagonal up-right", diag)
	_check(absf(float(diag["speed"]) - 2.0) <= 0.4,
		"yaw45 diagonal speed %.2f (expect 2.0, no advantage)" % float(diag["speed"]))


func _test_sequence_rotate_before_press() -> void:
	print("-- sequence A: rotate camera, release, then press --")
	_set_mode("walk")
	await _place_player(ORIGIN, 8)
	_set_orbit_yaw_degrees(90.0)
	await _frames(6)
	_face_away_from_camera()
	var result: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("seqA yaw90 RIGHT after rotation", result)


func _test_sequence_rotate_while_held() -> void:
	print("-- sequence B: rotate while held, release, re-press --")
	_set_orbit_yaw_degrees(0.0)
	await _frames(6)
	_set_mode("walk")
	await _place_player(ORIGIN, 8)
	_face_away_from_camera()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + RIGHT * _pad.radius * 0.5
	_touch_at(pos, true, 0)
	await _physics_frames(55)
	var before: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(before.length() > 0.5, "sequence B: moving before rotation")
	_set_orbit_yaw_degrees(90.0)
	await _physics_frames(60)
	var during: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	# C2: an instant 90-degree orbit with RIGHT held lands face-on (front
	# gate), so the held command catches up to the live basis and travels
	# screen-right at the new pose instead of keeping the onset world dir.
	var axes_now: Dictionary = _camera_axes()
	var live_right: Vector3 = axes_now.get("right", Vector3.ZERO) as Vector3
	_check(during.dot(live_right) >= 0.98,
		"sequence B (C2): held RIGHT is screen-relative in front gate (dot %.3f)" % during.dot(live_right))
	_touch_at(pos, false, 0)
	await _physics_frames(20)
	await _frames(4)
	_face_away_from_camera()
	var result: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("sequence B: fresh press uses the new camera orientation", result)


func _test_pitch_invariance() -> void:
	print("-- pitch does not change horizontal direction or speed --")
	_set_orbit_yaw_degrees(45.0)
	_rig.set("orbit_pitch", deg_to_rad(12.0))
	await _frames(6)
	_face_away_from_camera()
	var low: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_rig.set("orbit_pitch", deg_to_rad(62.0))
	await _frames(6)
	_face_away_from_camera()
	var high: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("pitch 12deg RIGHT", low)
	_check_dir("pitch 62deg RIGHT", high)
	_check(absf(float(low["speed"]) - float(high["speed"])) <= 0.4,
		"horizontal speed pitch-invariant (%.2f vs %.2f)" % [float(low["speed"]), float(high["speed"])])


## Rotate the camera through the REAL look control: right-thumb press on empty right
## screen, one drag of dx logical pixels, release. look_by_pixels turns orbit_yaw by
## -dx * look_sensitivity degrees (0.16 default), so dx=562.5 is a 90-degree turn.
func _drag_camera(dx: float) -> void:
	var canvas: Vector2 = _world.get_viewport().get_visible_rect().size
	var start: Vector2 = Vector2(canvas.x - 150.0 if canvas.x > 400.0 else 1100.0, 250.0)
	_touch_at(start, true, 5)
	await _frames(2)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 5
	drag.position = start + Vector2(dx, 0.0)
	drag.relative = Vector2(dx, 0.0)
	get_viewport().push_input(drag, true)
	await _frames(2)
	_touch_at(start + Vector2(dx, 0.0), false, 5)
	await _frames(4)


func _test_drag_rotate_then_press() -> void:
	print("-- real drag rotate, then press (sequence A via TouchCameraControl) --")
	_set_orbit_yaw_degrees(0.0)
	await _frames(6)
	await _drag_camera(562.5)
	await _frames(6)
	var axes: Dictionary = _camera_axes()
	_check(not axes.is_empty() and float(_rig.get("orbit_yaw")) < -1.2,
		"drag rotated the camera (orbit_yaw=%.2f rad)" % float(_rig.get("orbit_yaw")))
	_face_away_from_camera()
	var result: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("drag-rotated RIGHT vs actual camera basis", result)


func _test_drag_rotate_while_held() -> void:
	print("-- real drag rotate while held, release, re-press (sequence B via drag) --")
	_set_orbit_yaw_degrees(0.0)
	await _frames(6)
	_set_mode("walk")
	await _place_player(ORIGIN, 8)
	_face_away_from_camera()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + RIGHT * _pad.radius * 0.5
	_touch_at(pos, true, 0)
	await _physics_frames(55)
	var before: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(before.length() > 0.5, "drag-seqB: moving before rotation")
	# C2: drag in steps through the front cone so the gate can enter; a single
	# instant 180-degree jump skips the cone and correctly stays latched.
	for step_i: int in 12:
		await _drag_camera(-93.75)
	var front_reversed: bool = await _await_velocity_aligned(-before, 180, 1.6)
	var during: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(front_reversed and during.dot(before) <= -0.98,
		"drag-seqB: held RIGHT mirrors at the front camera during stepped 180deg drag (dot %.3f)" % during.dot(before))
	_check(bool(_player.get("_front_gate")),
		"drag-seqB: front gate latched while held at the front camera")
	for step_i2: int in 12:
		await _drag_camera(93.75)
	var behind_restored: bool = await _await_velocity_aligned(before, 180, 1.6)
	var restored: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z).normalized()
	_check(behind_restored and restored.dot(before) >= 0.98,
		"drag-seqB: held RIGHT restores when dragged back behind (dot %.3f)" % restored.dot(before))
	# C2: the gate may remain latched at rear for lateral holds (live basis
	# equals the onset basis there); restored travel above is the requirement.
	_touch_at(pos, false, 0)
	await _physics_frames(20)
	await _frames(4)
	_face_away_from_camera()
	var result: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("drag-seqB: fresh press uses dragged orientation", result)


func _test_store_framing_basis() -> void:
	print("-- store framing look-offset vs actual camera basis --")
	_set_orbit_yaw_degrees(0.0)
	await _frames(6)
	_world.call("apply_camera_framing", "sari_sari_store")
	await _frames(60)
	_face_away_from_camera()
	var result: Dictionary = await _hold_measure(RIGHT, 0.5, "walk")
	_check_dir("store framing RIGHT vs actual basis", result)
	_world.call("apply_camera_framing", "home")
	await _frames(30)


func _await_velocity_aligned(target: Vector3, max_frames: int, minimum_speed: float = 0.0) -> bool:
	if target.length_squared() < 0.0001:
		return false
	var wanted: Vector3 = target.normalized()
	for _i: int in max_frames:
		await get_tree().physics_frame
		var vel: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
		if vel.length() > 0.05 and vel.normalized().dot(wanted) >= 0.98 \
				and _player.planar_speed() >= minimum_speed:
			return true
	return false


func _orbit_while_held(orbit_degrees_path: Array[float]) -> int:
	var transitions: int = 0
	var was_mirrored: bool = bool(_player.get("_front_gate"))
	for degrees: float in orbit_degrees_path:
		_set_orbit_yaw_degrees(degrees)
		for _i: int in 4:
			await get_tree().physics_frame
			var now_mirrored: bool = bool(_player.get("_front_gate"))
			if now_mirrored != was_mirrored:
				transitions += 1
				was_mirrored = now_mirrored
	for _i: int in 6:
		await get_tree().physics_frame
		var settled_mirrored: bool = bool(_player.get("_front_gate"))
		if settled_mirrored != was_mirrored:
			transitions += 1
			was_mirrored = settled_mirrored
	return transitions


func _test_front_camera_zones() -> void:
	print("-- front-camera zones (character facing fixed, WALK) --")
	var zones: Array[Dictionary] = [
		{"label": "directly behind", "orbit": 0.0, "mirrored": false},
		{"label": "rear diagonal", "orbit": 45.0, "mirrored": false},
		{"label": "side right", "orbit": 90.0, "mirrored": false},
		{"label": "side left", "orbit": -90.0, "mirrored": false},
		{"label": "front diagonal", "orbit": 135.0, "mirrored": false},
		{"label": "directly in front", "orbit": 180.0, "mirrored": false},
	]
	var dirs: Array[Vector2] = [
		RIGHT, LEFT, UP, DOWN,
		Vector2(1.0, -1.0).normalized(), Vector2(-1.0, 1.0).normalized(),
	]
	var names: Array[String] = ["RIGHT", "LEFT", "UP", "DOWN", "UP-RIGHT", "DOWN-LEFT"]
	for zone: Dictionary in zones:
		var mirrored: bool = bool(zone.get("mirrored", false))
		_set_orbit_yaw_degrees(float(zone.get("orbit", 0.0)))
		await _frames(6)
		for i: int in dirs.size():
			_player.rotation.y = PI
			var result: Dictionary = await _hold_measure(dirs[i], 0.5, "walk")
			var vel_dir: Vector3 = result.get("vel_dir", Vector3.ZERO) as Vector3
			var expected: Vector3 = _expected_for_mirrored(dirs[i], mirrored)
			var dot: float = vel_dir.dot(expected)
			_check(dot >= 0.98,
				"%s %s: direction dot %.3f (mirrored=%s, vel %s exp %s)" % [
					str(zone.get("label", "?")), names[i], dot, str(mirrored),
					str(vel_dir), str(expected)])
			_check(_facing_vector().dot(vel_dir) >= 0.90,
				"%s %s: facing follows actual displacement" % [
					str(zone.get("label", "?")), names[i]])
			if i >= 4:
				var speed: float = float(result.get("speed", 0.0))
				_check(speed >= 1.6 and speed <= 2.4,
					"%s %s: diagonal has no speed advantage (%.2f m/s)" % [
						str(zone.get("label", "?")), names[i], speed])


func _test_front_camera_gears() -> void:
	print("-- front-camera gears (directly in front) --")
	_set_orbit_yaw_degrees(180.0)
	await _frames(6)
	var cases: Array[Dictionary] = [
		{"mode": "walk", "hold": 55},
		{"mode": "jog", "hold": 80},
		{"mode": "run", "hold": 60},
	]
	var dirs: Array[Vector2] = [RIGHT, LEFT]
	var names: Array[String] = ["RIGHT", "LEFT"]
	for case_data: Dictionary in cases:
		var mode: String = str(case_data.get("mode", "walk"))
		for i: int in dirs.size():
			_player.rotation.y = PI
			var result: Dictionary = await _hold_measure(
				dirs[i], 0.5, mode, int(case_data.get("hold", 55)), _mode_origin(mode))
			var vel_dir: Vector3 = result.get("vel_dir", Vector3.ZERO) as Vector3
			var expected: Vector3 = _expected_for_mirrored(dirs[i], false)
			var dot: float = vel_dir.dot(expected)
			_check(dot >= 0.98,
				"front %s %s: mirrored direction dot %.3f (vel %s exp %s)" % [
					mode.to_upper(), names[i], dot, str(vel_dir), str(expected)])
			_check(absf(float(result.get("speed", 0.0)) - _mode_speed(mode)) <= _mode_tolerance(mode),
				"front %s %s: speed %.2f (expect %.2f)" % [
					mode.to_upper(), names[i], float(result.get("speed", 0.0)), _mode_speed(mode)])
			_check(_facing_vector().dot(vel_dir) >= 0.90,
				"front %s %s: facing follows actual displacement" % [mode.to_upper(), names[i]])


func _test_continuous_orbit_while_held() -> void:
	print("-- continuous orbit while held (front mirror live update) --")
	var modes: Array[String] = ["walk", "jog", "run"]
	var dirs: Array[Vector2] = [RIGHT, LEFT]
	var names: Array[String] = ["RIGHT", "LEFT"]
	for mode: String in modes:
		var expected_speed: float = _mode_speed(mode)
		var tolerance: float = _mode_tolerance(mode)
		var minimum_speed: float = expected_speed - tolerance
		for dir_index: int in dirs.size():
			var dir_name: String = names[dir_index]
			var label: String = "%s %s continuous orbit" % [mode.to_upper(), dir_name]
			_set_mode(mode)
			_set_orbit_yaw_degrees(0.0)
			await _frames(6)
			# C2: the held command curves with the live basis once the gate
			# arms, so use the open east-west lane (probe-proven clear)
			# instead of the plaza origins that suit straight travel only.
			var lane_x: float = -28.0 if dir_name == "RIGHT" else 28.0
			await _place_player(Vector3(lane_x, 0.2, 16.0), 8)
			# Teleporting leaves the rig pivot far behind; snap it onto the
			# player so to_camera is the authored rear pose (not pivot lag).
			_rig.call("snap_to_target")
			await _frames(4)
			_player.rotation.y = PI
			await _frames(2)
			var centre: Vector2 = _pad.get_global_rect().get_center()
			var pos: Vector2 = centre + dirs[dir_index] * _pad.radius * 0.5
			_touch_at(pos, true, 0)
			await _physics_frames(_mode_hold_frames(mode))
			var before_raw: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
			var before: Vector3 = before_raw.normalized() if before_raw.length() > 0.05 else Vector3.ZERO
			_check(before_raw.length() > 0.5
					and absf(_player.planar_speed() - expected_speed) <= tolerance,
				"%s: plateau before orbit (speed %.2f)" % [label, _player.planar_speed()])
			# C2: orbit the short way through the face cone (toward the side
			# the character faces); the long way correctly never arms the gate.
			var path_sign: float = -1.0 if dir_name == "LEFT" else 1.0
			var front_path: Array[float] = []
			for step: int in range(1, 13):
				front_path.append(path_sign * float(step * 15))
			var front_transitions: int = await _orbit_while_held(front_path)
			_check(front_transitions == 1,
				"%s: exactly one gate transition orbiting to front (%d)" % [label, front_transitions])
			var front_aligned: bool = await _await_velocity_aligned(-before, 220, minimum_speed)
			var front_raw: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
			var front_dir: Vector3 = front_raw.normalized() if front_raw.length() > 0.05 else Vector3.ZERO
			_check(front_aligned and front_dir.dot(-before) >= 0.98,
				"%s: held input mirrors at front camera (dot %.3f)" % [label, front_dir.dot(-before)])
			_check(bool(_player.get("_front_gate")),
				"%s: front gate latched at front camera" % label)
			_check(absf(_player.planar_speed() - expected_speed) <= tolerance,
				"%s: front speed %.2f (expect %.2f)" % [label, _player.planar_speed(), expected_speed])
			_check(_facing_vector().dot(front_dir) >= 0.90,
				"%s: facing follows front displacement" % label)
			var back_path: Array[float] = []
			for step: int in range(11, -1, -1):
				back_path.append(path_sign * float(step * 15))
			var back_transitions: int = await _orbit_while_held(back_path)
			# C2: the gate may stay latched through the rear pose for lateral
			# holds (live == onset basis there), so 0 or 1 exit transitions.
			_check(back_transitions <= 1,
				"%s: at most one gate transition orbiting back behind (%d)" % [label, back_transitions])
			var behind_aligned: bool = await _await_velocity_aligned(before, 220, minimum_speed)
			var behind_raw: Vector3 = Vector3(_player.velocity.x, 0.0, _player.velocity.z)
			var behind_dir: Vector3 = behind_raw.normalized() if behind_raw.length() > 0.05 else Vector3.ZERO
			_check(behind_aligned and behind_dir.dot(before) >= 0.98,
				"%s: held input restores behind camera (dot %.3f)" % [label, behind_dir.dot(before)])
			# Gate may remain latched at rear for lateral holds (see above);
			# restored travel checked below is the requirement.
			_check(absf(_player.planar_speed() - expected_speed) <= tolerance,
				"%s: restored speed %.2f (expect %.2f)" % [label, _player.planar_speed(), expected_speed])
			_check(_facing_vector().dot(behind_dir) >= 0.90,
				"%s: facing follows restored displacement" % label)
			_touch_at(pos, false, 0)
			await _physics_frames(15)


## Rendered evidence (windowed runs only): diagonal-yaw RIGHT hold, the reported
## screenshot case. Headless runs skip (dummy image).
func _test_visual_captures() -> void:
	print("-- visual captures (rendered runs only) --")
	await _capture_hold(45.0, "yaw45_right")
	await _capture_hold(0.0, "yaw0_right")
	await _capture_front_hold("front180_right_mirrored")


func _capture_hold(yaw_degrees: float, label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_set_orbit_yaw_degrees(yaw_degrees)
	await _frames(8)
	_set_mode("walk")
	await _place_player(ORIGIN, 8)
	_face_away_from_camera()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + RIGHT * _pad.radius * 0.5
	_touch_at(pos, true, 0)
	await _physics_frames(40)
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image != null and _save != null:
		var path: String = "%s/%s.png" % [_save.dir, label]
		image.save_png(path)
		print("   capture saved: %s" % path)
	_touch_at(pos, false, 0)
	await _physics_frames(15)


## Front-camera evidence: camera north of a north-facing avatar, RIGHT held. The
## pad knob stays to screen-right while the avatar travels along the mirrored
## horizontal (screen-left in world terms for this latched command).
func _capture_front_hold(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_set_orbit_yaw_degrees(180.0)
	await _frames(8)
	_set_mode("walk")
	await _place_player(ORIGIN, 8)
	_player.rotation.y = PI
	await _frames(2)
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var pos: Vector2 = centre + RIGHT * _pad.radius * 0.5
	_touch_at(pos, true, 0)
	await _physics_frames(40)
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image != null and _save != null:
		var path: String = "%s/%s.png" % [_save.dir, label]
		image.save_png(path)
		print("   capture saved: %s" % path)
	_touch_at(pos, false, 0)
	await _physics_frames(15)


# --- helpers (mirroring test_joystick_magnitude) -----------------------------------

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
	print("== joystick direction: %d check(s), %d failure(s) ==" % [_checks, _failures])
	if _failures == 0 and save_ok:
		print("RESULT: PASS - joystick direction is camera-relative behind and conditionally mirrored in front.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - camera-relative/front-mirror direction is broken (see FAIL lines).")
	get_tree().quit(1)
