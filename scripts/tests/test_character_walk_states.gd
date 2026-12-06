extends Node3D
## TEST-ONLY. Verifies the dedicated slow walk (`WalkStroll`, 1.2 m/s) and the hand-overs
## between the three movement states, for the production Boy and Girl independently.
##
## This file does not touch the travel walk's own suite. It asks the production controller for the
## slow gait, drives it through the real physics path, and measures the same things the 120-assertion
## walk test measures: stance and swing, ankle lift, knee bend, arm/leg phase, loop seam, contact,
## planted-foot slip, pose continuity and every state transition.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 5000 \
##     scenes/ui/test_character_walk_states_harness.tscn

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const PHYSICS_FPS: int = 30
const SETTLE_FRAMES: int = 24
const RAMP_FRAMES: int = 45
const SAMPLE_FRAMES: int = 90
const TRANSITION_WATCH: int = 30
## Same contact definition the existing walk test uses, so the two measurements are comparable.
const PLANT_BAND: float = 0.035
const LIFT_MIN: float = 0.08
const PLANT_MIN: float = 0.45
const KNEE_RANGE_MIN: float = 25.0
const STRIDE_MIN: float = 0.50
const STRIDE_MAX: float = 0.60
## At 2.4 steps/s three seconds holds ~7 steps in total, so each foot lands at least three times.
const CONTACT_MIN: int = 3
## Not loosened: these are the same bounds the travel-walk suite uses.
const SLIP_P10_MAX: float = 0.35
const SLIP_MEDIAN_MAX: float = 1.00
const SLIP_TAIL_MAX: float = 2.50
const SPEED_TOLERANCE: float = 0.15
const CONTACT_SPEED_TOLERANCE: float = 0.15
const PLAYBACK_TOLERANCE: float = 0.10
const MAX_FRAME_STEP: float = 95.0
const MAX_CLIP_RATE: float = 4000.0
const MAX_SEAM_DEG: float = 0.05
const HEAD_BOB_MAX: float = 0.08
const HIPS_BOB_MIN: float = 0.004
const HIPS_BOB_MAX: float = 0.10
const KNEE_AHEAD_MIN: float = 0.005
const ARM_LEG_CORRELATION: float = 0.60
## The two hand-over speeds this suite crosses, restated from the production controller: the
## slow/travel switch is the midpoint of the two cruise speeds (1.2 and 2.0 -> 1.6), and
## travel/sprint is (JOG_SPEED + RUN_SPEED) * 0.5 (3.5 and 10.0 -> 6.75). It is no longer
## (WALK_SPEED + RUN_SPEED) * 0.5: the optional jog gear now sits between the two, so a sprint
## from the travel walk passes through the jog at 2.75 and reaches the run clip at 6.75.
const STROLL_TO_JOG: float = 1.6
const JOG_TO_SPRINT: float = 6.75
const SPEED_SWITCH_TOLERANCE: float = 0.35

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	Engine.physics_ticks_per_second = PHYSICS_FPS
	Engine.max_fps = PHYSICS_FPS
	await get_tree().process_frame
	print("== walk-state verification: WalkStroll 1.2 m/s and the three-tier hand-overs ==")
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
	_check(player.is_on_floor(), "%s: stands on the ground before walking" % label)
	_check(player.skin_key == str(entry["skin"]),
		"%s: uses its own skin (%s)" % [label, player.skin_key])
	_check(player.hair_style == str(entry["hair"]),
		"%s: hair layer is %s" % [
			label, "\"%s\"" % player.hair_style if player.hair_style != "" else "off",
		])
	_check(player.wear_skirt == bool(entry["skirt"]),
		"%s: skirt layer is %s" % [label, "on" if player.wear_skirt else "off"])
	var skeleton: Skeleton3D = player._skeleton
	_check(skeleton != null and skeleton.get_bone_count() == 58,
		"%s: keeps the shared 58-bone rig" % label)
	if skeleton == null:
		_check(false, "%s: no skeleton to verify" % label)
		holder.queue_free()
		await get_tree().process_frame
		return
	var idle_clip: String = player._find_clip(Player3D.IDLE_CLIPS)
	var stroll_clip: String = player.stroll_clip()
	var jog_clip: String = player.walk_clip()
	_check(stroll_clip == Player3D.STROLL_CLIP_NAME,
		"%s: resolves the dedicated slow walk (%s)" % [label, stroll_clip])
	_check(jog_clip == "Walk",
		"%s: the travel gait is still the authored Walk (%s)" % [label, jog_clip])
	var forward: Vector3 = _model_forward(skeleton)
	_check(forward.length() > 0.9, "%s: the model's forward axis is measurable" % label)
	if stroll_clip == "":
		holder.queue_free()
		await get_tree().process_frame
		return

	# --- the clip itself, sampled from its own keys --------------------------------
	_verify_clip(label, player, skeleton, stroll_clip, forward)
	var profile: Dictionary = player.authored_profile(stroll_clip)
	_check(not profile.is_empty(), "%s: the slow gait has an authored profile" % label)
	if not profile.is_empty():
		_check(float(profile.get("plant", 0.0)) >= PLANT_MIN,
			"%s: slow gait keeps a foot down for %.0f%% of the cycle" % [
				label, float(profile.get("plant", 0.0)) * 100.0,
			])
		_check(float(profile.get("lift", 0.0)) >= LIFT_MIN,
			"%s: slow gait lifts each ankle %.3f m clear" % [
				label, float(profile.get("lift", 0.0)),
			])
		_check(float(profile.get("stride", 0.0)) >= STRIDE_MIN
				and float(profile.get("stride", 0.0)) <= STRIDE_MAX,
			"%s: slow gait step is %.3f m (within the rig's reach)" % [
				label, float(profile.get("stride", 0.0)),
			])
		_check(absf(float(profile.get("speed", 0.0)) - Player3D.STROLL_SPEED) <= 0.10,
			"%s: slow gait is authored for %.2f m/s (measured %.3f)" % [
				label, Player3D.STROLL_SPEED, float(profile.get("speed", 0.0)),
			])
		_check(player.knee_flexion(stroll_clip) >= KNEE_RANGE_MIN,
			"%s: slow gait knee bends through %.0f deg" % [
				label, player.knee_flexion(stroll_clip),
			])
	var authored_report: Dictionary = player.stroll_authoring()
	_check(not authored_report.is_empty(), "%s: the slow authoring pass reported" % label)
	if not authored_report.is_empty():
		_check(float(authored_report.get("error", INF)) <= 0.005,
			"%s: slow leg solve error %.4f m" % [
				label, float(authored_report.get("error", INF)),
			])
		_check(float(authored_report.get("replay_error", INF)) <= 0.005,
			"%s: slow replay ankle error %.4f m" % [
				label, float(authored_report.get("replay_error", INF)),
			])
		_check(float(authored_report.get("replay_hips", INF)) <= 0.005,
			"%s: slow replay pelvis error %.4f m" % [
				label, float(authored_report.get("replay_hips", INF)),
			])
		_check(float(authored_report.get("replay_toe", 0.0)) >= -0.005,
			"%s: slow toe never leaves the floor (min %.4f m)" % [
				label, float(authored_report.get("replay_toe", 0.0)),
			])

	# --- drive the real 1.2 m/s state ---------------------------------------------
	player.external_walk = true
	player.external_direction = Vector2(0.0, -1.0)
	player.camera_yaw = 0.0
	await _physics_frames(RAMP_FRAMES)
	_check(player.current_clip() == stroll_clip,
		"%s: walk mode plays the slow clip (%s)" % [label, player.current_clip()])
	var speed: float = player.planar_speed()
	_check(absf(speed - Player3D.STROLL_SPEED) <= SPEED_TOLERANCE,
		"%s: walk mode covers %.2f m/s" % [label, speed])
	var anim: AnimationPlayer = player._animation_player
	_check(anim != null and anim.is_playing(), "%s: the slow clip is playing" % label)
	var authored: float = float(profile.get("speed", 0.0))
	var playback: float = player.speed_scale()
	var contact_speed: float = authored * playback
	print("   %s: clip=%s speed=%.2f m/s playback=%.3fx authored=%.3f contact=%.3f cycle=%.3f s" % [
		label, player.current_clip(), speed, playback, authored, contact_speed,
		player.cycle_seconds(),
	])
	_check(absf(contact_speed - speed) <= CONTACT_SPEED_TOLERANCE,
		"%s: slow planted foot matches ground speed (slide %.3f m/s)" % [
			label, absf(contact_speed - speed),
		])
	_check(absf(playback - 1.0) <= PLAYBACK_TOLERANCE,
		"%s: slow clip plays at its authored rate (%.2fx)" % [label, playback])
	_check(absf(player.cycle_seconds() - 0.917) <= 0.05,
		"%s: slow cycle is %.3f s (natural cadence)" % [label, player.cycle_seconds()])

	await _sample_runtime(label, player, stroll_clip)

	# --- transitions -----------------------------------------------------------------
	await _transition_idle_to_stroll(label, player, skeleton, idle_clip, stroll_clip)
	await _transition_stroll_to_jog(label, player, jog_clip)
	await _transition_jog_to_sprint(label, player)
	await _transition_back_down(label, player, stroll_clip, jog_clip)
	await _test_desktop_modifiers(label, player, stroll_clip, player.run_clip())
	holder.queue_free()
	await get_tree().process_frame


