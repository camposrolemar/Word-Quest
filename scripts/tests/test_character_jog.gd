extends Node3D
## TEST-ONLY. Verifies the optional jog gear (`WalkJog`, 3.5 m/s) on the production Boy and Girl.
##
## WHAT THIS PROVES, per character and through the real physics path:
##   * the jog clip exists, was authored for this rig, and its IK solve and replay are contact-clean;
##   * the clip is a *jog* and not a walk or a sprint: duty below 0.5, so the cycle has a flight
##     phase, while the stance still travels at exactly the gear's speed;
##   * at the gear's speed the clip plays at 1x and the planted foot stands still in the world;
##   * the gears hand over at the midpoints (walk -> jog 2.75, jog -> sprint 6.75) in both
##     directions, and the slow walk still hands over at 1.6;
##   * the desktop ALT binding reaches the same path, and ALT beats CTRL;
##   * a jump still works while jogging;
##   * the travel walk is untouched: still `Walk`, still authored at 2.0 m/s.
##
## WHAT THIS DOES NOT PROVE
##   A real Android digitiser or a real keyboard (the ALT key is synthesised through the Input
##   singleton, the same way the walk-state suite drives SHIFT and CTRL), GPU rendering, or frame
##   rate. Foot contact is measured from ankle geometry, not from the mesh.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 6000 \
##     scenes/ui/test_character_jog_harness.tscn

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const PHYSICS_FPS: int = 30
const SETTLE_FRAMES: int = 24
const RAMP_FRAMES: int = 60
const SLIP_FRAMES: int = 90
const TRANSITION_WATCH: int = 45
## Same contact definition the walk suites use, so the numbers are comparable.
const PLANT_BAND: float = 0.035
const SPEED_TOLERANCE: float = 0.15
const PLAYBACK_TOLERANCE: float = 0.10
const SOLVE_TOLERANCE: float = 0.005
## The authored cycle this gear implies: JOG_STRIDE / (JOG_DUTY * JOG_SPEED) = 0.589 s.
const EXPECTED_CYCLE: float = 0.66 / (0.32 * 3.5)
const CYCLE_TOLERANCE: float = 0.06
## A jog keeps a foot down for well under half the cycle, and the contact band the measurement uses
## sits inside the authored stance (the roll lift at heel strike and toe-off is outside it), so the
## measured plant lands below the 0.32 duty. Below 0.18 it would be a hop; above 0.42 it is a walk.
const PLANT_MIN: float = 0.18
const PLANT_MAX: float = 0.42
## 1 - 2 * plant: the share of the cycle with neither foot down. The authored value is 0.36.
const FLIGHT_MIN: float = 0.15
const LIFT_MIN: float = 0.07
const KNEE_RANGE_MIN: float = 25.0
const SLIP_MEDIAN_MAX: float = 0.50
const SLIP_P90_MAX: float = 1.50
## One frame of the 18 m/s^2 ramp is 18 / 30 = 0.60 m/s, so the frame on which the clip changes can
## already be that far past the hand-over threshold. The threshold itself is continuous; only the
## sampling is coarse.
const SPEED_SWITCH_TOLERANCE: float = 0.70

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	Engine.physics_ticks_per_second = PHYSICS_FPS
	Engine.max_fps = PHYSICS_FPS
	await get_tree().process_frame
	print("== jog verification: WalkJog %.1f m/s between the travel walk and the sprint ==" % [
		Player3D.JOG_SPEED,
	])
	for entry: Dictionary in [
		{
			"id": "boy",
			"label": "BOY",
			"skin": "kenney_school_boy_v2",
			"hair": "",
			"skirt": false,
		},
		{
			"id": "girl",
			"label": "GIRL",
			"skin": "kenney_school_girl_v2",
			"hair": "girl_long",
			"skirt": true,
		},
	]:
		await _run_character(entry)
	_report()


