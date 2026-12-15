extends Node
## DIAGNOSTIC PROTOTYPE (design gate, not production, not in run_tests.gd).
## Compares movement architectures A/B/C in an isolated rig (real
## AnalogJoystick + TouchCameraControl + FollowCamera3D, prototype player)
## using the user's exact continuous two-finger sequence. Production
## VillageWorld/Player3D are NOT modified or instantiated here.
##
## Modes: A frozen everywhere (production replica, no latch retention)
##        B live classification + live basis in front zone (retention on)
##        C orbit-freeze + live catch-up (retention on)
## Suites: full (continuous sequence), updown (front UP/DOWN), side
##         (side-stop latch vs screen metrics), midorbit (direction change
##         during orbit-back), contract (touch-active latch contract).
## Options: --probe-mode=a|b|c|all --probe-suite=<names joined by +>
##          --probe-only=walk_right|walk_left|jog_left|run_right|all
##          --probe-arc (rim slides through UP instead of across centre)
## Run example:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##     res://scenes/ui/test_two_finger_arch_prototype_harness.tscn \
##     -- --test-save-dir=user://__test_saves__/arch_prototype/local \
##        --probe-mode=all --probe-suite=full
## LIMITATION: synthesized desktop touch events; no physical multitouch.

const PLAYER_SCRIPT: String = "res://scripts/tests/prototype_two_finger_player.gd"
const RIG_SCRIPT: String = "res://scripts/gameplay/camera/follow_camera_3d.gd"
const JOY_SCRIPT: String = "res://scripts/ui/analog_joystick.gd"
const CAMCTRL_SCRIPT: String = "res://scripts/ui/touch_camera_control.gd"
const JOY_INDEX: int = 0
const CAM_INDEX: int = 1
const RIGHT: Vector2 = Vector2(1.0, 0.0)
const LEFT: Vector2 = Vector2(-1.0, 0.0)
const UP: Vector2 = Vector2(0.0, -1.0)
const DOWN: Vector2 = Vector2(0.0, 1.0)

var _player: PrototypeTwoFingerPlayer
var _pad: AnalogJoystick
var _rig: Node = null
var _camctrl: Node = null
var _world: Node3D = null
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
var _mode_arg: String = "all"
var _suite_arg: String = "all"
var _only: String = "all"
var _arc: bool = false
var _lag_amp: bool = false
var _feed_override: bool = false
var _plateau_facing_up: float = 0.0
var _vel_before_snap: Dictionary = {}


func _ready() -> void:
	Engine.max_fps = 60
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--probe-mode="):
			_mode_arg = arg.trim_prefix("--probe-mode=").strip_edges().to_lower()
		elif arg.begins_with("--probe-suite="):
			_suite_arg = arg.trim_prefix("--probe-suite=").strip_edges().to_lower()
		elif arg.begins_with("--probe-only="):
			_only = arg.trim_prefix("--probe-only=").strip_edges().to_lower()
		elif arg == "--probe-arc":
			_arc = true
		elif arg == "--probe-lag":
			_lag_amp = true
	_save = TestSaveGuard.new("two_finger_arch_prototype")
	print("== arch prototype: mode=%s suite=%s only=%s arc=%s lag=%s ==" % [
		_mode_arg, _suite_arg, _only, str(_arc), str(_lag_amp)])
	await _run()
	_finish()


func _process(_delta: float) -> void:
	if _player == null or _pad == null or _feed_override:
		return
	_player.external_direction = _pad.direction()
	_player.external_touch_active = int(_pad.get("_active_touch")) != -1