## --- A: the clip's own gait, measured from its keys ------------------------------

func _verify_clip(
	label: String, player: CharacterBody3D, skeleton: Skeleton3D,
	clip: String, forward: Vector3
) -> void:
	var anim: AnimationPlayer = player._animation_player
	if anim == null or not anim.has_animation(clip):
		_check(false, "%s: the slow clip exists in the animation player" % label)
		return
	var animation: Animation = anim.get_animation(clip)
	var watch: Array[int] = _watched_bones(skeleton)
	var hips_index: int = skeleton.find_bone("Hips")
	var head_index: int = skeleton.find_bone("Head")
	var left_hip: int = skeleton.find_bone("LeftUpLeg")
	var left_knee: int = skeleton.find_bone("LeftLeg")
	var left_foot: int = skeleton.find_bone("LeftFoot")
	var right_hip: int = skeleton.find_bone("RightUpLeg")
	var right_knee: int = skeleton.find_bone("RightLeg")
	var right_foot: int = skeleton.find_bone("RightFoot")
	if hips_index < 0 or head_index < 0 or left_hip < 0 or left_knee < 0 or left_foot < 0 \
			or right_hip < 0 or right_knee < 0 or right_foot < 0:
		_check(false, "%s: the rig exposes the bones the slow gait needs" % label)
		return
	var hips_y: Array[float] = []
	var head_y: Array[float] = []
	var ankle_low: Array[float] = [INF, INF]
	var ankle_high: Array[float] = [-INF, -INF]
	var ankle_forward: Array[Array] = [[], []]
	var hand_forward: Array[Array] = [[], []]
	var knee_ahead: Array[float] = [INF, INF]
	var previous: Dictionary = {}
	var step_max: float = 0.0
	var first_pose: Dictionary = {}
	var last_pose: Dictionary = {}
	var count: int = 48
	anim.play(clip)
	anim.speed_scale = 1.0
	for step: int in count + 1:
		anim.seek(animation.length * float(step) / float(count), true)
		skeleton.force_update_all_bone_transforms()
		if step == 0:
			first_pose = _snapshot(skeleton, watch)
		if step == count:
			last_pose = _snapshot(skeleton, watch)
		for bone: int in watch:
			var now: Quaternion = skeleton.get_bone_pose_rotation(bone)
			if previous.has(bone):
				step_max = maxf(step_max, rad_to_deg(now.angle_to(previous[bone] as Quaternion)))
			previous[bone] = now
		var hips_point: Vector3 = _bone_point(skeleton, hips_index)
		var head_point: Vector3 = _bone_point(skeleton, head_index)
		hips_y.append(hips_point.y)
		head_y.append(head_point.y)
		for side: int in 2:
			var foot: int = left_foot if side == 0 else right_foot
			var hip: int = left_hip if side == 0 else right_hip
			var knee: int = left_knee if side == 0 else right_knee
			var ankle: Vector3 = _bone_point(skeleton, foot)
			ankle_low[side] = minf(ankle_low[side], ankle.y)
			ankle_high[side] = maxf(ankle_high[side], ankle.y)
			ankle_forward[side].append((ankle - hips_point).dot(forward))
			var hand: Vector3 = _bone_point(
				skeleton, skeleton.find_bone("LeftHand" if side == 0 else "RightHand")
			)
			hand_forward[side].append((hand - hips_point).dot(forward))
			var chord: Vector3 = ankle - _bone_point(skeleton, hip)
			if chord.length_squared() > 1e-8:
				var t: float = clampf(
					(_bone_point(skeleton, knee) - _bone_point(skeleton, hip)).dot(chord)
						/ chord.length_squared(),
					0.0, 1.0,
				)
				var bulge: float = (
					_bone_point(skeleton, knee) - (_bone_point(skeleton, hip) + chord * t)
				).dot(forward)
				knee_ahead[side] = minf(knee_ahead[side], bulge)

	for side: int in 2:
		var side_name: String = "left" if side == 0 else "right"
		_check(ankle_high[side] - ankle_low[side] >= LIFT_MIN,
			"%s: slow %s ankle swings %.3f m clear" % [
				label, side_name, ankle_high[side] - ankle_low[side],
			])
		_check(ankle_low[side] > 0.0,
			"%s: slow %s foot never sinks (lowest y=%.3f)" % [
				label, side_name, ankle_low[side],
			])
		_check(knee_ahead[side] >= KNEE_AHEAD_MIN,
			"%s: slow %s knee bends forward (min %+.3f m)" % [
				label, side_name, knee_ahead[side],
			])
	var same_arm: float = _correlation(hand_forward[0], ankle_forward[0])
	var opposite_arm: float = _correlation(hand_forward[0], ankle_forward[1])
	_check(same_arm <= -ARM_LEG_CORRELATION,
		"%s: slow left arm swings against the left leg (corr %.2f)" % [label, same_arm])
	_check(opposite_arm >= ARM_LEG_CORRELATION,
		"%s: slow left arm swings with the right leg (corr %.2f)" % [label, opposite_arm])
	var leg_antiphase: float = _correlation(ankle_forward[0], ankle_forward[1])
	_check(leg_antiphase <= -ARM_LEG_CORRELATION,
		"%s: slow legs alternate (corr %.2f)" % [label, leg_antiphase])
	var hips_bob: float = _max(hips_y) - _min(hips_y)
	var head_bob: float = _max(head_y) - _min(head_y)
	_check(hips_bob >= HIPS_BOB_MIN and hips_bob <= HIPS_BOB_MAX,
		"%s: slow hips travel %.3f m (natural weight shift)" % [label, hips_bob])
	_check(head_bob <= HEAD_BOB_MAX,
		"%s: slow head stays stable (bob %.3f m)" % [label, head_bob])
	var fastest_rate: float = step_max * float(count) / animation.length
	_check(fastest_rate <= MAX_CLIP_RATE,
		"%s: slow clip has no pose pop (fastest bone %.0f deg/s)" % [label, fastest_rate])
	var seam: float = _pose_difference(first_pose, last_pose)
	_check(seam <= MAX_SEAM_DEG,
		"%s: slow loop closes exactly (seam %.3f deg)" % [label, seam])
	# Leave the avatar in the idle pose the live-drive step expects to start from.
	anim.play(player._find_clip(Player3D.IDLE_CLIPS))
	anim.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()


