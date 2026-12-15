class_name PrototypeTwoFingerPlayer
extends CharacterBody3D
## DIAGNOSTIC PROTOTYPE ONLY (design gate, not production). Movement-mapping
## architectures A/B/C under evaluation for the continuous two-finger defect:
##   A: frozen onset basis + frozen-facing mirror-x (replica of current
##      production Player3D, including centre-cross latch drop when
##      retention_enabled == false).
##   B: frozen basis outside the front zone; LIVE facing classification and
##      LIVE camera basis inside the front zone; touch-active latch retention.
##   C: orbit-freeze + live catch-up: basis follows the live camera whenever
##      the camera is still or the thumb direction changes; held while the
##      camera orbits with a static thumb; touch-active latch retention.
##   C2: conditional front-mirror revision of C. Frozen onset basis in
##      rear/side (catch-up NEVER activates there). A latched front gate
##      (enter: live facing . to_camera >= 0.50; the classification reference
##      then LOCKS to the entry facing, so _face() turning the character
##      cannot exit/re-enter it; exit: locked ref . to_camera <= -0.15,
##      restoring the onset basis). Live-basis catch-up only when the gate
##      is active AND the orbit is idle >= 3 ticks. No thumb-change
##      recapture. Touch-active latch retention as in B/C.
## Speeds/accel/turn constants mirror production Player3D. No animation,
## water, jumping or keyboard merge (keyboard is fed at the
## external_direction boundary with touch_active == false; see harness).

enum Mode { A, B, C, C2, C2A }

const WALK_SPEED: float = 2.0
const JOG_SPEED: float = 3.5
const RUN_SPEED: float = 10.0
const ACCELERATION: float = 18.0
const DECELERATION: float = 36.0
const TURN_LERP: float = 12.0
const GRAVITY: float = 26.0
const MOVING_THRESHOLD: float = 0.35
const FRONT_ENTER_DOT: float = 0.30
const FRONT_EXIT_DOT: float = -0.15
## C2A (Option A comparison): instant exit at this deeper threshold.
const FRONT_EXIT_DOT_A: float = -0.50
## C2 gate entry on live facing (face clearly visible, ~60 degree cone).
const C2_ENTER_DOT: float = 0.50

var mode: Mode = Mode.B
var retention_enabled: bool = true
var external_direction: Vector2 = Vector2.ZERO
## Prototype Phase-2 signal: true while a finger owns the joystick, even when
## the knob is inside the dead zone and direction is zero.
var external_touch_active: bool = false
var external_sprint: bool = false
var external_jog: bool = false

var last_wish: Vector3 = Vector3.ZERO
var last_raw: Vector2 = Vector2.ZERO
var stat_recaptures: int = 0
var stat_mirror_flips: int = 0
var stat_zone_transitions: int = 0
var stat_basis_updates: int = 0

var _move_right: Vector3 = Vector3.RIGHT
var _move_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var _move_ref_active: bool = false
var _mirror_facing_yaw: float = 0.0
var _pad_x_mirrored: bool = false
var _front_zone: bool = false
var _last_nonzero_dir: Vector2 = Vector2.ZERO
var _prev_cam_fwd_yaw: float = 0.0
var _has_prev_cam_yaw: bool = false
var _orbit_idle_ticks: int = 0
var _base_right: Vector3 = Vector3.RIGHT
var _base_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)
var _front_gate: bool = false
var _gate_ref_facing: Vector3 = Vector3.ZERO
var _gate_entry_hold: int = 0
var _gate_exit_hold: int = 0
var _prev_root_yaw: float = 0.0


func configure(new_mode: Mode, retention: bool) -> void:
	mode = new_mode
	retention_enabled = retention
	reset_state()


func reset_state() -> void:
	_move_right = Vector3.RIGHT
	_move_fwd = Vector3(0.0, 0.0, -1.0)
	_move_ref_active = false
	_mirror_facing_yaw = 0.0
	_pad_x_mirrored = false
	_front_zone = false
	_last_nonzero_dir = Vector2.ZERO
	_has_prev_cam_yaw = false
	_orbit_idle_ticks = 0
	_base_right = Vector3.RIGHT
	_base_fwd = Vector3(0.0, 0.0, -1.0)
	_front_gate = false
	_gate_ref_facing = Vector3.ZERO
	_gate_entry_hold = 0
	_gate_exit_hold = 0
	_prev_root_yaw = 0.0
	last_wish = Vector3.ZERO
	last_raw = Vector2.ZERO
	stat_recaptures = 0
	stat_mirror_flips = 0
	stat_zone_transitions = 0
	stat_basis_updates = 0
	velocity = Vector3.ZERO