func _run_character(entry: Dictionary) -> void:
	var label: String = str(entry["label"])
	print("")
	print("---- %s ----" % label)
	var holder: Node3D = Node3D.new()
	holder.name = "Holder_%s" % label
	add_child(holder)
	_build_floor(holder)
	var player: CharacterBody3D = PLAYER_SCRIPT.new() as CharacterBody3D
	_check(player != null, "%s: the production Player3D instantiates" % label)
	if player == null:
		return
	VillageWorld.configure_avatar(player, str(entry["id"]))
	player.control_enabled = false
	player.simulate_physics = true
	player.analyze_gait = true
	player.position = Vector3(0.0, 1.2, 0.0)
	_add_capsule(player)
	holder.add_child(player)
	await _physics_frames(SETTLE_FRAMES)
	_check(player.is_on_floor(), "%s: stands on the ground before jogging" % label)
	_check(player.skin_key == str(entry["skin"]),
		"%s: uses its own skin (%s)" % [label, player.skin_key])
	var skeleton: Skeleton3D = player._skeleton
	_check(skeleton != null and skeleton.get_bone_count() == 58,
		"%s: keeps the shared 58-bone rig" % label)
	if skeleton == null:
		_check(false, "%s: no skeleton to verify" % label)
		holder.queue_free()
		await get_tree().process_frame
		return

	# --- the clip itself --------------------------------------------------------
	var jog_clip: String = player.jog_clip()
	_check(jog_clip == Player3D.JOG_CLIP_NAME,
		"%s: resolves the authored jog (%s)" % [label, jog_clip])
	_check(player.walk_clip() == "Walk",
		"%s: the travel walk is still the authored Walk (%s)" % [label, player.walk_clip()])
	if jog_clip == "":
		holder.queue_free()
		await get_tree().process_frame
		return
	var authored_report: Dictionary = player.jog_authoring()
	_check(not authored_report.is_empty(), "%s: the jog authoring pass reported" % label)
	if not authored_report.is_empty():
		var stride: float = float(authored_report.get("stride", 0.0))
		var cycle: float = float(authored_report.get("cycle", 0.0))
		var cadence: float = float(authored_report.get("cadence", 0.0))
		var bob: float = float(authored_report.get("bob", 0.0))
		var reach: float = float(authored_report.get("reach", 0.0))
		print("   %s: authored stride=%.3f m cycle=%.3f s cadence=%.2f steps/s bob=%.3f m reach=%.0f%%" % [
			label, stride, cycle, cadence, bob, reach * 100.0,
		])
		_check(absf(stride - Player3D.JOG_STRIDE) <= 0.06,
			"%s: jog stance is %.3f m (asked for %.2f)" % [
				label, stride, Player3D.JOG_STRIDE,
			])
		_check(absf(cycle - EXPECTED_CYCLE) <= CYCLE_TOLERANCE,
			"%s: jog cycle is %.3f s (duty %.2f at %.1f m/s)" % [
				label, cycle, Player3D.JOG_DUTY, Player3D.JOG_SPEED,
			])
		_check(cadence >= 2.8 and cadence <= 3.9,
			"%s: jog cadence is %.2f steps/s (a jog, not a scurry)" % [label, cadence])
		# A walk at this speed with the same step would be 2*0.66/3.5 = 5.3 steps/s. The duty is
		# what buys the difference, so it is checked rather than assumed.
		_check(cadence < 2.0 * float(Player3D.JOG_SPEED) / Player3D.JOG_STRIDE - 0.5,
			"%s: duty %.2f keeps the jog well under the walk-shaped cadence" % [
				label, Player3D.JOG_DUTY,
			])
		_check(bob <= 0.16,
			"%s: pelvis travel is %.3f m (a run's bob, not a hop)" % [label, bob])
		_check(reach <= 1.0,
			"%s: contact pose uses %.0f%% of the leg" % [label, reach * 100.0])
		_check(float(authored_report.get("error", INF)) <= SOLVE_TOLERANCE,
			"%s: jog leg solve error %.4f m" % [
				label, float(authored_report.get("error", INF)),
			])
		_check(float(authored_report.get("replay_error", INF)) <= SOLVE_TOLERANCE,
			"%s: jog replay ankle error %.4f m" % [
				label, float(authored_report.get("replay_error", INF)),
			])
		_check(float(authored_report.get("replay_hips", INF)) <= SOLVE_TOLERANCE,
			"%s: jog replay pelvis error %.4f m" % [
				label, float(authored_report.get("replay_hips", INF)),
			])
		_check(float(authored_report.get("replay_toe", 0.0)) >= -SOLVE_TOLERANCE,
			"%s: jog toe never leaves the floor (min %.4f m)" % [
				label, float(authored_report.get("replay_toe", 0.0)),
			])
	var profile: Dictionary = player.authored_profile(jog_clip)
	_check(not profile.is_empty(), "%s: the jog clip has a measured profile" % label)
	if not profile.is_empty():
		var plant: float = float(profile.get("plant", 0.0))
		var flight: float = 1.0 - plant * 2.0
		print("   %s: measured speed=%.3f stride=%.3f plant=%.0f%% flight=%.0f%% lift=%.3f" % [
			label, float(profile.get("speed", 0.0)), float(profile.get("stride", 0.0)),
			plant * 100.0, flight * 100.0, float(profile.get("lift", 0.0)),
		])
		_check(absf(float(profile.get("speed", 0.0)) - Player3D.JOG_SPEED) <= 0.20,
			"%s: jog clip is authored for %.1f m/s (measured %.2f)" % [
				label, Player3D.JOG_SPEED, float(profile.get("speed", 0.0)),
			])
		_check(float(profile.get("stride", 0.0)) >= 0.58
				and float(profile.get("stride", 0.0)) <= 0.74,
			"%s: jog step is %.3f m (inside the rig's reach)" % [
				label, float(profile.get("stride", 0.0)),
			])
		_check(plant >= PLANT_MIN and plant <= PLANT_MAX,
			"%s: each foot is down %.0f%% of the cycle" % [label, plant * 100.0])
		_check(flight >= FLIGHT_MIN,
			"%s: %.0f%% of the cycle is a flight phase (a jog, not a walk)" % [
				label, flight * 100.0,
			])
		_check(float(profile.get("lift", 0.0)) >= LIFT_MIN,
			"%s: jog lifts each ankle %.3f m clear" % [
				label, float(profile.get("lift", 0.0)),
			])
	_check(player.knee_flexion(jog_clip) >= KNEE_RANGE_MIN,
		"%s: jog knee bends through %.0f deg" % [label, player.knee_flexion(jog_clip)])

	# --- drive the real gear ----------------------------------------------------
	player.external_walk = false
	player.external_sprint = false
	player.external_jog = true
	player.external_direction = Vector2(0.0, -1.0)
	player.camera_yaw = 0.0
	await _physics_frames(RAMP_FRAMES)
	_check(player.current_clip() == jog_clip,
		"%s: jog gear plays the jog clip (%s)" % [label, player.current_clip()])
	var speed: float = player.planar_speed()
	_check(absf(speed - Player3D.JOG_SPEED) <= SPEED_TOLERANCE,
		"%s: jog gear covers %.2f m/s" % [label, speed])
	var anim: AnimationPlayer = player._animation_player
	_check(anim != null and anim.is_playing(), "%s: the jog clip is playing" % label)
	var authored: float = float(profile.get("speed", 0.0))
	var playback: float = player.speed_scale()
	var contact_speed: float = authored * playback
	print("   %s: clip=%s speed=%.2f m/s playback=%.3fx authored=%.3f contact=%.3f cycle=%.3f s" % [
		label, player.current_clip(), speed, playback, authored, contact_speed,
		player.cycle_seconds(),
	])
	_check(absf(contact_speed - speed) <= SPEED_TOLERANCE,
		"%s: jog planted foot matches ground speed (slide %.3f m/s)" % [
			label, absf(contact_speed - speed),
		])
	_check(absf(playback - 1.0) <= PLAYBACK_TOLERANCE,
		"%s: jog clip plays at its authored rate (%.2fx)" % [label, playback])
	_check(absf(player.cycle_seconds() - EXPECTED_CYCLE) <= CYCLE_TOLERANCE,
		"%s: jog cycle is %.3f s at %0.2f m/s" % [label, player.cycle_seconds(), speed])

	await _probe_slip(label, player)
	await _transition_down_and_up(label, player, jog_clip)
	await _transition_to_sprint(label, player, jog_clip)
	await _transition_to_stroll(label, player)
	await _test_desktop_alt(label, player, jog_clip)
	await _test_jump_while_jogging(label, player)
	holder.queue_free()
	await get_tree().process_frame