## --- B: continuous 1.2 m/s playback, contact and slip ----------------------------

func _sample_runtime(label: String, player: CharacterBody3D, clip: String) -> void:
	var skeleton: Skeleton3D = player._skeleton
	var watch: Array[int] = _watched_bones(skeleton)
	var previous: Dictionary = _snapshot(skeleton, watch)
	var feet: Array = []
	var speeds: Array[float] = []
	var steps: Array[float] = []
	var clips: Array[String] = []
	for _frame: int in SAMPLE_FRAMES:
		await get_tree().physics_frame
		feet.append(player.foot_world_positions())
		speeds.append(player.planar_speed())
		clips.append(player.current_clip())
		steps.append(_pose_step(skeleton, watch, previous))
	var lowest: Array[float] = [INF, INF]
	for sample: int in feet.size():
		var pair: Array = feet[sample]
		for foot: int in 2:
			var point: Vector3 = pair[foot]
			lowest[foot] = minf(lowest[foot], point.y)
	var planted: Array = []
	for sample: int in feet.size():
		var pair: Array = feet[sample]
		var left: Vector3 = pair[0]
		var right: Vector3 = pair[1]
		planted.append([
			left.y <= lowest[0] + PLANT_BAND,
			right.y <= lowest[1] + PLANT_BAND,
		])
	var contacts: Array[int] = [0, 0]
	for sample: int in range(1, feet.size()):
		for foot: int in 2:
			if planted[sample][foot] and not planted[sample - 1][foot]:
				contacts[foot] += 1
	var switches: int = 0
	for sample: int in range(1, clips.size()):
		if clips[sample] != clips[sample - 1]:
			switches += 1
	var cycle: float = player.cycle_seconds()
	# Same window rule as the 120-assertion suite: a fixed fraction of the cycle, so the reading
	# covers the same part of a stance on this slower gait as it does on the travel walk.
	var window: int = clampi(
		int(round(cycle * 0.30 * float(Engine.physics_ticks_per_second))), 2, 6
	)
	var seconds: float = float(window) / float(Engine.physics_ticks_per_second)
	var rates: Array[float] = []
	for sample: int in feet.size() - window:
		for foot: int in 2:
			var all_down: bool = true
			for step: int in window + 1:
				if not planted[sample + step][foot]:
					all_down = false
					break
			if not all_down:
				continue
			var first: Vector3 = feet[sample][foot]
			var last: Vector3 = feet[sample + window][foot]
			# A planted foot must stand still in the world, so the honest quantity is its own
			# world displacement over the window -- not a body-relative residual, which would
			# count the avatar's forward travel as slip.
			var world_step: Vector3 = last - first
			rates.append(Vector2(world_step.x, world_step.z).length() / seconds)
	rates.sort()
	var slip_p10: float = rates[int(float(rates.size()) * 0.1)] if not rates.is_empty() else -1.0
	var slip_median: float = rates[rates.size() / 2] if not rates.is_empty() else -1.0
	var slip_tail: float = rates[rates.size() - 1] if not rates.is_empty() else -1.0
	var mean_speed: float = 0.0
	for value: float in speeds:
		mean_speed += value
	mean_speed /= float(maxi(speeds.size(), 1))
	var clip_switches: int = 0
	for sample: int in clips.size():
		if clips[sample] != clip:
			clip_switches += 1
	print("   %s: runtime speed=%.2f m/s contacts L/R=%d/%d slip p10=%.2f median=%.2f tail=%.2f window=%d" % [
		label, mean_speed, contacts[0], contacts[1], slip_p10, slip_median, slip_tail, window,
	])
	_check(clip_switches == 0,
		"%s: stays on the slow clip for the whole 3 s (%d wrong frames)" % [
			label, clip_switches,
		])
	_check(switches == 0, "%s: no clip flicker while strolling (%d changes)" % [label, switches])
	_check(absf(mean_speed - Player3D.STROLL_SPEED) <= SPEED_TOLERANCE,
		"%s: holds %.2f m/s across the window" % [label, mean_speed])
	_check(contacts[0] >= CONTACT_MIN and contacts[1] >= CONTACT_MIN,
		"%s: both feet keep landing (L=%d, R=%d in 3 s)" % [label, contacts[0], contacts[1]])
	_check(slip_p10 >= 0.0 and slip_p10 <= SLIP_P10_MAX,
		"%s: planted feet stand still (cleanest tenth %.2f m/s)" % [label, slip_p10])
	_check(slip_median >= 0.0 and slip_median <= SLIP_MEDIAN_MAX,
		"%s: no planted window is dragged (median %.2f m/s)" % [label, slip_median])
	_check(slip_tail >= 0.0 and slip_tail <= SLIP_TAIL_MAX,
		"%s: no frame drags a planted foot (worst %.2f m/s)" % [label, slip_tail])
	_check(_max(steps) <= MAX_FRAME_STEP,
		"%s: no pose teleports while strolling (largest %.1f deg/frame)" % [
			label, _max(steps),
		])
	var finite: bool = true
	for pair: Array in feet:
		for point: Variant in pair:
			if not (point as Vector3).is_finite():
				finite = false
	_check(finite, "%s: the skeleton stays finite while strolling" % label)


