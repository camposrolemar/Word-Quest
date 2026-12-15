extends Node
## DIAGNOSTIC PROBE (not registered in run_tests.gd). Reproduces the user's exact
## continuous two-finger sequence in the real production VillageWorld:
##   WALK/JOG/RUN first (joystick index 0 HELD) -> keep moving -> orbit camera
##   with a SECOND finger (index 1) while index 0 stays down -> at the front
##   pose slide the SAME held joystick RIGHT<->LEFT -> orbit back while held.
## Neither finger is released and the character is never reset between phases
## of a run. Setup (placement/spawn facing, gear toggles, camera snap behind)
## happens only BEFORE a run's first press, replicating a fresh launch.
##prev test_joystick_direction resets rotation between phases, sets orbit_yaw
## directly, and never swaps direction while held at the front; this probe
## does none of those things.
##
## Run (one combo):
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##       res://scenes/ui/test_continuous_two_finger_probe_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/two_finger_probe/local \
##          --probe-only=walk_right
## Run all: omit --probe-only (6 runs: WALK/JOG/RUN x RIGHT/LEFT first).
## LIMITATION: touches are synthesized InputEventScreenTouch/Drag dispatched
## through the real viewport input path into the real AnalogJoystick and
## TouchCameraControl `_input` handlers. No physical Android multitouch.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"
const JOY_INDEX: int = 0
const CAM_INDEX: int = 1
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const UP: Vector2 = Vector2(0.0, -1.0)
const DOWN: Vector2 = Vector2(0.0, 1.0)

var _world: VillageWorld
var _player: Player3D
var _pad: AnalogJoystick
var _rig: Node = null
var _camctrl: Node = null
var _save: TestSaveGuard = null
var _checks: int = 0
var _failures: int = 0
var _sampling: bool = false
var _tick: int = 0
var _trace: Array = []
var _trace_file: FileAccess = null
var _joy_pos: Vector2 = Vector2.ZERO
var _cam_pos: Vector2 = Vector2.ZERO
var _run_label: String = ""
var _yaw0: float = 0.0
var _only: String = "all"
var _suite_arg: String = "full"
var _arc: bool = false


func _ready() -> void:
	Engine.max_fps = 60
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-only="):
			_only = arg.trim_prefix("--probe-only=").strip_edges().to_lower()
		elif arg.begins_with("--probe-suite="):
			_suite_arg = arg.trim_prefix("--probe-suite=").strip_edges().to_lower()
		elif arg == "--probe-arc":
			_arc = true
	_save = TestSaveGuard.new("continuous_two_finger_probe")
	print("== continuous two-finger probe: only=%s ==" % _only)
	await _run()
	_finish()


func _run() -> void:
	await _load_world()
	if _world == null or _player == null or _pad == null or _rig == null or _camctrl == null:
		_expect(false, "world loaded with player, pad, rig and camera control")
		return
	if _suite_arg.contains("side"):
		await _run_side_stop()
	if _suite_arg.contains("updown"):
		await _run_updown("WALK", 2.0)
		await _run_updown("RUN", 10.0)
	if not _suite_arg.contains("full"):
		return
	var gears: Array = [
		{"name": "WALK", "speed": 2.0},
		{"name": "JOG", "speed": 3.5},
		{"name": "RUN", "speed": 10.0},
	]
	var dirs: Array = [
		{"name": "RIGHT", "vec": RIGHT},
		{"name": "LEFT", "vec": LEFT},
	]
	for gear: Dictionary in gears:
		for d: Dictionary in dirs:
			var key: String = ("%s_%s" % [str(gear["name"]), str(d["name"])]).to_lower()
			if _only != "all" and _only != key and _only != str(gear["name"]).to_lower():
				continue
			await _run_sequence(str(gear["name"]), float(gear["speed"]), str(d["name"]), d["vec"] as Vector2)


# --- scene --------------------------------------------------------------------