## Planted-foot slip: an ankle inside the contact band has to stand still in the world. This is the
## same definition the walk suites use, applied to the jog's shorter, faster stance.
func _probe_slip(label: String, player: CharacterBody3D) -> void:
	var track: Array = [[], []]
	var speeds: Array[float] = []
	for _frame: int in SLIP_FRAMES:
		await get_tree().physics_frame
		speeds.append(player.planar_speed())
		var feet: Array[Vector3] = player.foot_world_positions()
		for side: int in 2:
			(track[side] as Array).append(feet[side])
	var delta: float = 1.0 / float(Engine.physics_ticks_per_second)
	var slips: Array[float] = []
	for side: int in 2:
		var points: Array = track[side]
		var lowest: float = INF
		for point: Vector3 in points:
			lowest = minf(lowest, point.y)
		var contact: Array[bool] = []
		for point: Vector3 in points:
			contact.append(point.y - lowest <= PLANT_BAND)
		# Only the interior of a contact run counts. The first and last frames of a stance are the
		# heel strike and the toe-off, where the shoe is legitimately rolling on its heel or its
		# toe; counting those pairs reports a rolling foot as a sliding one. Every interior pair
		# of a stance is a frame where the whole shoe is flat and must not move in the world.
		for index: int in range(1, points.size() - 2):
			if not (contact[index - 1] and contact[index] and contact[index + 1]):
				continue
			var here: Vector3 = points[index]
			var next: Vector3 = points[index + 1]
			slips.append(Vector2(next.x - here.x, next.z - here.z).length() / delta)
	_check(slips.size() >= 8,
		"%s: the jog plants often enough to measure slip (%d sample(s))" % [
			label, slips.size(),
		])
	if slips.is_empty():
		return
	slips.sort()
	var median: float = slips[slips.size() / 2]
	var p90: float = slips[mini(slips.size() - 1, int(float(slips.size()) * 0.9))]
	var mean_speed: float = 0.0
	for value: float in speeds:
		mean_speed += value
	mean_speed /= float(maxi(speeds.size(), 1))
	print("   %s: slip median=%.2f p90=%.2f max=%.2f m/s at %.2f m/s ground" % [
		label, median, p90, slips[slips.size() - 1], mean_speed,
	])
	_check(median <= SLIP_MEDIAN_MAX,
		"%s: median planted-foot slip is %.2f m/s" % [label, median])
	_check(p90 <= SLIP_P90_MAX,
		"%s: 90th-percentile planted-foot slip is %.2f m/s" % [label, p90])