## --- C: idle -> slow walk crossfade ----------------------------------------------

func _transition_idle_to_stroll(
	label: String, player: CharacterBody3D, skeleton: Skeleton3D,
	idle_clip: String, stroll_clip: String
) -> void:
	var watch: Array[int] = _watched_bones(skeleton)
	var stroll_pose: Dictionary = _snapshot(skeleton, watch)
	player.external_walk = false
	player.external_direction = Vector2.ZERO
	await _physics_frames(25)
	_check(player.current_clip() == idle_clip,
		"%s: stopping the slow walk returns to idle (%s)" % [label, player.current_clip()])
	var idle_pose: Dictionary = _snapshot(skeleton, watch)
	var span: float = _pose_difference(stroll_pose, idle_pose)
	player.external_walk = true
	player.external_direction = Vector2(0.0, -1.0)
	await _physics_frames(1)
	var first: Dictionary = _snapshot(skeleton, watch)
	var residual: float = _pose_difference(first, idle_pose)
	_check(player.current_clip() == stroll_clip,
		"%s: idle -> slow walk enters WalkStroll on its first frame" % label)
	_check(span > 1.0 and residual <= span * 0.60,
		"%s: idle -> slow walk crossfades (%.1f of %.1f deg on frame 1)" % [
			label, residual, span,
		])