func _live_basis() -> Array:
	var right := Vector3.RIGHT
	var fwd := Vector3(0.0, 0.0, -1.0)
	if is_inside_tree():
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam != null:
			var r: Vector3 = cam.global_transform.basis.x
			r.y = 0.0
			var f: Vector3 = -cam.global_transform.basis.z
			f.y = 0.0
			if r.length_squared() > 0.0001:
				right = r.normalized()
			if f.length_squared() > 0.0001:
				fwd = f.normalized()
	return [right, fwd]


func _capture_basis() -> void:
	stat_recaptures += 1
	if is_inside_tree():
		_mirror_facing_yaw = global_rotation.y
	_pad_x_mirrored = false
	var basis: Array = _live_basis()
	_move_right = basis[0] as Vector3
	_move_fwd = basis[1] as Vector3
	if mode == Mode.C2 or mode == Mode.C2A:
		_base_right = _move_right
		_base_fwd = _move_fwd


func _to_camera() -> Vector3:
	if not is_inside_tree():
		return Vector3.ZERO
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return Vector3.ZERO
	var to_cam: Vector3 = cam.global_position - global_position
	to_cam.y = 0.0
	if to_cam.length_squared() < 0.0025:
		return Vector3.ZERO
	return to_cam.normalized()


func _update_mirror_frozen() -> void:
	# Production A: frozen onset facing vs live camera position.
	var to_cam: Vector3 = _to_camera()
	if to_cam == Vector3.ZERO:
		return
	var facing := Vector3(sin(_mirror_facing_yaw), 0.0, cos(_mirror_facing_yaw))
	var dot: float = facing.dot(to_cam)
	var was: bool = _pad_x_mirrored
	if _pad_x_mirrored:
		if dot <= FRONT_EXIT_DOT:
			_pad_x_mirrored = false
	elif dot >= FRONT_ENTER_DOT:
		_pad_x_mirrored = true
	if _pad_x_mirrored != was:
		stat_mirror_flips += 1


func _update_front_zone_live() -> void:
	# B: live root facing vs live camera position.
	var to_cam: Vector3 = _to_camera()
	if to_cam == Vector3.ZERO:
		return
	var facing := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	var dot: float = facing.dot(to_cam)
	var was: bool = _front_zone
	if _front_zone:
		if dot <= FRONT_EXIT_DOT:
			_front_zone = false
	elif dot >= FRONT_ENTER_DOT:
		_front_zone = true
	if _front_zone != was:
		stat_zone_transitions += 1


func _update_orbit_freeze_basis(raw: Vector2) -> void:
	# C: live basis when the camera is still or the thumb direction changed;
	# frozen while the camera orbits under a static thumb.
	var basis: Array = _live_basis()
	var live_right: Vector3 = basis[0] as Vector3
	var live_fwd: Vector3 = basis[1] as Vector3
	var cam_fwd_yaw: float = atan2(live_fwd.x, live_fwd.z)
	var orbit_moving: bool = false
	if _has_prev_cam_yaw:
		var dyaw: float = absf(wrapf(cam_fwd_yaw - _prev_cam_fwd_yaw, -PI, PI))
		orbit_moving = dyaw > deg_to_rad(0.05)
	_prev_cam_fwd_yaw = cam_fwd_yaw
	_has_prev_cam_yaw = true
	if orbit_moving:
		_orbit_idle_ticks = 0
	else:
		_orbit_idle_ticks += 1
	var thumb_changed: bool = _last_nonzero_dir != Vector2.ZERO \
		and raw.dot(_last_nonzero_dir) < 0.985
	# Catch up only after the orbit has been still for 3 physics ticks (the
	# rig places the camera in _process, so a single idle tick can be a
	# one-tick placement lag artifact rather than a stopped orbit).
	if _orbit_idle_ticks >= 3 or thumb_changed:
		if _move_right != live_right or _move_fwd != live_fwd:
			stat_basis_updates += 1
		_move_right = live_right
		_move_fwd = live_fwd
	if raw.length_squared() > 0.0:
		_last_nonzero_dir = raw