## --- A: jog -> walk -> jog, both directions -------------------------------

func _transition_down_and_up(label: String, player: CharacterBody3D, jog_clip: String) -> void:
	player.external_jog = false
	var down_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == player.walk_clip():
			down_speed = player.planar_speed()
			break
	_check(down_speed >= 0.0, "%s: releasing JOG returns to the travel walk" % label)
	_check(absf(down_speed - Player3D.WALK_TO_JOG_SPEED) <= SPEED_SWITCH_TOLERANCE,
		"%s: jog -> walk hand-over happens at %.2f m/s" % [label, down_speed])
	await _physics_frames(25)
	_check(absf(player.planar_speed() - Player3D.WALK_SPEED) <= SPEED_TOLERANCE,
		"%s: the travel walk still settles at %.2f m/s" % [
			label, player.planar_speed(),
		])
	_check(absf(player.speed_scale() - 1.0) <= PLAYBACK_TOLERANCE,
		"%s: the untouched Walk still plays at %.2fx" % [label, player.speed_scale()])

	player.external_jog = true
	var up_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == jog_clip:
			up_speed = player.planar_speed()
			break
	_check(up_speed >= 0.0, "%s: JOG climbs back into the jog clip" % label)
	_check(absf(up_speed - Player3D.WALK_TO_JOG_SPEED) <= SPEED_SWITCH_TOLERANCE,
		"%s: walk -> jog hand-over happens at %.2f m/s" % [label, up_speed])


## --- B: jog -> sprint -> jog ----------------------------------------------

func _transition_to_sprint(label: String, player: CharacterBody3D, jog_clip: String) -> void:
	player.external_sprint = true
	var up_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == player.run_clip():
			up_speed = player.planar_speed()
			break
	_check(up_speed >= 0.0, "%s: sprint reaches the run clip through the jog" % label)
	_check(absf(up_speed - Player3D.JOG_TO_SPRINT_SPEED) <= SPEED_SWITCH_TOLERANCE,
		"%s: jog -> sprint hand-over happens at %.2f m/s" % [label, up_speed])
	await _physics_frames(25)
	_check(absf(player.planar_speed() - Player3D.RUN_SPEED) <= SPEED_TOLERANCE,
		"%s: sprint still settles at %.2f m/s" % [label, player.planar_speed()])
	player.external_sprint = false
	var down_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == jog_clip:
			down_speed = player.planar_speed()
			break
	_check(down_speed >= 0.0, "%s: releasing sprint drops into the jog" % label)
	_check(absf(down_speed - Player3D.JOG_TO_SPRINT_SPEED) <= SPEED_SWITCH_TOLERANCE,
		"%s: sprint -> jog hand-over happens at %.2f m/s" % [label, down_speed])


## --- C: jog -> walk -> slow walk -> idle ------------------------------------