## --- D/E: slow -> travel, travel -> sprint ----------------------------------------

func _transition_stroll_to_jog(
	label: String, player: CharacterBody3D, jog_clip: String
) -> void:
	player.external_walk = false
	var switch_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == jog_clip:
			switch_speed = player.planar_speed()
			break
	_check(switch_speed >= 0.0,
		"%s: leaving walk mode reaches the travel gait" % label)
	_check(absf(switch_speed - STROLL_TO_JOG) <= SPEED_SWITCH_TOLERANCE,
		"%s: slow -> travel hand-over happens at %.2f m/s" % [label, switch_speed])
	await _physics_frames(25)
	_check(player.current_clip() == jog_clip,
		"%s: travel gait holds after the hand-over (%s)" % [label, player.current_clip()])
	_check(absf(player.planar_speed() - Player3D.WALK_SPEED) <= SPEED_TOLERANCE,
		"%s: travel gait settles at %.2f m/s" % [label, player.planar_speed()])
	var authored: float = float(player.authored_profile(jog_clip).get("speed", 0.0))
	_check(absf(player.speed_scale() - 1.0) <= PLAYBACK_TOLERANCE,
		"%s: travel gait still plays at %.2fx (authored %.2f m/s)" % [
			label, player.speed_scale(), authored,
		])