## C2: latched front gate. Entry reads the LIVE facing once; the reference
## then locks, so classification no longer depends on the rotating character.
## Exit (locked ref vs live camera) restores the onset basis. Live-basis
## catch-up only while the gate is active and the orbit is idle.
func _update_c2(raw: Vector2) -> void:
	var to_cam: Vector3 = _to_camera()
	if to_cam != Vector3.ZERO:
		if _front_gate:
			# Option B (C2): exit only after the locked-ref dot stays at/below
			# the exit threshold for 6 consecutive ticks (pivot-lag transients
			# near perpendicular poses must not flip the basis mid-hold).
			# Option A (C2A): instant exit at the deeper -0.50 threshold.
			var exit_dot: float = FRONT_EXIT_DOT_A if mode == Mode.C2A else FRONT_EXIT_DOT
			var exit_needed: int = 1 if mode == Mode.C2A else 6
			if _gate_ref_facing.dot(to_cam) <= exit_dot:
				_gate_exit_hold += 1
				if _gate_exit_hold >= exit_needed:
					_front_gate = false
					_gate_exit_hold = 0
					stat_zone_transitions += 1
					_move_right = _base_right
					_move_fwd = _base_fwd
					stat_basis_updates += 1
			else:
				_gate_exit_hold = 0
		else:
			# Entry requires a STABLE front pose: dot condition sustained for
			# 6 ticks while the root yaw is barely turning. A U-turn whose
			# swing merely passes the camera (e.g. reversing at a side stop)
			# has high facing angular velocity and can never arm the gate.
			var live_facing := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
			var facing_rate: float = absf(wrapf(rotation.y - _prev_root_yaw, -PI, PI))
			if live_facing.dot(to_cam) >= C2_ENTER_DOT \
					and facing_rate < deg_to_rad(1.0):
				_gate_entry_hold += 1
			else:
				_gate_entry_hold = 0
			if _gate_entry_hold >= 6:
				_front_gate = true
				_gate_ref_facing = live_facing
				_gate_entry_hold = 0
				stat_zone_transitions += 1
	_prev_root_yaw = rotation.y
	var basis: Array = _live_basis()
	var live_right: Vector3 = basis[0] as Vector3
	var live_fwd: Vector3 = basis[1] as Vector3
	var cam_fwd_yaw: float = atan2(live_fwd.x, live_fwd.z)
	var orbit_moving: bool = false
	if _has_prev_cam_yaw:
		var dyaw: float = absf(wrapf(cam_fwd_yaw - _prev_cam_fwd_yaw, -PI, PI))
		orbit_moving = dyaw > deg_to_rad(0.05)
	_prev_cam_fwd_yaw = cam_fwd_yaw
	_has_prev_cam_yaw = true
	if orbit_moving:
		_orbit_idle_ticks = 0
	else:
		_orbit_idle_ticks += 1
	if _front_gate and _orbit_idle_ticks >= 3:
		if _move_right != live_right or _move_fwd != live_fwd:
			stat_basis_updates += 1
		_move_right = live_right
		_move_fwd = live_fwd
	if raw.length_squared() > 0.0:
		_last_nonzero_dir = raw


func _physics_process(delta: float) -> void:
	var raw: Vector2 = external_direction
	if raw.length_squared() > 0.0:
		raw = raw.normalized()
	last_raw = raw
	var p: Vector2 = raw
	if mode == Mode.A and _pad_x_mirrored:
		p.x = -p.x
	var wish := Vector3.ZERO
	var want_move: bool = p.length_squared() > MOVING_THRESHOLD * MOVING_THRESHOLD
	if not want_move:
		var hold_latch: bool = retention_enabled and external_touch_active and _move_ref_active
		if not hold_latch:
			_move_ref_active = false
			_pad_x_mirrored = false
			_front_zone = false
			_front_gate = false
			_gate_entry_hold = 0
			_gate_exit_hold = 0
	else:
		if not _move_ref_active:
			_capture_basis()
			_move_ref_active = true
		match mode:
			Mode.A:
				_update_mirror_frozen()
				wish = _move_right * p.x - _move_fwd * p.y
			Mode.B:
				_update_front_zone_live()
				if _front_zone:
					var live: Array = _live_basis()
					wish = (live[0] as Vector3) * raw.x - (live[1] as Vector3) * raw.y
				else:
					wish = _move_right * raw.x - _move_fwd * raw.y
			Mode.C:
				_update_orbit_freeze_basis(raw)
				wish = _move_right * raw.x - _move_fwd * raw.y
			Mode.C2, Mode.C2A:
				_update_c2(raw)
				wish = _move_right * raw.x - _move_fwd * raw.y
		if wish.length_squared() > 1.0:
			wish = wish.normalized()
	last_wish = wish
	var target_speed: float = RUN_SPEED if external_sprint else (
		JOG_SPEED if external_jog else WALK_SPEED)
	var target: Vector3 = wish * target_speed
	var accel: float = ACCELERATION if wish.length_squared() > 0.0 else DECELERATION
	velocity.x = move_toward(velocity.x, target.x, accel * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * delta)
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if wish.length_squared() > 0.01:
		var target_yaw: float = atan2(wish.x, wish.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, TURN_LERP * delta))


func planar_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