func _transition_to_stroll(label: String, player: CharacterBody3D) -> void:
	player.external_jog = false
	await _physics_frames(20)
	player.external_walk = true
	var slow_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == player.stroll_clip():
			slow_speed = player.planar_speed()
			break
	_check(slow_speed >= 0.0, "%s: the slow walk still takes over from the walk" % label)
	_check(absf(slow_speed - 1.6) <= SPEED_SWITCH_TOLERANCE,
		"%s: walk -> slow hand-over still happens at %.2f m/s" % [label, slow_speed])
	await _physics_frames(20)
	_check(absf(player.planar_speed() - Player3D.STROLL_SPEED) <= SPEED_TOLERANCE,
		"%s: the slow walk still settles at %.2f m/s" % [label, player.planar_speed()])
	player.external_walk = false
	player.external_direction = Vector2.ZERO
	await _physics_frames(25)
	_check(player.current_clip() == player._find_clip(Player3D.IDLE_CLIPS),
		"%s: releasing everything still returns to idle (%s)" % [
			label, player.current_clip(),
		])
	_check(player.planar_speed() < 0.10,
		"%s: comes to rest (%.3f m/s)" % [label, player.planar_speed()])


## --- D: the desktop binding ------------------------------------------------

func _test_desktop_alt(label: String, player: CharacterBody3D, jog_clip: String) -> void:
	player.external_walk = false
	player.external_jog = false
	player.external_sprint = false
	player.external_direction = Vector2(0.0, -1.0)
	await _physics_frames(40)
	_key_event(KEY_ALT, true)
	var alt_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == jog_clip:
			alt_speed = player.planar_speed()
			break
	_check(Input.is_physical_key_pressed(KEY_ALT),
		"%s: synthetic ALT reaches Input.is_physical_key_pressed" % label)
	_check(alt_speed >= 0.0,
		"%s: holding ALT jogs (%s at %.2f m/s)" % [label, player.current_clip(), alt_speed])
	await _physics_frames(25)
	_check(absf(player.planar_speed() - Player3D.JOG_SPEED) <= SPEED_TOLERANCE,
		"%s: ALT settles the avatar at %.2f m/s" % [label, player.planar_speed()])
	# ALT beats CTRL, exactly as SHIFT beats CTRL.
	_key_event(KEY_CTRL, true)
	await _physics_frames(20)
	_check(player.current_clip() == jog_clip,
		"%s: ALT overrides CTRL and keeps jogging (%s)" % [label, player.current_clip()])
	_key_event(KEY_ALT, false)
	await _physics_frames(30)
	_check(player.current_clip() == player.stroll_clip(),
		"%s: releasing ALT hands the stroll back to the held CTRL (%s)" % [
			label, player.current_clip(),
		])
	_key_event(KEY_CTRL, false)
	await _physics_frames(30)
	_check(player.current_clip() == player.walk_clip(),
		"%s: releasing CTRL returns to the travel walk" % label)


## --- E: jumping is untouched ------------------------------------------------

func _test_jump_while_jogging(label: String, player: CharacterBody3D) -> void:
	player.external_jog = true
	player.external_direction = Vector2(0.0, -1.0)
	await _physics_frames(30)
	var jumps_before: int = player.jump_count()
	# `request_jump()` is gated on `control_enabled` -- the HUD hands the avatar's controls back to
	# the learner only while the village owns the screen -- so the test has to stand in for the HUD.
	# The direction is still driven through `external_direction`, which `_read_direction` reads
	# whatever this flag says, so the jog itself does not change.
	player.control_enabled = true
	player.request_jump()
	await _physics_frames(3)
	_check(player.is_airborne(), "%s: a jump still leaves the ground while jogging" % label)
	await _physics_frames(60)
	_check(player.is_on_floor(), "%s: the jogging avatar still lands" % label)
	_check(player.jump_count() == jumps_before + 1,
		"%s: exactly one jump was taken (%d)" % [label, player.jump_count() - jumps_before])
	player.control_enabled = false
	player.external_jog = false
	player.external_direction = Vector2.ZERO
	await _physics_frames(30)


# --- helpers ------------------------------------------------------------------

func _physics_frames(count: int) -> void:
	for _step: int in count:
		await get_tree().physics_frame


func _build_floor(parent: Node3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Floor"
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	collision.shape = box
	collision.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(collision)
	parent.add_child(body)


func _add_capsule(player: CharacterBody3D) -> void:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = capsule
	player.add_child(shape)


func _key_event(keycode: int, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	event.echo = false
	Input.parse_input_event(event)


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _report() -> void:
	print("")
	print("%d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - WalkJog is contact-clean, plays at 1x, and hands over cleanly in both directions.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d jog check(s) failed." % _failures)
	get_tree().quit(1)