func _transition_jog_to_sprint(label: String, player: CharacterBody3D) -> void:
	player.external_sprint = true
	var switch_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == player.run_clip():
			switch_speed = player.planar_speed()
			break
	_check(switch_speed >= 0.0, "%s: sprint reaches the run clip" % label)
	_check(switch_speed >= JOG_TO_SPRINT - SPEED_SWITCH_TOLERANCE,
		"%s: travel -> sprint hand-over happens at %.2f m/s" % [label, switch_speed])
	await _physics_frames(25)
	_check(player.current_clip() == player.run_clip(),
		"%s: sprint holds the run clip (%s)" % [label, player.current_clip()])
	_check(absf(player.planar_speed() - Player3D.RUN_SPEED) <= SPEED_TOLERANCE,
		"%s: sprint settles at %.2f m/s" % [label, player.planar_speed()])


## --- F: sprint -> travel -> slow walk, then idle ---------------------------------

func _transition_back_down(
	label: String, player: CharacterBody3D, stroll_clip: String, jog_clip: String
) -> void:
	player.external_sprint = false
	var back_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == jog_clip:
			back_speed = player.planar_speed()
			break
	_check(back_speed >= 0.0, "%s: releasing sprint returns to the travel gait" % label)
	await _physics_frames(25)
	player.external_walk = true
	var slow_speed: float = -1.0
	for _frame: int in TRANSITION_WATCH:
		await get_tree().physics_frame
		if player.current_clip() == stroll_clip:
			slow_speed = player.planar_speed()
			break
	_check(slow_speed >= 0.0, "%s: travel -> slow walk re-enters WalkStroll" % label)
	_check(slow_speed <= STROLL_TO_JOG + SPEED_SWITCH_TOLERANCE,
		"%s: travel -> slow hand-over happens at %.2f m/s" % [label, slow_speed])
	player.external_walk = false
	player.external_direction = Vector2.ZERO
	await _physics_frames(25)
	_check(player.current_clip() == player._find_clip(Player3D.IDLE_CLIPS),
		"%s: releasing everything returns to idle (%s)" % [label, player.current_clip()])
	_check(player.planar_speed() < 0.10,
		"%s: comes to rest (%.3f m/s)" % [label, player.planar_speed()])


## --- helpers ---------------------------------------------------------------------

func _watched_bones(skeleton: Skeleton3D) -> Array[int]:
	var watch: Array[int] = []
	for bone_name: String in [
		"Hips", "Spine", "Chest", "Head", "LeftUpLeg", "LeftLeg", "LeftFoot",
		"RightUpLeg", "RightLeg", "RightFoot", "LeftArm", "RightArm",
	]:
		var index: int = skeleton.find_bone(bone_name)
		if index >= 0:
			watch.append(index)
	return watch