func _load_world() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_expect(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		return
	_world = packed.instantiate() as VillageWorld
	add_child(_world)
	await _frames(10)
	_player = _world.get_node_or_null("Player") as Player3D
	_pad = _world.get_node_or_null(PAD_PATH) as AnalogJoystick
	_rig = _world.get("_camera_rig") as Node
	_camctrl = _world.get("_camera_control") as Node
	_expect(_player != null and _pad != null and _rig != null and _camctrl != null,
		"production player, joystick, rig and TouchCameraControl present")
	if _save != null and _save.is_active():
		_trace_file = FileAccess.open("%s/continuous_trace.jsonl" % _save.dir, FileAccess.WRITE)
		if _trace_file == null:
			push_warning("probe: could not open trace file in %s" % _save.dir)


# --- one uninterrupted run ------------------------------------------------------

## True side-stop on the real village: UP-first, orbit onset+90deg to a side
## profile (gate must never arm), stop, reverse DOWN then UP still held.
func _run_side_stop() -> void:
	_run_label = "PROD_WALK_UP_SIDE"
	print("-- run %s rear->side stop->reverse --" % _run_label)
	if not await _setup_run("WALK", UP):
		return
	_trace.clear()
	_tick = 0
	_sampling = true
	_sampler()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	_joy_pos = centre + UP * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	await _await_steady(2.0, 90)
	var plateau: Dictionary = _report("SIDE_PLATEAU_REAR", UP, true)
	var plateau_vel := Vector3(float(plateau["vel_x"]), 0.0, float(plateau["vel_z"]))
	var first_delta: float = wrapf(_player.rotation.y - _yaw0, -PI, PI)
	var dir_sign: float = 1.0 if first_delta >= 0.0 else -1.0
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	var reached: bool = await _orbit_to(wrapf(_yaw0 + dir_sign * PI * 0.5, -PI, PI), false)
	_expect(reached, "%s orbit reached side pose" % _run_label)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap: Dictionary = _report("SIDE_STOP", UP, false)
	var vel := Vector3(float(snap["vel_x"]), 0.0, float(snap["vel_z"]))
	var latch_dot: float = vel.normalized().dot(plateau_vel.normalized()) \
		if vel.length() > 0.05 and plateau_vel.length() > 0.05 else 0.0
	print("SIDE|%s|latch_dot=%.2f|gate=%s" % [_run_label, latch_dot, str(bool(snap["front_gate"]))])
	_expect(latch_dot >= 0.98, "%s side-stop preserves latched travel" % _run_label)
	_expect(not bool(snap["front_gate"]), "%s gate never arms at true side" % _run_label)
	await _joystick_slide(DOWN)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap_d: Dictionary = _snapshot()
	var vel_d := Vector3(float(snap_d["vel_x"]), 0.0, float(snap_d["vel_z"]))
	var rev_dot: float = vel_d.normalized().dot(-plateau_vel.normalized()) \
		if vel_d.length() > 0.05 and plateau_vel.length() > 0.05 else 0.0
	print("SIDECHANGE|%s|DOWN latch_reversal=%.2f gate=%s" % [
		_run_label, rev_dot, str(bool(snap_d["front_gate"]))])
	_expect(rev_dot >= 0.98, "%s side DOWN is latched reversal" % _run_label)
	await _joystick_slide(UP)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap_u: Dictionary = _snapshot()
	var vel_u := Vector3(float(snap_u["vel_x"]), 0.0, float(snap_u["vel_z"]))
	var back_dot: float = vel_u.normalized().dot(plateau_vel.normalized()) \
		if vel_u.length() > 0.05 and plateau_vel.length() > 0.05 else 0.0
	_expect(back_dot >= 0.98, "%s side UP-back is latched (dot %.2f)" % [_run_label, back_dot])
	_sampling = false
	await _physics(3)
	_report_integrity()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


## Front UP/DOWN on the real village: orbit to face-on, swap UP/DOWN held.
func _run_updown(gear_name: String, target_speed: float) -> void:
	_run_label = "PROD_%s_UPDOWN" % gear_name
	print("-- run %s front UP/DOWN --" % _run_label)
	if not await _setup_run(gear_name, UP):
		return
	_trace.clear()
	_tick = 0
	_sampling = true
	_sampler()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	_joy_pos = centre + UP * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	await _await_steady(target_speed, 90)
	_report("UP_REAR", UP, true)
	var plateau_facing: float = _player.rotation.y
	var first_delta: float = wrapf(plateau_facing - _yaw0, -PI, PI)
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	var reached: bool = await _orbit_to(wrapf(plateau_facing, -PI, PI), false)
	_expect(reached, "%s orbit reached live-front for UP" % _run_label)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("UP_FRONT_HOLDDIR", UP, true)
	var yaw_before: float = _player.rotation.y
	await _joystick_slide(DOWN)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("DOWN_FRONT", DOWN, true)
	_report_turn("DOWN_FRONT", yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(UP)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("UP_FRONT_BACK", UP, true)
	_report_turn("UP_FRONT_BACK", yaw_before)
	var back: bool = await _orbit_to(_yaw0, false)
	_expect(back, "%s orbit returned behind for UP" % _run_label)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("UP_REAR_RESTORED", UP, true)
	_sampling = false
	await _physics(3)
	_report_integrity()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


func _run_sequence(gear_name: String, target_speed: float, init_name: String, init_vec: Vector2) -> void:
	_run_label = "%s_%s" % [gear_name, init_name]
	print("-- run %s (target %.1f m/s, first direction %s) --" % [_run_label, target_speed, init_name])
	var opp_vec: Vector2 = -init_vec
	var opp_name: String = "LEFT" if init_name == "RIGHT" else "RIGHT"
	var setup_ok: bool = await _setup_run(gear_name, init_vec)
	if not setup_ok:
		return
	_trace.clear()
	_tick = 0
	_sampling = true
	_sampler()
	# Phase 1: press and HOLD the movement joystick. Never released until the end.
	var centre: Vector2 = _pad.get_global_rect().get_center()
	_joy_pos = centre + init_vec * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	var snap: Dictionary = _snapshot()
	_expect(int(snap["pad_touch"]) == JOY_INDEX,
		"%s SETUP joystick owns touch %d (got %s)" % [_run_label, JOY_INDEX, str(snap["pad_touch"])])
	var plateau_ok: bool = await _await_steady(target_speed, 90)
	snap = _report("PLATEAU_REAR", init_vec, true)
	_expect(plateau_ok, "%s PLATEAU_REAR reached steady speed %.2f (got %.2f)" % [
		_run_label, target_speed, float(snap["speed"])])
	# Phase 2: SECOND finger down on the right-hand look area; joystick stays held.
	var live_yaw: float = _player.rotation.y
	var first_delta: float = wrapf(live_yaw - _yaw0, -PI, PI)
	var dir_sign: float = 1.0 if first_delta >= 0.0 else -1.0
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	snap = _snapshot()
	_expect(int(snap["cam_touch"]) == CAM_INDEX and int(snap["pad_touch"]) == JOY_INDEX,
		"%s SIMULTANEOUS both fingers owned (pad=%s cam=%s)" % [
			_run_label, str(snap["pad_touch"]), str(snap["cam_touch"])])
	# Orbit (same held second finger) until the camera faces the character:
	# desired orbit yaw tracks the LIVE root facing.
	var reached_live: bool = await _orbit_to(0.0, true)
	_expect(reached_live, "%s orbit reached live-front pose" % _run_label)
	snap = _report("LIVE_FRONT_ARRIVE", init_vec, false)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("LIVE_FRONT_HOLDDIR", init_vec, true)
	# Phase 3: slide the SAME held joystick to the opposite direction.
	var yaw_before: float = _player.rotation.y
	_vel_before_snap = _snapshot()
	await _joystick_slide(opp_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("LIVE_FRONT_%s" % opp_name, opp_vec, true)
	_report_turn("LIVE_FRONT_%s" % opp_name, yaw_before)
	# ...and back to the first direction, still held.
	yaw_before = _player.rotation.y
	await _joystick_slide(init_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("LIVE_FRONT_BACK_TO_%s" % init_name, init_vec, true)
	_report_turn("LIVE_FRONT_BACK_TO_%s" % init_name, yaw_before)
	# Phase 3b (interpretation check): keep orbiting the SAME way to the full
	# 180-degree-opposite pose from onset, still holding the first direction.
	var full_target: float = wrapf(_yaw0 + dir_sign * PI, -PI, PI)
	var reached_full: bool = await _orbit_to(full_target, false)
	_expect(reached_full, "%s orbit reached full-180 pose" % _run_label)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("FULL180_HOLDDIR", init_vec, true)
	yaw_before = _player.rotation.y
	await _joystick_slide(opp_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("FULL180_%s" % opp_name, opp_vec, true)
	_report_turn("FULL180_%s" % opp_name, yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(init_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("FULL180_BACK_TO_%s" % init_name, init_vec, true)
	_report_turn("FULL180_BACK_TO_%s" % init_name, yaw_before)
	# Phase 4: orbit back behind the character while STILL holding movement.
	var reached_rear: bool = await _orbit_to(_yaw0, false)
	_expect(reached_rear, "%s orbit returned behind" % _run_label)
	snap = _report("REAR_RESTORED_ARRIVE", init_vec, false)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	snap = _report("REAR_RESTORED", init_vec, true)
	_sampling = false
	await _physics(3)
	_report_integrity()
	# Only now release both fingers.
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


var _vel_before_snap: Dictionary = {}


func _setup_run(gear_name: String, init_vec: Vector2) -> bool:
	if int(_pad.get("_active_touch")) != -1:
		_touch(_joy_pos, false, JOY_INDEX)
	if int(_camctrl.get("_active_touch")) != -1:
		_touch(_cam_pos, false, CAM_INDEX)
	await _physics(12)
	_world.call("_clear_movement_modes")
	if gear_name == "JOG":
		_world.call("_on_jog_toggled", true)
	elif gear_name == "RUN":
		_world.call("_on_run_toggled", true)
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO
	var start_x: float = -28.0 if init_vec.x > 0.0 else 28.0
	_player.global_position = Vector3(start_x, 1.0, 16.0)
	# Spawn facing exactly as VillageWorld._setup_player leaves it (rotation.y = PI).
	_player.rotation.y = PI
	await _physics(25)
	_rig.call("snap_to_target")
	await _frames(8)
	_yaw0 = float(_rig.get("orbit_yaw"))
	var ok: bool = int(_pad.get("_active_touch")) == -1 and int(_camctrl.get("_active_touch")) == -1
	_expect(ok, "%s setup: fresh-launch stance settled (orbit_yaw=%.3f rad, spawn facing PI)" % [
		_run_label, _yaw0])
	return ok


# --- input drivers (real events, real handlers) ---------------------------------

func _touch(position: Vector2, pressed: bool, index: int) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	get_viewport().push_input(event, true)


func _drag(index: int, position: Vector2, relative: Vector2) -> void:
	var event: InputEventScreenDrag = InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	get_viewport().push_input(event, true)


func _joystick_slide(to_dir: Vector2) -> void:
	_vel_before_snap = _snapshot()
	var centre: Vector2 = _pad.get_global_rect().get_center()
	var target: Vector2 = centre + to_dir * _pad.radius * 0.55
	var from_pos: Vector2 = _joy_pos
	if _arc:
		# Slide around the rim through UP at constant radius: the knob never
		# enters the dead zone, so the movement latch can never drop. This
		# isolates the frozen-facing classification from centre-crossing.
		var a0: float = atan2(from_pos.y - centre.y, from_pos.x - centre.x)
		var delta: float = PI if (from_pos.x - centre.x) < 0.0 else -PI
		var radius_px: float = _pad.radius * 0.55
		for i: int in range(1, 9):
			var ang: float = a0 + delta * float(i) / 8.0
			var pos: Vector2 = centre + Vector2(cos(ang), sin(ang)) * radius_px
			_drag(JOY_INDEX, pos, pos - _joy_pos)
			_joy_pos = pos
			await _physics(1)
		await _physics(2)
		return
	for i: int in range(1, 5):
		var pos: Vector2 = from_pos.lerp(target, float(i) / 4.0)
		_drag(JOY_INDEX, pos, pos - _joy_pos)
		_joy_pos = pos
		await _physics(1)
	await _physics(2)


## Orbit with the already-held camera finger. Steps of at most 10 degrees,
## one physics + one process frame per step; the joystick finger never moves.
func _orbit_to(target_yaw: float, track_live_facing: bool) -> bool:
	var sensitivity: float = maxf(float(_rig.get("look_sensitivity")), 0.001)
	for _step: int in 90:
		var desired: float = _player.rotation.y if track_live_facing else target_yaw
		var delta: float = wrapf(desired - float(_rig.get("orbit_yaw")), -PI, PI)
		if absf(delta) < deg_to_rad(1.5):
			return true
		var step: float = clampf(delta, -deg_to_rad(10.0), deg_to_rad(10.0))
		var dx: float = -rad_to_deg(step) / sensitivity
		_cam_pos += Vector2(dx, 0.0)
		_drag(CAM_INDEX, _cam_pos, Vector2(dx, 0.0))
		await _physics(1)
		await get_tree().process_frame
	return absf(wrapf(((_player.rotation.y if track_live_facing else target_yaw)
		- float(_rig.get("orbit_yaw"))), -PI, PI)) < deg_to_rad(3.0)


# --- sampling / reporting --------------------------------------------------------

func _sampler() -> void:
	while _sampling:
		await get_tree().physics_frame
		_tick += 1
		var snap: Dictionary = _snapshot()
		_trace.append(snap)
		if _trace_file != null:
			_trace_file.store_line(JSON.stringify(snap))
			_trace_file.flush()


func _snapshot() -> Dictionary:
	var cam: Camera3D = _world.get_viewport().get_camera_3d()
	var cam_right := Vector3.RIGHT
	var cam_fwd := Vector3(0.0, 0.0, -1.0)
	var cam_pos := Vector3.ZERO
	if cam != null:
		cam_pos = cam.global_position
		var r: Vector3 = cam.global_transform.basis.x
		r.y = 0.0
		var f: Vector3 = -cam.global_transform.basis.z
		f.y = 0.0
		if r.length_squared() > 0.0001:
			cam_right = r.normalized()
		if f.length_squared() > 0.0001:
			cam_fwd = f.normalized()
	var to_cam := Vector3.ZERO
	var frozen_dot := 0.0
	var live_dot := 0.0
	if cam != null:
		to_cam = cam_pos - _player.global_position
		to_cam.y = 0.0
		if to_cam.length_squared() > 0.0025:
			to_cam = to_cam.normalized()
			var ref_facing: Vector3 = _player.get("_gate_ref_facing") as Vector3
			var live_facing := Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
			frozen_dot = ref_facing.dot(to_cam) if ref_facing != Vector3.ZERO else 0.0
			live_dot = live_facing.dot(to_cam)
	var move_active: bool = bool(_player.get("_move_ref_active"))
	var front_gate: bool = bool(_player.get("_front_gate"))
	var move_right: Vector3 = _player.get("_move_right") as Vector3
	var move_fwd: Vector3 = _player.get("_move_fwd") as Vector3
	# Recompute wish exactly as production C2 does (keyboard zero headless):
	# current adopted basis (onset, or front-caught-up live) maps the raw pad.
	var p: Vector2 = _player.external_direction
	if p.length_squared() > 0.0:
		p = p.normalized()
	var wish := Vector3(p.x, 0.0, p.y)
	if move_active:
		wish = move_right * wish.x - move_fwd * wish.z
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	var vel := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed: float = vel.length()
	var vel_dir: Vector3 = vel / speed if speed > 0.05 else Vector3.ZERO
	var facing := Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	var pad_dir: Vector2 = _pad.direction()
	return {
		"run": _run_label, "tick": _tick,
		"orbit_yaw_deg": rad_to_deg(float(_rig.get("orbit_yaw"))),
		"root_yaw_deg": rad_to_deg(_player.rotation.y),
		"mirror_facing_yaw_deg": rad_to_deg(atan2(
			(_player.get("_gate_ref_facing") as Vector3).x,
			(_player.get("_gate_ref_facing") as Vector3).z)),
		"front_gate": front_gate, "move_active": move_active,
		"gate_exit_hold": 0,
		"basis_source": "base" if move_right == (_player.get("_base_right") as Vector3) else "adopted",
		"move_right_x": move_right.x, "move_right_z": move_right.z,
		"move_fwd_x": move_fwd.x, "move_fwd_z": move_fwd.z,
		"frozen_dot": frozen_dot, "live_dot": live_dot,
		"pad_x": pad_dir.x, "pad_y": pad_dir.y,
		"ext_x": _player.external_direction.x, "ext_y": _player.external_direction.y,
		"wish_x": wish.x, "wish_z": wish.z,
		"vel_x": vel.x, "vel_z": vel.z, "speed": speed,
		"pos_x": _player.global_position.x, "pos_z": _player.global_position.z,
		"camr_x": cam_right.x, "camr_z": cam_right.z,
		"camf_x": cam_fwd.x, "camf_z": cam_fwd.z,
		"vel_dot_right": vel_dir.dot(cam_right), "vel_dot_fwd": vel_dir.dot(cam_fwd),
		"facing_dot_vel": facing.dot(vel_dir),
		"pad_touch": int(_pad.get("_active_touch")),
		"cam_touch": int(_camctrl.get("_active_touch")),
	}


func _expect_screen(snap: Dictionary, input_vec: Vector2, _target_speed: float) -> bool:
	return _screen_dot(snap, input_vec) >= 0.90


func _screen_dot(snap: Dictionary, input_vec: Vector2) -> float:
	var cam_right := Vector3(float(snap["camr_x"]), 0.0, float(snap["camr_z"]))
	var cam_fwd := Vector3(float(snap["camf_x"]), 0.0, float(snap["camf_z"]))
	var expected: Vector3 = cam_right * input_vec.x + cam_fwd * (-input_vec.y)
	if expected.length_squared() < 0.0001:
		return -2.0
	expected = expected.normalized()
	var vel := Vector3(float(snap["vel_x"]), 0.0, float(snap["vel_z"]))
	if vel.length() < 0.05:
		return -2.0
	return vel.normalized().dot(expected)


func _report(phase: String, input_vec: Vector2, check: bool) -> Dictionary:
	var snap: Dictionary = _snapshot()
	var dot: float = _screen_dot(snap, input_vec)
	print("PROBE|%s|%s|orbit=%.1f|root_yaw=%.1f(%s)|mirror_yaw=%.1f|gate=%s|ref_dot=%.2f|live_dot=%.2f|pad_touch=%s|cam_touch=%s|pad=(%.2f,%.2f)|wish=(%.2f,%.2f)|vel=(%.2f,%.2f)|speed=%.2f|vel_screen(R=%.2f,F=%.2f)|screen_dot=%.2f|facing_dot_vel=%.2f|pos=(%.1f,%.1f)" % [
		_run_label, phase, float(snap["orbit_yaw_deg"]), float(snap["root_yaw_deg"]),
		_compass(float(snap["root_yaw_deg"])), float(snap["mirror_facing_yaw_deg"]),
		str(bool(snap["front_gate"])), float(snap["frozen_dot"]), float(snap["live_dot"]),
		str(snap["pad_touch"]), str(snap["cam_touch"]),
		float(snap["pad_x"]), float(snap["pad_y"]), float(snap["wish_x"]), float(snap["wish_z"]),
		float(snap["vel_x"]), float(snap["vel_z"]), float(snap["speed"]),
		float(snap["vel_dot_right"]), float(snap["vel_dot_fwd"]), dot,
		float(snap["facing_dot_vel"]), float(snap["pos_x"]), float(snap["pos_z"])])
	if check:
		_expect(dot >= 0.90, "%s %s: travel matches intended screen direction (dot %.2f)" % [
			_run_label, phase, dot])
		_expect(float(snap["facing_dot_vel"]) >= 0.90,
			"%s %s: facing follows travel (dot %.2f)" % [_run_label, phase, float(snap["facing_dot_vel"])])
	return snap


func _report_turn(phase: String, yaw_before: float) -> void:
	var snap: Dictionary = _snapshot()
	var delta: float = rad_to_deg(wrapf(_player.rotation.y - yaw_before, -PI, PI))
	var vel_before := Vector3(float(_vel_before_snap.get("vel_x", 0.0)), 0.0,
		float(_vel_before_snap.get("vel_z", 0.0)))
	print("TURN|%s|%s|yaw_before=%.1f(%s)|yaw_after=%.1f(%s)|delta=%.1f|vel_before=%s|vel_after=(%.2f,%.2f)(%s)" % [
		_run_label, phase, rad_to_deg(yaw_before), _compass(rad_to_deg(yaw_before)),
		float(snap["root_yaw_deg"]), _compass(float(snap["root_yaw_deg"])), delta,
		_compass_vec(vel_before), float(snap["vel_x"]), float(snap["vel_z"]),
		_compass(float(snap["root_yaw_deg"]))])


func _report_integrity() -> void:
	var pad_bad := 0
	var cam_bad := 0
	var latch_bad := 0
	var cam_seen := false
	var min_speed_while_held := 999.0
	for snap_v: Variant in _trace:
		var s: Dictionary = snap_v as Dictionary
		if int(s["pad_touch"]) != JOY_INDEX:
			pad_bad += 1
		if int(s["cam_touch"]) == CAM_INDEX:
			cam_seen = true
		elif cam_seen and int(s["cam_touch"]) != CAM_INDEX:
			cam_bad += 1
		var pad_len: float = Vector2(float(s["pad_x"]), float(s["pad_y"])).length()
		if pad_len > 0.35 and not bool(s["move_active"]):
			latch_bad += 1
		if int(s["pad_touch"]) == JOY_INDEX:
			min_speed_while_held = minf(min_speed_while_held, float(s["speed"]))
	print("INTEGRITY|%s|samples=%d|pad_touch_violations=%d|cam_touch_violations=%d|latch_gaps=%d|min_speed_held=%.2f" % [
		_run_label, _trace.size(), pad_bad, cam_bad, latch_bad, min_speed_while_held])
	_expect(pad_bad <= 2 and latch_bad <= 2,
		"%s integrity: joystick stayed held & latched (pad_bad=%d latch_bad=%d)" % [
			_run_label, pad_bad, latch_bad])
	_expect(cam_seen and cam_bad <= 2,
		"%s integrity: camera finger owned its drag throughout (cam_bad=%d)" % [_run_label, cam_bad])


# --- helpers ----------------------------------------------------------------------

func _await_steady(target_speed: float, max_frames: int) -> bool:
	for _i: int in max_frames:
		await get_tree().physics_frame
		var s: Dictionary = _snapshot()
		var wish := Vector3(float(s["wish_x"]), 0.0, float(s["wish_z"]))
		var vel := Vector3(float(s["vel_x"]), 0.0, float(s["vel_z"]))
		if wish.length() < 0.5 or vel.length() < 0.05:
			continue
		if float(s["speed"]) >= 0.88 * target_speed \
				and vel.normalized().dot(wish.normalized()) >= 0.97 \
				and float(s["facing_dot_vel"]) >= 0.97:
			return true
	return false


func _settle_cap(target_speed: float) -> int:
	if target_speed >= 9.0:
		return 130
	if target_speed >= 3.0:
		return 100
	return 80


func _compass(yaw_deg: float) -> String:
	var names: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
	# yaw 0 = +Z (S), 90 = +X (E), 180 = -Z (N), -90 = -X (W).
	var idx: int = int(round(wrapf(yaw_deg, 0.0, 360.0) / 45.0)) % 8
	return names[idx]


func _compass_vec(v: Vector3) -> String:
	if v.length() < 0.05:
		return "still"
	return _compass(rad_to_deg(atan2(v.x, v.z)))


func _frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _physics(count: int) -> void:
	for _i: int in count:
		await get_tree().physics_frame


func _expect(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	if _trace_file != null:
		_trace_file = null
	if _world != null and is_instance_valid(_world):
		_world.free()
		_world = null
	var save_ok: bool = true
	if _save != null:
		save_ok = _save.finish()
	print("== continuous two-finger probe: %d check(s), %d failure(s), save_ok=%s ==" % [
		_checks, _failures, str(save_ok)])
	if _failures == 0 and save_ok:
		print("RESULT: PASS - continuous sequence behaves as intended at every pose.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - intended continuous behaviour broken (see FAIL lines).")
	get_tree().quit(1)