func _run() -> void:
	await _load_world()
	if _world == null or _player == null or _pad == null or _rig == null:
		_expect(false, "prototype world built")
		return
	var modes: Array = _selected_modes()
	if _suite_on("full"):
		var combos: Array = [
			{"name": "WALK_RIGHT", "gear": "WALK", "speed": 2.0, "vec": RIGHT, "vname": "RIGHT"},
			{"name": "WALK_LEFT", "gear": "WALK", "speed": 2.0, "vec": LEFT, "vname": "LEFT"},
			{"name": "JOG_RIGHT", "gear": "JOG", "speed": 3.5, "vec": RIGHT, "vname": "RIGHT"},
			{"name": "JOG_LEFT", "gear": "JOG", "speed": 3.5, "vec": LEFT, "vname": "LEFT"},
			{"name": "RUN_RIGHT", "gear": "RUN", "speed": 10.0, "vec": RIGHT, "vname": "RIGHT"},
			{"name": "RUN_LEFT", "gear": "RUN", "speed": 10.0, "vec": LEFT, "vname": "LEFT"},
		]
		for m: int in modes:
			for combo: Dictionary in combos:
				var key: String = str(combo["name"]).to_lower()
				if _only != "all" and _only != key:
					continue
				await _run_sequence(m, str(combo["gear"]), float(combo["speed"]),
					str(combo["vname"]), combo["vec"] as Vector2)
	if _suite_on("updown"):
		for m: int in modes:
			if _only == "all" or _only == "walk":
				await _run_updown(m)
	if _suite_on("side"):
		for m: int in modes:
			if _only == "all" or _only == "walk_right":
				await _run_side_stop(m)
	if _suite_on("midorbit"):
		for m: int in modes:
			if _only == "all" or _only == "walk_right":
				await _run_mid_orbit_change(m)
	if _suite_on("sweep"):
		var sweep_specs: Array = [
			{"key": "walk_right", "gear": "WALK", "speed": 2.0, "vec": RIGHT, "vname": "RIGHT"},
			{"key": "walk_left", "gear": "WALK", "speed": 2.0, "vec": LEFT, "vname": "LEFT"},
			{"key": "run_right", "gear": "RUN", "speed": 10.0, "vec": RIGHT, "vname": "RIGHT"},
		]
		for m: int in modes:
			for spec: Dictionary in sweep_specs:
				if _only != "all" and _only != str(spec["key"]):
					continue
				await _run_orbit_sweep(m, str(spec["gear"]), float(spec["speed"]),
					spec["vec"] as Vector2, str(spec["vname"]))
	if _suite_on("contract"):
		for m: int in modes:
			await _run_latch_contract(m)


func _selected_modes() -> Array:
	var all_modes: Array = [0, 1, 2, 3, 4]
	if _mode_arg == "all":
		return all_modes
	var wanted: int = {"a": 0, "b": 1, "c": 2, "c2": 3, "r": 3, "c2a": 4}.get(_mode_arg, -1)
	if wanted < 0:
		return []
	return [wanted]


func _suite_on(name: String) -> bool:
	return _suite_arg == "all" or _suite_arg.contains(name)


func _mode_letter(m: int) -> String:
	return ["A", "B", "C", "C2", "C2A"][m]


# --- isolated prototype world -----------------------------------------------------

func _load_world() -> void:
	_world = Node3D.new()
	_world.name = "PrototypeWorld"
	add_child(_world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.72, 0.98)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.85, 0.95)
	env.ambient_light_energy = 0.8
	we.environment = env
	_world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 0.78
	_world.add_child(sun)
	# Ground: one large static box, top at y = 0.
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var gshape := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(260.0, 1.0, 260.0)
	gshape.shape = gbox
	gshape.position = Vector3(0.0, -0.5, 0.0)
	ground.add_child(gshape)
	var gmesh := MeshInstance3D.new()
	var gboxmesh := BoxMesh.new()
	gboxmesh.size = Vector3(260.0, 1.0, 260.0)
	gmesh.mesh = gboxmesh
	gmesh.position = Vector3(0.0, -0.52, 0.0)
	ground.add_child(gmesh)
	_world.add_child(ground)
	# Avatar with prototype controller.
	var player_script: GDScript = load(PLAYER_SCRIPT) as GDScript
	_player = player_script.new() as PrototypeTwoFingerPlayer
	_player.name = "Avatar"
	var shape_node := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	shape_node.shape = capsule
	shape_node.position = Vector3(0.0, 0.85, 0.0)
	_player.add_child(shape_node)
	var vis := MeshInstance3D.new()
	var capmesh := CapsuleMesh.new()
	capmesh.radius = 0.35
	capmesh.height = 1.7
	vis.mesh = capmesh
	vis.position = Vector3(0.0, 0.85, 0.0)
	_player.add_child(vis)
	_world.add_child(_player)
	# Camera rig (real follow rig).
	var rig_script: GDScript = load(RIG_SCRIPT) as GDScript
	_rig = rig_script.new()
	_rig.name = "CameraRig"
	_rig.set("target_path", NodePath("../Avatar"))
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 62.0
	_rig.add_child(cam)
	_world.add_child(_rig)
	# HUD: real joystick + real touch camera control.
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	add_child(hud)
	var joy_script: GDScript = load(JOY_SCRIPT) as GDScript
	_pad = joy_script.new() as AnalogJoystick
	_pad.name = "TouchPad"
	hud.add_child(_pad)
	_pad.apply_layout(104.0, 16.0)
	_pad.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	var edge: float = _pad.extent()
	_pad.offset_left = 24.0
	_pad.offset_right = 24.0 + edge
	_pad.offset_top = -(24.0 + edge)
	_pad.offset_bottom = -24.0
	_pad.direction_changed.connect(_on_pad_changed)
	var camctrl_script: GDScript = load(CAMCTRL_SCRIPT) as GDScript
	_camctrl = camctrl_script.new()
	_camctrl.name = "CameraLook"
	hud.add_child(_camctrl)
	_camctrl.set("blocked_controls", [_pad])
	# Production village wiring: look signal drives the rig (village_world.gd
	# _on_camera_look -> FollowCamera3D.look_by_pixels).
	_camctrl.connect("look", _on_camera_look)
	if _lag_amp:
		# Amplify pivot lag (production 6.0 -> 1.5) to stress gate exit at RUN.
		_rig.set("follow_smoothing", 1.5)
	await _frames(10)
	_expect(_player != null and _pad != null and _rig != null and _camctrl != null,
		"prototype world built with real joystick, camera control and rig")
	if _save != null and _save.is_active():
		_trace_file = FileAccess.open("%s/arch_trace.jsonl" % _save.dir, FileAccess.WRITE)
		if _trace_file == null:
			push_warning("prototype: could not open trace file")