func _snapshot(skeleton: Skeleton3D, bones: Array[int]) -> Dictionary:
	var out: Dictionary = {}
	for bone: int in bones:
		out[bone] = skeleton.get_bone_pose_rotation(bone)
	return out


func _pose_step(skeleton: Skeleton3D, bones: Array[int], previous: Dictionary) -> float:
	var worst: float = 0.0
	for bone: int in bones:
		var now: Quaternion = skeleton.get_bone_pose_rotation(bone)
		worst = maxf(worst, rad_to_deg(now.angle_to(previous[bone] as Quaternion)))
		previous[bone] = now
	return worst


func _pose_difference(a: Dictionary, b: Dictionary) -> float:
	var worst: float = 0.0
	for key: Variant in a:
		if b.has(key):
			worst = maxf(worst, rad_to_deg((a[key] as Quaternion).angle_to(b[key] as Quaternion)))
	return worst


func _bone_point(skeleton: Skeleton3D, bone: int) -> Vector3:
	if bone < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin


func _model_forward(skeleton: Skeleton3D) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for side: String in ["Left", "Right"]:
		sum += _bone_point(skeleton, skeleton.find_bone(side + "Toes"))
		sum -= _bone_point(skeleton, skeleton.find_bone(side + "Foot"))
	sum.y = 0.0
	return sum.normalized() if sum.length_squared() > 1e-8 else Vector3.ZERO


func _correlation(a: Array, b: Array) -> float:
	var count: int = mini(a.size(), b.size())
	if count < 3:
		return 0.0
	var mean_a: float = 0.0
	var mean_b: float = 0.0
	for i: int in count:
		mean_a += float(a[i])
		mean_b += float(b[i])
	mean_a /= float(count)
	mean_b /= float(count)
	var cov: float = 0.0
	var var_a: float = 0.0
	var var_b: float = 0.0
	for i: int in count:
		var da: float = float(a[i]) - mean_a
		var db: float = float(b[i]) - mean_b
		cov += da * db
		var_a += da * da
		var_b += db * db
	if var_a <= 1e-9 or var_b <= 1e-9:
		return 0.0
	return cov / sqrt(var_a * var_b)


func _min(values: Array) -> float:
	var out: float = INF
	for value: Variant in values:
		out = minf(out, float(value))
	return out if out != INF else 0.0


func _max(values: Array) -> float:
	var out: float = -INF
	for value: Variant in values:
		out = maxf(out, float(value))
	return out if out != -INF else 0.0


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


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _test_desktop_modifiers(
	label: String, player: CharacterBody3D, stroll_clip: String, run_clip: String
) -> void:
	player.external_walk = false
	player.external_sprint = false
	player.external_direction = Vector2(0.0, -1.0)
	await _physics_frames(6)
	_key_event(KEY_CTRL, true)
	await _physics_frames(10)
	_check(
		Input.is_physical_key_pressed(KEY_CTRL),
		"%s: synthetic CTRL reaches Input.is_physical_key_pressed" % label
	)
	_check(
		player.current_clip() == stroll_clip,
		"%s: desktop CTRL walks the slow gait (%s)" % [label, player.current_clip()]
	)
	# Shift wins even while CTRL is held. With RUN at 10.0 m/s the jog/sprint hand-over is 6.75,
	# so allow enough ramp frames for the avatar to actually cross it before checking the clip.
	_key_event(KEY_SHIFT, true)
	await _physics_frames(30)
	_check(
		player.current_clip() == run_clip,
		"%s: SHIFT overrides CTRL and sprints (%s)" % [label, player.current_clip()]
	)
	_key_event(KEY_SHIFT, false)
	_key_event(KEY_CTRL, false)
	await _physics_frames(10)
	player.external_direction = Vector2.ZERO
	await _physics_frames(15)
	_check(
		player.current_clip() == player._find_clip(Player3D.IDLE_CLIPS),
		"%s: releasing both modifiers returns to idle" % label
	)

func _key_event(keycode: int, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = keycode
	event.keycode = keycode
	event.pressed = pressed
	event.echo = false
	Input.parse_input_event(event)


func _report() -> void:
	print("")
	print("%d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - WalkStroll is contact-clean and the three movement states hand over cleanly.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d walk-state check(s) failed." % _failures)
	get_tree().quit(1)