func _on_pad_changed(direction: Vector2) -> void:
	if _player != null and not _feed_override:
		_player.external_direction = direction


func _on_camera_look(delta: Vector2) -> void:
	if _rig != null:
		_rig.call("look_by_pixels", delta)


# --- full continuous sequence -------------------------------------------------------

func _run_sequence(m: int, gear_name: String, target_speed: float,
		init_name: String, init_vec: Vector2) -> void:
	_run_label = "%s_%s_%s" % [_mode_letter(m), gear_name, init_name]
	print("-- run %s target %.1f first %s arc=%s --" % [
		_run_label, target_speed, init_name, str(_arc)])
	var opp_vec: Vector2 = -init_vec
	var opp_name: String = "LEFT" if init_name == "RIGHT" else "RIGHT"
	if not await _setup_run(m, gear_name, init_vec):
		return
	_start_sampling()
	_joy_pos = _pad.get_global_rect().get_center() + init_vec * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	var snap: Dictionary = _snapshot()
	_expect(int(snap["pad_touch"]) == JOY_INDEX, "%s SETUP joystick owns touch" % _run_label)
	var plateau_ok: bool = await _await_steady(target_speed, 90)
	snap = _report("PLATEAU_REAR", init_vec, true)
	_expect(plateau_ok, "%s PLATEAU_REAR steady %.2f (got %.2f)" % [
		_run_label, target_speed, float(snap["speed"])])
	var live_facing_at_plateau: float = _player.rotation.y
	var first_delta: float = wrapf(_player.rotation.y - _yaw0, -PI, PI)
	var dir_sign: float = 1.0 if first_delta >= 0.0 else -1.0
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	snap = _snapshot()
	_expect(int(snap["cam_touch"]) == CAM_INDEX and int(snap["pad_touch"]) == JOY_INDEX,
		"%s SIMULTANEOUS both fingers owned (pad=%s cam=%s)" % [
			_run_label, str(snap["pad_touch"]), str(snap["cam_touch"])])
	# Orbit destination fixed from the plateau facing (where the face was when
	# the second finger went down). Dynamic tracking is impossible for B:
	# its live wish turns the face away as the camera approaches.
	var live_target: float = wrapf(live_facing_at_plateau, -PI, PI)
	var reached_live: bool = await _orbit_to(live_target, false)
	_expect(reached_live, "%s orbit reached live-front" % _run_label)
	_report("LIVE_FRONT_ARRIVE", init_vec, false)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("LIVE_FRONT_HOLDDIR", init_vec, true)
	var yaw_before: float = _player.rotation.y
	await _joystick_slide(opp_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("LIVE_FRONT_%s" % opp_name, opp_vec, true)
	_report_turn("LIVE_FRONT_%s" % opp_name, yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(init_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("LIVE_FRONT_BACK_TO_%s" % init_name, init_vec, true)
	_report_turn("LIVE_FRONT_BACK_TO_%s" % init_name, yaw_before)
	var full_target: float = wrapf(_yaw0 + dir_sign * PI, -PI, PI)
	var reached_full: bool = await _orbit_to(full_target, false)
	_expect(reached_full, "%s orbit reached full-180" % _run_label)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("FULL180_HOLDDIR", init_vec, true)
	yaw_before = _player.rotation.y
	await _joystick_slide(opp_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("FULL180_%s" % opp_name, opp_vec, true)
	_report_turn("FULL180_%s" % opp_name, yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(init_vec)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("FULL180_BACK_TO_%s" % init_name, init_vec, true)
	_report_turn("FULL180_BACK_TO_%s" % init_name, yaw_before)
	var reached_rear: bool = await _orbit_to(_yaw0, false)
	_expect(reached_rear, "%s orbit returned behind" % _run_label)
	_report("REAR_RESTORED_ARRIVE", init_vec, false)
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("REAR_RESTORED", init_vec, true)
	_stop_sampling()
	_report_stats()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)
	_expect(not bool(_player.get("_move_ref_active")),
		"%s latch cleared after actual finger release" % _run_label)


func _run_updown(m: int) -> void:
	_run_label = "%s_WALK_UPDOWN" % _mode_letter(m)
	print("-- run %s front UP/DOWN --" % _run_label)
	if not await _setup_run(m, "WALK", UP):
		return
	_start_sampling()
	_joy_pos = _pad.get_global_rect().get_center() + UP * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	await _await_steady(2.0, 90)
	_report("UP_REAR", UP, true)
	_plateau_facing_up = _player.rotation.y
	var first_delta: float = wrapf(_player.rotation.y - _yaw0, -PI, PI)
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	var reached: bool = await _orbit_to(wrapf(_plateau_facing_up, -PI, PI), false)
	_expect(reached, "%s orbit reached live-front for UP" % _run_label)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("UP_FRONT_HOLDDIR", UP, true)
	var yaw_before: float = _player.rotation.y
	await _joystick_slide(DOWN)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("DOWN_FRONT", DOWN, true)
	_report_turn("DOWN_FRONT", yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(UP)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("UP_FRONT_BACK", UP, true)
	_report_turn("UP_FRONT_BACK", yaw_before)
	var back: bool = await _orbit_to(_yaw0, false)
	_expect(back, "%s orbit returned behind for UP" % _run_label)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("UP_REAR_RESTORED", UP, true)
	_stop_sampling()
	_report_stats()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


## True side-stop: UP-first (facing == onset forward), so onset+90deg orbit
## is a genuine side profile (live_dot ~0), unlike RIGHT-first where +90deg
## is already face-on. Criteria: scheme must NOT redefine at the side stop.
func _run_side_stop(m: int) -> void:
	_run_label = "%s_WALK_UP_SIDE" % _mode_letter(m)
	print("-- run %s side-stop UP-first (latch vs screen metrics) --" % _run_label)
	if not await _setup_run(m, "WALK", UP):
		return
	_start_sampling()
	_joy_pos = _pad.get_global_rect().get_center() + UP * _pad.radius * 0.55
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
	var side_target: float = wrapf(_yaw0 + dir_sign * PI * 0.5, -PI, PI)
	var reached: bool = await _orbit_to(side_target, false)
	_expect(reached, "%s orbit reached side pose" % _run_label)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap: Dictionary = _report("SIDE_STOP", UP, false)
	var vel := Vector3(float(snap["vel_x"]), 0.0, float(snap["vel_z"]))
	var latch_dot: float = 0.0
	if vel.length() > 0.05 and plateau_vel.length() > 0.05:
		latch_dot = vel.normalized().dot(plateau_vel.normalized())
	var screen_dot: float = _screen_dot(snap, UP)
	print("SIDE|%s|latch_dot(vs plateau)=%.2f|screen_dot(vs live UP)=%.2f|front_zone=%s|mirrored=%s" % [
		_run_label, latch_dot, screen_dot, str(bool(snap["front_zone"])), str(bool(snap["mirrored"]))])
	if m == 2:
		_expect(screen_dot >= 0.90, "%s SIDE_STOP is screen-relative (C design)" % _run_label)
	else:
		_expect(latch_dot >= 0.98, "%s SIDE_STOP preserves latched command (A/B/C2 design)" % _run_label)
	# Scenario A completion: reverse direction at the side stop, still held.
	await _joystick_slide(DOWN)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap_d: Dictionary = _snapshot()
	var vel_d := Vector3(float(snap_d["vel_x"]), 0.0, float(snap_d["vel_z"]))
	var rev_latch_dot: float = 0.0
	if vel_d.length() > 0.05 and plateau_vel.length() > 0.05:
		rev_latch_dot = vel_d.normalized().dot(-plateau_vel.normalized())
	var rev_screen_dot: float = _screen_dot(snap_d, DOWN)
	print("SIDECHANGE|%s|DOWN_at_side: latch_reversal_dot=%.2f|screen_dot(vs live DOWN)=%.2f|gate=%s|recaptures=%d" % [
		_run_label, rev_latch_dot, rev_screen_dot, str(bool(snap_d["front_gate"])),
		int(_player.get("stat_recaptures"))])
	if m == 2:
		_expect(rev_screen_dot >= 0.90, "%s SIDE_DOWN is screen-relative (C design)" % _run_label)
	elif m == 0:
		print("  INFO  %s A side DOWN by centre-cross recapture (see metrics)" % _run_label)
	else:
		_expect(rev_latch_dot >= 0.98, "%s SIDE_DOWN is latched reversal (B/C2 design)" % _run_label)
	await _joystick_slide(UP)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	var snap_u: Dictionary = _snapshot()
	var vel_u := Vector3(float(snap_u["vel_x"]), 0.0, float(snap_u["vel_z"]))
	var back_latch_dot: float = 0.0
	if vel_u.length() > 0.05 and plateau_vel.length() > 0.05:
		back_latch_dot = vel_u.normalized().dot(plateau_vel.normalized())
	print("SIDECHANGE|%s|UP_back_at_side: latch_dot=%.2f|screen_dot(vs live UP)=%.2f" % [
		_run_label, back_latch_dot, _screen_dot(snap_u, UP)])
	if m == 2:
		_expect(_screen_dot(snap_u, UP) >= 0.90, "%s SIDE_UP_BACK screen-relative (C)" % _run_label)
	elif m != 0:
		_expect(back_latch_dot >= 0.98, "%s SIDE_UP_BACK latched (B/C2)" % _run_label)
	_stop_sampling()
	_report_stats()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


## Continuous 360-degree orbit with a STATIC held thumb (scenarios F/G):
## wish must stay stable, speed must never stall, rear pose restored at end.
func _run_orbit_sweep(m: int, gear_name: String, target_speed: float,
		init_vec: Vector2, init_name: String) -> void:
	_run_label = "%s_%s_%s_SWEEP" % [_mode_letter(m), gear_name, init_name]
	print("-- run %s continuous 360 orbit, thumb static %s --" % [_run_label, init_name])
	if not await _setup_run(m, gear_name, init_vec):
		return
	_start_sampling()
	_joy_pos = _pad.get_global_rect().get_center() + init_vec * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	await _await_steady(target_speed, 90)
	var plateau: Dictionary = _report("SWEEP_PLATEAU_REAR", init_vec, true)
	var wish0 := Vector3(float(plateau["wish_x"]), 0.0, float(plateau["wish_z"]))
	var first_delta: float = wrapf(_player.rotation.y - _yaw0, -PI, PI)
	var dir_sign: float = 1.0 if first_delta >= 0.0 else -1.0
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	var min_speed: float = target_speed
	var max_wish_dev: float = 0.0
	var sensitivity: float = maxf(float(_rig.get("look_sensitivity")), 0.001)
	for _step: int in 36:
		var dx: float = -rad_to_deg(dir_sign * deg_to_rad(10.0)) / sensitivity
		_cam_pos += Vector2(dx, 0.0)
		_drag(CAM_INDEX, _cam_pos, Vector2(dx, 0.0))
		await _physics(1)
		await get_tree().process_frame
		var s: Dictionary = _snapshot()
		min_speed = minf(min_speed, float(s["speed"]))
		var w := Vector3(float(s["wish_x"]), 0.0, float(s["wish_z"]))
		if w.length() > 0.5 and wish0.length() > 0.5:
			var dev: float = rad_to_deg(acos(clampf(
				w.normalized().dot(wish0.normalized()), -1.0, 1.0)))
			max_wish_dev = maxf(max_wish_dev, dev)
	print("SWEEP|%s|min_speed=%.2f|max_wish_dev_deg=%.1f|gate=%s" % [
		_run_label, min_speed, max_wish_dev, str(bool(_player.get("_front_gate")))])
	_expect(min_speed >= 0.7 * target_speed,
		"%s no zero-speed stall during 360 orbit (min %.2f)" % [_run_label, min_speed])
	_expect(max_wish_dev <= 25.0,
		"%s wish stable during 360 orbit (max dev %.1f deg)" % [_run_label, max_wish_dev])
	await _physics(12)
	await _await_steady(target_speed, _settle_cap(target_speed))
	_report("SWEEP_end_REAR", init_vec, true)
	_stop_sampling()
	_report_stats()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


func _run_mid_orbit_change(m: int) -> void:
	_run_label = "%s_WALK_MIDORBIT" % _mode_letter(m)
	print("-- run %s direction change during orbit-back --" % _run_label)
	if not await _setup_run(m, "WALK", RIGHT):
		return
	_start_sampling()
	_joy_pos = _pad.get_global_rect().get_center() + RIGHT * _pad.radius * 0.55
	_touch(_joy_pos, true, JOY_INDEX)
	await _physics(6)
	await _await_steady(2.0, 90)
	_report("MID_PLATEAU_REAR", RIGHT, true)
	var mid_live_target: float = wrapf(_player.rotation.y, -PI, PI)
	var first_delta: float = wrapf(_player.rotation.y - _yaw0, -PI, PI)
	var dir_sign: float = 1.0 if first_delta >= 0.0 else -1.0
	_cam_pos = Vector2(1130.0, 250.0) if first_delta >= 0.0 else Vector2(680.0, 200.0)
	_touch(_cam_pos, true, CAM_INDEX)
	await _physics(4)
	await _orbit_to(mid_live_target, false)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("MID_LIVE_FRONT_RIGHT", RIGHT, true)
	# Orbit halfway back, slide to LEFT mid-orbit, finish orbiting behind.
	var halfway: float = wrapf(_yaw0 + dir_sign * PI * 0.25, -PI, PI)
	await _orbit_to(halfway, false)
	var yaw_before: float = _player.rotation.y
	await _joystick_slide(LEFT)
	var back: bool = await _orbit_to(_yaw0, false)
	_expect(back, "%s orbit-back completed after mid-orbit change" % _run_label)
	await _physics(12)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("MID_REAR_NOW_LEFT", LEFT, true)
	_report_turn("MID_REAR_NOW_LEFT", yaw_before)
	yaw_before = _player.rotation.y
	await _joystick_slide(RIGHT)
	await _await_steady(2.0, _settle_cap(2.0))
	_report("MID_REAR_BACK_RIGHT", RIGHT, true)
	_report_turn("MID_REAR_BACK_RIGHT", yaw_before)
	_stop_sampling()
	_report_stats()
	_touch(_cam_pos, false, CAM_INDEX)
	await _physics(3)
	_touch(_joy_pos, false, JOY_INDEX)
	await _physics(15)


## Phase-2 contract at the player boundary: feed external_direction +
## external_touch_active directly (pad publishing disabled). Keyboard-only
## path is represented by touch_active == false with a zero vector.
func _run_latch_contract(m: int) -> void:
	_run_label = "%s_LATCH_CONTRACT" % _mode_letter(m)
	print("-- run %s latch contract (boundary feed) --" % _run_label)
	_feed_override = true
	if not await _setup_run(m, "WALK", RIGHT):
		_feed_override = false
		return
	_feed_override = true
	var retention_expected: bool = m != 0
	_player.external_touch_active = false
	_player.external_direction = RIGHT
	await _physics(40)
	_expect(bool(_player.get("_move_ref_active")), "%s nonzero feed latches" % _run_label)
	_player.external_direction = Vector2.ZERO
	await _physics(3)
	_expect(not bool(_player.get("_move_ref_active")),
		"%s zero + touch inactive clears latch (keyboard-release semantics)" % _run_label)
	_player.external_touch_active = true
	_player.external_direction = RIGHT
	await _physics(40)
	_expect(bool(_player.get("_move_ref_active")), "%s touch feed latches" % _run_label)
	var recaptures_before: int = int(_player.get("stat_recaptures"))
	_player.external_direction = Vector2.ZERO
	await _physics(12)
	if retention_expected:
		_expect(bool(_player.get("_move_ref_active")),
			"%s zero while touch held KEEPS latch (deadzone centre hold)" % _run_label)
	else:
		_expect(not bool(_player.get("_move_ref_active")),
			"%s A(replica) zero drops latch even while held (production defect B)" % _run_label)
	_player.external_direction = LEFT
	await _physics(12)
	var recaptures_after: int = int(_player.get("stat_recaptures"))
	if retention_expected:
		_expect(recaptures_after == recaptures_before,
			"%s re-emerge opposite does NOT recapture (recaps %d->%d)" % [
				_run_label, recaptures_before, recaptures_after])
	_player.external_touch_active = false
	_player.external_direction = Vector2.ZERO
	await _physics(3)
	_expect(not bool(_player.get("_move_ref_active")),
		"%s actual touch release clears latch" % _run_label)
	_player.external_touch_active = false
	_feed_override = false
	await _physics(5)
	print("CONTRACT|%s|recaptures=%d|mirror_flips=%d|zone_transitions=%d|basis_updates=%d" % [
		_run_label, int(_player.get("stat_recaptures")), int(_player.get("stat_mirror_flips")),
		int(_player.get("stat_zone_transitions")), int(_player.get("stat_basis_updates"))])


# --- setup --------------------------------------------------------------------------

func _setup_run(m: int, gear_name: String, init_vec: Vector2) -> bool:
	_feed_override = false
	if int(_pad.get("_active_touch")) != -1:
		_touch(_joy_pos, false, JOY_INDEX)
	if int(_camctrl.get("_active_touch")) != -1:
		_touch(_cam_pos, false, CAM_INDEX)
	await _physics(10)
	_retention_for_mode(m)
	_player.external_sprint = gear_name == "RUN"
	_player.external_jog = gear_name == "JOG"
	_player.external_direction = Vector2.ZERO
	_player.external_touch_active = false
	_player.velocity = Vector3.ZERO
	var start_x: float = -28.0 if init_vec.x >= 0.0 else 28.0
	if init_vec == UP or init_vec == DOWN:
		start_x = 0.0
	_player.global_position = Vector3(start_x, 1.0, 24.0 if init_vec == UP else 16.0)
	_player.rotation.y = PI
	await _physics(25)
	_rig.call("snap_to_target")
	await _frames(8)
	_yaw0 = float(_rig.get("orbit_yaw"))
	return true


func _retention_for_mode(m: int) -> void:
	var retention: bool = m != 0
	var mode_enum: int = m
	_player.call("configure", mode_enum, retention)


func _start_sampling() -> void:
	_trace.clear()
	_tick = 0
	_sampling = true
	_sampler()


func _stop_sampling() -> void:
	_sampling = false


# --- input drivers --------------------------------------------------------------------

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
		var a0: float = atan2(from_pos.y - centre.y, from_pos.x - centre.x)
		var delta: float = PI if (from_pos.x - centre.x) < 0.0 else -PI
		var radius_px2: float = _pad.radius * 0.55
		for i: int in range(1, 9):
			var ang2: float = a0 + delta * float(i) / 8.0
			var pos3: Vector2 = centre + Vector2(cos(ang2), sin(ang2)) * radius_px2
			_drag(JOY_INDEX, pos3, pos3 - _joy_pos)
			_joy_pos = pos3
			await _physics(1)
		await _physics(2)
		return
	for i: int in range(1, 5):
		var pos: Vector2 = from_pos.lerp(target, float(i) / 4.0)
		_drag(JOY_INDEX, pos, pos - _joy_pos)
		_joy_pos = pos
		await _physics(1)
	await _physics(2)


func _orbit_to(target_yaw: float, track_live_facing: bool) -> bool:
	var sensitivity: float = maxf(float(_rig.get("look_sensitivity")), 0.001)
	for _step: int in 110:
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
	return false


# --- sampling / reporting -------------------------------------------------------------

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
	if cam != null:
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
	var gate_ref_dot := 0.0
	if cam != null:
		to_cam = cam.global_position - _player.global_position
		to_cam.y = 0.0
		if to_cam.length_squared() > 0.0025:
			to_cam = to_cam.normalized()
			var frozen_facing := Vector3(sin(float(_player.get("_mirror_facing_yaw"))), 0.0,
				cos(float(_player.get("_mirror_facing_yaw"))))
			var live_facing := Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
			frozen_dot = frozen_facing.dot(to_cam)
			live_dot = live_facing.dot(to_cam)
			var gate_ref: Vector3 = _player.get("_gate_ref_facing") as Vector3
			gate_ref_dot = gate_ref.dot(to_cam) if gate_ref != Vector3.ZERO else 0.0
	var wish: Vector3 = _player.get("last_wish") as Vector3
	var vel := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed: float = vel.length()
	var vel_dir: Vector3 = vel / speed if speed > 0.05 else Vector3.ZERO
	var facing := Vector3(sin(_player.rotation.y), 0.0, cos(_player.rotation.y))
	var move_right: Vector3 = _player.get("_move_right") as Vector3
	var move_fwd: Vector3 = _player.get("_move_fwd") as Vector3
	return {
		"run": _run_label, "tick": _tick,
		"orbit_yaw_deg": rad_to_deg(float(_rig.get("orbit_yaw"))),
		"root_yaw_deg": rad_to_deg(_player.rotation.y),
		"mirror_facing_yaw_deg": rad_to_deg(float(_player.get("_mirror_facing_yaw"))),
		"mirrored": bool(_player.get("_pad_x_mirrored")),
		"front_zone": bool(_player.get("_front_zone")),
		"front_gate": bool(_player.get("_front_gate")),
		"gate_ref_dot": gate_ref_dot,
		"gate_exit_hold": int(_player.get("_gate_exit_hold")),
		"basis_source": "base" if move_right == (_player.get("_base_right") as Vector3) else "adopted",
		"move_active": bool(_player.get("_move_ref_active")),
		"move_right_x": move_right.x, "move_right_z": move_right.z,
		"move_fwd_x": move_fwd.x, "move_fwd_z": move_fwd.z,
		"frozen_dot": frozen_dot, "live_dot": live_dot,
		"pad_x": _pad.direction().x, "pad_y": _pad.direction().y,
		"touch_active": bool(_player.get("external_touch_active")),
		"wish_x": wish.x, "wish_z": wish.z,
		"vel_x": vel.x, "vel_z": vel.z, "speed": speed,
		"pos_x": _player.global_position.x, "pos_z": _player.global_position.z,
		"camr_x": cam_right.x, "camr_z": cam_right.z,
		"camf_x": cam_fwd.x, "camf_z": cam_fwd.z,
		"vel_dot_right": vel_dir.dot(cam_right), "vel_dot_fwd": vel_dir.dot(cam_fwd),
		"facing_dot_vel": facing.dot(vel_dir),
		"pad_touch": int(_pad.get("_active_touch")),
		"cam_touch": int(_camctrl.get("_active_touch")),
		"recaptures": int(_player.get("stat_recaptures")),
		"mirror_flips": int(_player.get("stat_mirror_flips")),
		"zone_transitions": int(_player.get("stat_zone_transitions")),
		"basis_updates": int(_player.get("stat_basis_updates")),
	}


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
	print("PROBE|%s|%s|orbit=%.1f|root_yaw=%.1f(%s)|mirrored=%s|zone=%s|gate=%s|frozen_dot=%.2f|live_dot=%.2f|pad_touch=%s|cam_touch=%s|touch_active=%s|pad=(%.2f,%.2f)|wish=(%.2f,%.2f)|vel=(%.2f,%.2f)|speed=%.2f|vel_screen(R=%.2f,F=%.2f)|screen_dot=%.2f|facing_dot_vel=%.2f|pos=(%.1f,%.1f)" % [
		_run_label, phase, float(snap["orbit_yaw_deg"]), float(snap["root_yaw_deg"]),
		_compass(float(snap["root_yaw_deg"])), str(bool(snap["mirrored"])),
		str(bool(snap["front_zone"])), str(bool(snap["front_gate"])),
		float(snap["frozen_dot"]), float(snap["live_dot"]),
		str(snap["pad_touch"]), str(snap["cam_touch"]), str(bool(snap["touch_active"])),
		float(snap["pad_x"]), float(snap["pad_y"]), float(snap["wish_x"]), float(snap["wish_z"]),
		float(snap["vel_x"]), float(snap["vel_z"]), float(snap["speed"]),
		float(snap["vel_dot_right"]), float(snap["vel_dot_fwd"]), dot,
		float(snap["facing_dot_vel"]), float(snap["pos_x"]), float(snap["pos_z"])])
	if check:
		_expect(dot >= 0.90, "%s %s: screen-relative travel (dot %.2f)" % [_run_label, phase, dot])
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


func _report_stats() -> void:
	var pad_bad := 0
	var cam_bad := 0
	var cam_seen := false
	var latch_gaps := 0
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
			latch_gaps += 1
	print("STATS|%s|samples=%d|pad_violations=%d|cam_violations=%d|latch_gaps=%d|recaptures=%d|mirror_flips=%d|zone_transitions=%d|basis_updates=%d" % [
		_run_label, _trace.size(), pad_bad, cam_bad, latch_gaps,
		int(_player.get("stat_recaptures")), int(_player.get("stat_mirror_flips")),
		int(_player.get("stat_zone_transitions")), int(_player.get("stat_basis_updates"))])
	_expect(pad_bad <= 2, "%s integrity: joystick held throughout (bad=%d)" % [_run_label, pad_bad])
	_expect(not cam_seen or cam_bad <= 2,
		"%s integrity: camera finger held during orbit legs (bad=%d)" % [_run_label, cam_bad])


# --- helpers --------------------------------------------------------------------------------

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
	var save_ok: bool = true
	if _save != null:
		save_ok = _save.finish()
	print("== arch prototype: %d check(s), %d failure(s), save_ok=%s ==" % [
		_checks, _failures, str(save_ok)])
	if _failures == 0 and save_ok:
		print("RESULT: PASS")
		get_tree().quit(0)
		return
	print("RESULT: FAIL (see FAIL lines; mode A failures are the known baseline defects)")
	get_tree().quit(1)
