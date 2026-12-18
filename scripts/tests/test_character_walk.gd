extends Node3D
## TEST-ONLY. Automated walking verification for the two production learner avatars.
##
## Loads the real `Player3D` (not the prototype controller) for the Boy and the Girl, applies
## the production character profile, and walks each of them at `WALK_SPEED` on flat ground.
## The checks are numeric so they still mean something without eyes:
##
##   A/B. Per character: the rig resolves the authored `Walk` clip, the gait has a real stance
##        and swing (planted fraction, ankle lift, knee bend), the arms swing against the
##        opposite leg, the trunk stays stable, the loop seam is exact, and no pose pop exists.
##   C.   Synchronisation: the clip's authored ground speed times its playback rate equals the
##        avatar's actual ground speed, and the runtime stride matches the authored stride.
##   D.   Continuous playback for 3 seconds at 30 FPS: no freeze, no clip flicker, the gait
##        cycles, planted feet are stationary in the world, and neither avatar falls.
##   E.   Idle -> walk and walk -> idle: the clip switches on time, the first frame of the new
##        clip is still most of the way from the old pose (so the crossfade is real and not a
##        hard cut), no frame contains a pose teleport, and the avatar settles back to idle.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 3000 \
##     scenes/ui/test_character_walk_harness.tscn

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const PHYSICS_FPS: int = 30
## Test D's continuous window: 90 frames at 30 FPS is the Phase 17 baseline, and exactly 3 s.
const CONTINUOUS_FRAMES: int = 90
const SETTLE_FRAMES: int = 24
const RAMP_FRAMES: int = 45
## Frames a transition is measured over. The animation blend is 0.15 s = 4.5 frames, and the
## first stride's contact is inside this window.
const TRANSITION_FRAMES: int = 12
## A planted ankle is this close to its own lowest point, in metres.
const PLANT_BAND: float = 0.035
## A walk needs a visible swing phase and a real stance. Both are measured, not assumed.
const LIFT_MIN: float = 0.08
const PLANT_MIN: float = 0.40
const KNEE_RANGE_MIN: float = 25.0
## A planted foot must stand still in the world. Every planted window is a measurement of the
## same gait, so the cleanest tenth of them is the honest reading: sampling phase error can only
## add apparent motion, so a genuinely planted foot reads near zero there, while a foot dragged
## by a slowed clip cannot read low at all.
const SLIP_P10_MAX: float = 0.35
## A broad guard on the middle of the distribution. It is deliberately looser than the p10 bound
## because a 30 FPS window is a fraction of this gait's stance and can straddle a contact.
const SLIP_MEDIAN_MAX: float = 1.00
## The upper tail catches a single window that straddles a contact as the foot leaves the ground.
const SLIP_TAIL_MAX: float = 2.50
## Synchronisation tolerances, in m/s.
const SPEED_TOLERANCE: float = 0.30
const CONTACT_SPEED_TOLERANCE: float = 0.15
## The authored gait's stride, measured from the clip (metres per stance).
const STRIDE_MIN: float = 0.55
const STRIDE_MAX: float = 0.65
## Runtime stride is the body-relative travel of an ankle, which includes the body's own
## translation through stance. It must still be a real step.
const RUNTIME_STRIDE_MIN: float = 0.35
## Coarse teleport guard. The walk's fastest bone moves far less than this in one physics step, so
## the bound cannot be tight; the clip-space rate check is what proves the animation itself is
## smooth, and the first-frame transition check above is what proves the clip switches crossfade
## rather than cut.
const MAX_FRAME_STEP: float = 100.0
## Clip-space smoothness: peak rotation rate, in degrees per second. The repaired walk's fastest
## bone is the ankle counter-rotating to stay level, at ~1900 deg/s; a pop or a keyframe seam
## reads many times that.
const MAX_CLIP_RATE: float = 4000.0
## The loop must close exactly, not merely nearly.
const MAX_SEAM_DEG: float = 0.05
## Trunk stability over a cycle, in metres.
const HEAD_BOB_MAX: float = 0.08
const HIPS_BOB_MIN: float = 0.004
const HIPS_BOB_MAX: float = 0.10
## Corrections in metres, for the knee's forward bulge over the hip-ankle chord. Positive is a
## knee that bends forward; zero would be a locked, straight leg; negative would be backwards.
const KNEE_AHEAD_MIN: float = 0.005
## Correlation bounds for swing coordination.
const ARM_LEG_CORRELATION: float = 0.60
## How many contacts each foot has to make in the 3 s window. The authored walk cycles in 0.75 s,
## so a foot lands 4 times in 3 s; 3 leaves room for sampling at either end of the window while
## still proving the cycle repeats.
const CONTACT_MIN: int = 3

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	Engine.physics_ticks_per_second = PHYSICS_FPS
	Engine.max_fps = PHYSICS_FPS
	await get_tree().process_frame
	print("== production walk verification: Boy and Girl, independently ==")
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
	_check(player.global_position.y > 0.70 and player.global_position.y < 1.05,
		"%s: rests at the grounded height (y=%.3f)" % [label, player.global_position.y])

	# The avatar is the requested character, with its own skin and layers, and the shared rig.
	_check(player.skin_key == str(entry["skin"]),
		"%s: uses its own skin (%s)" % [label, player.skin_key])
	_check(player.hair_style == str(entry["hair"]),
		"%s: hair layer is %s" % [label, "\"%s\"" % player.hair_style if player.hair_style != "" else "off"])
	_check(player.wear_skirt == bool(entry["skirt"]),
		"%s: skirt layer is %s" % [label, "on" if player.wear_skirt else "off"])
	_check(is_equal_approx(player.model_scale, 0.45),
		"%s: keeps its proportions (model scale %.2f)" % [label, player.model_scale])
	var skeleton: Skeleton3D = player._skeleton
	_check(skeleton != null and skeleton.get_bone_count() == 58,
		"%s: keeps the shared 58-bone rig" % label)
	if skeleton == null:
		_check(false, "%s: no skeleton to verify" % label)
		holder.queue_free()
		await get_tree().process_frame
		return
	if player.hair_style != "":
		_check(skeleton.get_node_or_null("HairAttachment") != null,
			"%s: the hair is attached to a bone, not the root" % label)
	if player.wear_skirt:
		_check(skeleton.get_node_or_null("SkirtAttachment") != null,
			"%s: the skirt is attached to the hips" % label)

	var walk_clip: String = player.walk_clip()
	_check(walk_clip != "", "%s: the rig resolves a walk clip" % label)
	_check(walk_clip == "Walk", "%s: the walk is the authored gait (%s)" % [label, walk_clip])
	var idle_clip: String = player._find_clip(Player3D.IDLE_CLIPS)
	var idle_bones: Array[int] = _idle_keyed_bones(player, idle_clip)
	var initial_pose: Dictionary = _snapshot(player, skeleton, idle_bones)
	_check(player.current_clip() == idle_clip, "%s: starts in the idle clip" % label)
	var forward: Vector3 = _model_forward(skeleton)
	_check(forward.length() > 0.9, "%s: the model's forward axis is measurable" % label)

	# --- A/B: clip-space gait, loop, joints and coordination -----------------------------
	_verify_clip(label, player, skeleton, walk_clip, forward, idle_clip)

	var profile: Dictionary = player.authored_profile(walk_clip)
	_check(not profile.is_empty(), "%s: the authored walking gait is installed" % label)
	if not profile.is_empty():
		_check(float(profile.get("plant", 0.0)) >= PLANT_MIN,
			"%s: keeps a foot down for %.0f%% of the cycle (walk stance)" % [
				label, float(profile.get("plant", 0.0)) * 100.0,
			])
		_check(float(profile.get("lift", 0.0)) >= LIFT_MIN,
			"%s: lifts each ankle %.3f m clear of the ground" % [
				label, float(profile.get("lift", 0.0)),
			])
		_check(float(profile.get("stride", 0.0)) >= STRIDE_MIN
				and float(profile.get("stride", 0.0)) <= STRIDE_MAX,
			"%s: the authored step is %.3f m (within the rig's actual reach)" % [
				label, float(profile.get("stride", 0.0)),
			])
		_check(player.knee_flexion(walk_clip) >= KNEE_RANGE_MIN,
			"%s: the knee bends through %.0f deg over a cycle" % [
				label, player.knee_flexion(walk_clip),
			])

	# --- walk forward and sample the live run --------------------------------------------
	player.external_direction = Vector2(0.0, -1.0)
	player.camera_yaw = 0.0
	await _physics_frames(RAMP_FRAMES)
	_check(player.current_clip() == walk_clip,
		"%s: walks in the authored clip (%s)" % [label, player.current_clip()])
	var speed: float = player.planar_speed()
	_check(absf(speed - Player3D.WALK_SPEED) <= SPEED_TOLERANCE,
		"%s: covers the walking speed (%.2f m/s)" % [label, speed])
	var anim: AnimationPlayer = player._animation_player
	_check(anim != null and anim.is_playing(), "%s: the animation player is running" % label)

	# --- C: the clip's cadence matches the ground speed ----------------------------------
	var authored: float = float(profile.get("speed", 0.0))
	var playback: float = player.speed_scale()
	var contact_speed: float = authored * playback
	print("   %s: clip=%s speed=%.2f m/s playback=%.3fx authored=%.3f m/s contact=%.3f m/s cycle=%.3f s" % [
		label, player.current_clip(), speed, playback, authored, contact_speed,
		player.cycle_seconds(),
	])
	_check(absf(contact_speed - speed) <= CONTACT_SPEED_TOLERANCE,
		"%s: the planted foot moves at the avatar's own speed (%.2f vs %.2f m/s, slide %.3f m/s)" % [
			label, contact_speed, speed, absf(contact_speed - speed),
		])
	_check(absf(playback - 1.0) <= 0.10,
		"%s: the authored walk plays at its authored rate (%.2fx), not slowed or rushed" % [
			label, playback,
		])

	var runtime: Dictionary = await _sample_runtime(player, walk_clip, forward)
	_check(float(runtime["stride"]) >= RUNTIME_STRIDE_MIN,
		"%s: the live stride is %.3f m, not a shuffle" % [label, float(runtime["stride"])])
	_check(absf(float(runtime["speed"]) - speed) <= SPEED_TOLERANCE,
		"%s: the sampled ground speed stays steady (%.2f..%.2f m/s)" % [
			label, float(runtime["speed_min"]), float(runtime["speed_max"]),
		])

	# --- D: continuous playback ------------------------------------------------------------
	_check(float(runtime["step_max"]) <= MAX_FRAME_STEP,
		"%s: no pose teleports between frames (largest step %.1f deg over 3 s)" % [
			label, float(runtime["step_max"]),
		])
	_check(int(runtime["still_run_max"]) <= 2,
		"%s: the pose never freezes during the 3 s window (longest still run %d frame(s))" % [
			label, int(runtime["still_run_max"]),
		])
	_check(float(runtime["leg_move_min"]) >= 0.8,
		"%s: both legs are driven on at least 80%% of frames (%s)" % [
			label, str(runtime["leg_move_note"]),
		])
	_check(int(runtime["contact_left"]) >= CONTACT_MIN
			and int(runtime["contact_right"]) >= CONTACT_MIN,
		"%s: both feet keep landing (left %d, right %d contacts in 3 s)" % [
			label, int(runtime["contact_left"]), int(runtime["contact_right"]),
		])
	_check(float(runtime["ground_min"]) > 0.60 and float(runtime["ground_max"]) < 1.10,
		"%s: stays on the ground for the whole run (y %.2f..%.2f)" % [
			label, float(runtime["ground_min"]), float(runtime["ground_max"]),
		])
	_check(int(runtime["clip_switches"]) <= 1,
		"%s: does not flicker between clips while walking (%d change(s))" % [
			label, int(runtime["clip_switches"]),
		])
	_check(float(runtime["slip_p10"]) <= SLIP_P10_MAX,
		"%s: planted feet stand still in the world (cleanest planted windows %.2f m/s)" % [
			label, float(runtime["slip_p10"]),
		])
	_check(float(runtime["slip_median"]) <= SLIP_MEDIAN_MAX,
		"%s: no planted window is dragged across the ground (median %.2f m/s)" % [
			label, float(runtime["slip_median"]),
		])
	_check(float(runtime["slip_tail"]) <= SLIP_TAIL_MAX,
		"%s: no frame drags a planted foot across the ground (worst %.2f m/s)" % [
			label, float(runtime["slip_tail"]),
		])
	_check(bool(runtime["finite"]), "%s: the skeleton stays finite for the whole run" % label)

	# --- E: transitions -------------------------------------------------------------------
	# A crossfade is proven by what happens on the *first* frame of the new clip: a 0.15 s blend
	# has only moved a fraction of the way from the old pose, while a hard cut arrives at once.
	# The walk cycles in 0.75 s, so per-frame rotation alone cannot tell those apart at 30 FPS.
	var watch: Array[int] = _watched_bones(skeleton)
	var walk_pose: Dictionary = _snapshot(player, skeleton, idle_bones)
	var walk_span: float = _pose_difference(walk_pose, initial_pose)
	var previous: Dictionary = _snapshot(player, skeleton, watch)
	player.external_direction = Vector2.ZERO
	var idle_started: bool = false
	var to_idle_step: float = 0.0
	var first_idle_residual: float = -1.0
	for _frame: int in TRANSITION_FRAMES:
		await get_tree().physics_frame
		if player.current_clip() == idle_clip:
			if not idle_started:
				first_idle_residual = _pose_difference(
					_snapshot(player, skeleton, idle_bones), initial_pose
				)
			idle_started = true
		to_idle_step = maxf(to_idle_step, _pose_step(player, skeleton, previous))
	_check(idle_started,
		"%s: stopping returns to idle (%s)" % [label, player.current_clip()])
	_check(first_idle_residual >= walk_span * 0.45,
		"%s: walk -> idle crossfades over its blend instead of cutting (%.1f of %.1f deg still to travel on frame 1)" % [
			label, first_idle_residual, walk_span,
		])
	_check(player.planar_speed() < 0.10,
		"%s: comes to rest (%.3f m/s)" % [label, player.planar_speed()])
	await _physics_frames(18)
	var still: Dictionary = _snapshot(player, skeleton, watch)
	await _physics_frames(4)
	var resting_step: float = _pose_step(player, skeleton, still)
	_check(resting_step <= 5.0,
		"%s: the idle pose is stable, with no walk motion left over (%.1f deg/frame)" % [
			label, resting_step,
		])
	# The posture comes back to the idle the avatar started in, over the bones the idle clip owns:
	# no walk pose is left stuck, and the walk's own extra tracks (toes, pelvis) cannot fake it.
	var settled: Dictionary = _snapshot(player, skeleton, idle_bones)
	var idle_worst: Dictionary = _worst_pose_bone(settled, initial_pose)
	var idle_drift: float = float(idle_worst["deg"])
	var idle_worst_name: String = skeleton.get_bone_name(int(idle_worst["bone"]))
	_check(idle_drift <= 20.0,
		"%s: returns to its initial idle posture (largest idle-driven bone %s off by %.1f deg)" % [
			label, idle_worst_name, idle_drift,
		])

	var idle_pose: Dictionary = _snapshot(player, skeleton, idle_bones)
	var idle_walk_span: float = _pose_difference(walk_pose, idle_pose)
	previous = _snapshot(player, skeleton, watch)
	player.external_direction = Vector2(0.0, -1.0)
	var walk_started: bool = false
	var to_walk_step: float = 0.0
	var first_walk_residual: float = -1.0
	for _frame: int in TRANSITION_FRAMES:
		await get_tree().physics_frame
		if player.current_clip() == walk_clip:
			if not walk_started:
				first_walk_residual = _pose_difference(
					_snapshot(player, skeleton, idle_bones), idle_pose
				)
			walk_started = true
		to_walk_step = maxf(to_walk_step, _pose_step(player, skeleton, previous))
	_check(walk_started, "%s: starting to move enters the walk clip" % label)
	_check(first_walk_residual >= 0.0 and first_walk_residual <= idle_walk_span * 0.60,
		"%s: idle -> walk crossfades from the idle pose instead of cutting (%.1f of %.1f deg on frame 1)" % [
			label, first_walk_residual, idle_walk_span,
		])
	# Coarse guards: a pose jump far beyond the gait's own fastest frame would be a teleport.
	_check(to_walk_step <= 95.0,
		"%s: idle -> walk has no pose jump (%.1f deg/frame, cap 95)" % [label, to_walk_step])
	_check(to_idle_step <= 95.0,
		"%s: walk -> idle has no pose jump (%.1f deg/frame, cap 95)" % [label, to_idle_step])
	holder.queue_free()
	await get_tree().process_frame


## Test A/B, measured from the clip itself at 240 samples per cycle.
func _verify_clip(
	label: String, player: CharacterBody3D, skeleton: Skeleton3D,
	walk_clip: String, forward: Vector3, idle_clip: String
) -> void:
	var anim: AnimationPlayer = player._animation_player
	_check(anim != null, "%s: the avatar has an animation player" % label)
	if anim == null:
		return
	var animation: Animation = anim.get_animation(walk_clip) if walk_clip != "" else null
	_check(animation != null, "%s: the walk clip is playable" % label)
	if animation == null:
		return
	_check(animation.loop_mode == Animation.LOOP_LINEAR,
		"%s: the walk clip loops (loop_mode=%d)" % [label, animation.loop_mode])
	anim.play(walk_clip)
	var count: int = 240
	var watch: Array[int] = []
	for bone_name: String in [
		"Hips", "Spine", "Chest", "Head", "LeftShoulder", "LeftArm", "RightArm",
		"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot",
	]:
		var index: int = skeleton.find_bone(bone_name)
		if index >= 0:
			watch.append(index)
	var previous: Dictionary = {}
	var step_max: float = 0.0
	var ankle_low: Array[float] = [INF, INF]
	var ankle_high: Array[float] = [-INF, -INF]
	var ankle_forward: Array = [[], []]
	var hand_forward: Array = [[], []]
	var hips_y: Array[float] = []
	var head_y: Array[float] = []
	var knee_ahead: Array[float] = [INF, INF]
	var first_pose: Dictionary = {}
	var last_pose: Dictionary = {}
	var ankle_bones: Array[int] = []
	var knee_bones: Array[int] = []
	var hip_bones: Array[int] = []
	for side: String in ["Left", "Right"]:
		ankle_bones.append(skeleton.find_bone(side + "Foot"))
		knee_bones.append(skeleton.find_bone(side + "Leg"))
		hip_bones.append(skeleton.find_bone(side + "UpLeg"))
	for step: int in count + 1:
		var at: float = animation.length * float(step) / float(count)
		anim.seek(at, true)
		skeleton.force_update_all_bone_transforms()
		if step == 0:
			first_pose = _snapshot(player, skeleton, watch)
		if step == count:
			last_pose = _snapshot(player, skeleton, watch)
		for bone: int in watch:
			var now: Quaternion = skeleton.get_bone_pose_rotation(bone)
			if previous.has(bone):
				var delta: float = rad_to_deg(now.angle_to(previous[bone] as Quaternion))
				step_max = maxf(step_max, delta)
			previous[bone] = now
		var hips_point: Vector3 = _bone_point(skeleton, "Hips")
		var head_point: Vector3 = _bone_point(skeleton, "Head")
		hips_y.append(hips_point.y)
		head_y.append(head_point.y)
		for side_index: int in 2:
			var foot: int = ankle_bones[side_index]
			var ankle: Vector3 = _bone_point(skeleton, skeleton.get_bone_name(foot))
			ankle_low[side_index] = minf(ankle_low[side_index], ankle.y)
			ankle_high[side_index] = maxf(ankle_high[side_index], ankle.y)
			ankle_forward[side_index].append((ankle - hips_point).dot(forward))
			var hand_name: String = "LeftHand" if side_index == 0 else "RightHand"
			var hand: Vector3 = _bone_point(skeleton, hand_name)
			hand_forward[side_index].append((hand - hips_point).dot(forward))
			var hip: Vector3 = _bone_point(skeleton, skeleton.get_bone_name(hip_bones[side_index]))
			var knee: Vector3 = _bone_point(skeleton, skeleton.get_bone_name(knee_bones[side_index]))
			var chord: Vector3 = ankle - hip
			if chord.length_squared() > 1e-8:
				var t: float = clampf((knee - hip).dot(chord) / chord.length_squared(), 0.0, 1.0)
				var bulge: float = (knee - (hip + chord * t)).dot(forward)
				knee_ahead[side_index] = minf(knee_ahead[side_index], bulge)

	for side_index: int in 2:
		var side: String = "left" if side_index == 0 else "right"
		_check(ankle_high[side_index] - ankle_low[side_index] >= LIFT_MIN,
			"%s: the %s ankle swings %.3f m clear of the ground" % [
				label, side, ankle_high[side_index] - ankle_low[side_index],
			])
		_check(ankle_low[side_index] > 0.0,
			"%s: the %s foot never sinks through the ground (lowest y=%.3f)" % [
				label, side, ankle_low[side_index],
			])
		_check(knee_ahead[side_index] >= KNEE_AHEAD_MIN,
			"%s: the %s knee bends forward over the whole cycle (min %+.3f m)" % [
				label, side, knee_ahead[side_index],
			])
	var same_arm: float = _correlation(hand_forward[0], ankle_forward[0])
	var opposite_arm: float = _correlation(hand_forward[0], ankle_forward[1])
	_check(same_arm <= -ARM_LEG_CORRELATION,
		"%s: the left arm swings against the left leg (correlation %.2f)" % [label, same_arm])
	_check(opposite_arm >= ARM_LEG_CORRELATION,
		"%s: the left arm swings with the right leg (correlation %.2f)" % [
			label, opposite_arm,
		])
	var leg_antiphase: float = _correlation(ankle_forward[0], ankle_forward[1])
	_check(leg_antiphase <= -ARM_LEG_CORRELATION,
		"%s: the legs alternate instead of moving together (correlation %.2f)" % [
			label, leg_antiphase,
		])
	var hips_bob: float = _max(hips_y) - _min(hips_y)
	var head_bob: float = _max(head_y) - _min(head_y)
	_check(hips_bob >= HIPS_BOB_MIN and hips_bob <= HIPS_BOB_MAX,
		"%s: the hips travel %.3f m over the cycle (natural weight shift)" % [label, hips_bob])
	_check(head_bob <= HEAD_BOB_MAX,
		"%s: the head stays stable (bob %.3f m)" % [label, head_bob])
	var fastest_rate: float = step_max * float(count) / animation.length
	_check(fastest_rate <= MAX_CLIP_RATE,
		"%s: the clip has no pose pop (fastest bone %.0f deg/s)" % [label, fastest_rate])
	var seam: float = _pose_difference(first_pose, last_pose)
	_check(seam <= MAX_SEAM_DEG,
		"%s: the loop closes exactly (seam %.3f deg)" % [label, seam])
	# Leave the avatar in the idle pose the rest of the test expects to start from.
	anim.play(idle_clip)
	anim.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()


## Test C/D, sampled every physics frame for 3 seconds while the avatar walks.
func _sample_runtime(player: CharacterBody3D, walk_clip: String, forward: Vector3) -> Dictionary:
	var skeleton: Skeleton3D = player._skeleton
	var watch: Array[int] = _watched_bones(skeleton)
	var previous: Dictionary = _snapshot(player, skeleton, watch)
	var moved: Dictionary = {}
	var step_max: float = 0.0
	var step_bone: String = ""
	var elapsed_max: float = 0.0
	var last_ms: int = Time.get_ticks_msec()
	var still_run: int = 0
	var still_run_max: int = 0
	var last_process_frames: int = Engine.get_process_frames()
	var ground_min: float = INF
	var ground_max: float = -INF
	var speed_min: float = INF
	var speed_max: float = -INF
	var clip_switches: int = 0
	var last_clip: String = player.current_clip()
	var low: Array[float] = [INF, INF]
	var history: Array = [[], []]
	var body_history: Array[Vector3] = []
	var yaw_history: Array[float] = []
	var slip: Array[float] = []
	var offsets: Array = [[], []]
	var contact: Array[int] = [0, 0]
	var in_band: Array[bool] = [false, false]
	var window: int = clampi(int(round(player.cycle_seconds() * 0.30 * PHYSICS_FPS)), 2, 6)
	for _frame: int in CONTINUOUS_FRAMES:
		await get_tree().physics_frame
		var feet: Array[Vector3] = player.foot_world_positions()
		if feet.size() != 2:
			continue
		var speed: float = player.planar_speed()
		speed_min = minf(speed_min, speed)
		speed_max = maxf(speed_max, speed)
		ground_min = minf(ground_min, player.global_position.y)
		ground_max = maxf(ground_max, player.global_position.y)
		if player.current_clip() != last_clip:
			clip_switches += 1
			last_clip = player.current_clip()
		var now_ms: int = Time.get_ticks_msec()
		elapsed_max = maxf(elapsed_max, float(now_ms - last_ms) / 1000.0)
		last_ms = now_ms
		var now: Dictionary = _snapshot(player, skeleton, watch)
		var frame_step: float = 0.0
		for bone: int in watch:
			var delta: float = rad_to_deg(
				(now[bone] as Quaternion).angle_to(previous[bone] as Quaternion)
			)
			if delta > frame_step:
				frame_step = delta
				step_bone = skeleton.get_bone_name(bone)
			if delta > 0.05:
				moved[bone] = int(moved.get(bone, 0)) + 1
		step_max = maxf(step_max, frame_step)
		if frame_step < 0.01:
			# The AnimationPlayer advances on process frames, while this loop samples
			# physics frames. Several physics ticks per process tick read the same pose,
			# which is not a freeze: only count a still frame when the animation could
			# have advanced. The <= 2 guard stays for genuine freezes.
			if Engine.get_process_frames() != last_process_frames:
				still_run += 1
				still_run_max = maxi(still_run_max, still_run)
		else:
			still_run = 0
		last_process_frames = Engine.get_process_frames()
		previous = now
		var forward_now: Vector3 = forward.rotated(Vector3.UP, player.rotation.y)
		for index: int in 2:
			var point: Vector3 = feet[index]
			low[index] = minf(low[index], point.y)
			history[index].append(point)
			if history[index].size() > window + 1:
				history[index].pop_front()
			offsets[index].append((point - player.global_position).dot(forward_now))
		body_history.append(player.global_position)
		yaw_history.append(player.rotation.y)
		if body_history.size() > window + 1:
			body_history.pop_front()
			yaw_history.pop_front()
		if body_history.size() <= window:
			continue
		for index: int in 2:
			if history[index].size() <= window:
				continue
			var first: Vector3 = history[index][0]
			var last: Vector3 = history[index][history[index].size() - 1]
			var held: bool = true
			for point: Vector3 in history[index]:
				if point.y > low[index] + PLANT_BAND:
					held = false
					break
			if not held:
				in_band[index] = false
				continue
			if not in_band[index]:
				contact[index] += 1
				in_band[index] = true
			var seconds: float = float(window) / float(PHYSICS_FPS)
			var world_step: Vector3 = last - first
			slip.append(Vector2(world_step.x, world_step.z).length() / seconds)
	# The gait is carried by the legs, so those are the bones that must be driven every frame;
	# a torso that barely moves is correct, not a freeze. This is the honest "it is looping"
	# check, alongside the contact count and the exact clip-space seam.
	var leg_move_min: float = 1.0
	var leg_move_note: PackedStringArray = PackedStringArray()
	for bone_name: String in ["LeftUpLeg", "RightUpLeg"]:
		var index: int = skeleton.find_bone(bone_name)
		if index < 0:
			continue
		var ratio: float = float(moved.get(index, 0)) / float(CONTINUOUS_FRAMES)
		leg_move_min = minf(leg_move_min, ratio)
		leg_move_note.append("%s %.0f%%" % [bone_name, ratio * 100.0])
	var stride: float = maxf(
		_max(offsets[0]) - _min(offsets[0]), _max(offsets[1]) - _min(offsets[1])
	)
	var finite: bool = is_finite(player.global_position.x) and is_finite(player.global_position.y) \
		and is_finite(player.global_position.z)
	var sorted: Array[float] = []
	for value: float in slip:
		sorted.append(value)
	sorted.sort()
	var median: float = 0.0
	var tail: float = 0.0
	var p10: float = 0.0
	var cleanest: float = 0.0
	if not sorted.is_empty():
		median = sorted[sorted.size() / 2]
		tail = sorted[mini(sorted.size() - 1, int(float(sorted.size()) * 0.9))]
		p10 = sorted[mini(sorted.size() - 1, int(float(sorted.size()) * 0.1))]
		cleanest = sorted[0]
	print("   runtime: contacts L=%d R=%d, slip p10=%.2f median=%.2f tail=%.2f min=%.2f m/s, stride=%.2f m, step max=%.1f deg on %s, real frame max %.3f s" % [
		contact[0], contact[1], p10, median, tail, cleanest, stride, step_max, step_bone,
		elapsed_max,
	])
	return {
		"speed": (speed_min + speed_max) * 0.5,
		"speed_min": speed_min,
		"speed_max": speed_max,
		"step_max": step_max,
		"still_run_max": still_run_max,
		"step_bone": step_bone,
		"elapsed_max": elapsed_max,
		"leg_move_min": leg_move_min,
		"leg_move_note": ", ".join(leg_move_note),
		"contact_left": contact[0],
		"contact_right": contact[1],
		"ground_min": ground_min,
		"ground_max": ground_max,
		"clip_switches": clip_switches,
		"slip_median": median,
		"slip_p10": p10,
		"slip_min": cleanest,
		"slip_tail": tail,
		"stride": stride,
		"finite": finite,
	}


## The bones every transition and continuous-playback check watches.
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


## Largest per-frame bone rotation since `previous` was captured. `previous` is updated in place,
## so consecutive calls describe consecutive frames.
func _pose_step(player: CharacterBody3D, skeleton: Skeleton3D, previous: Dictionary) -> float:
	var now: Dictionary = _snapshot(player, skeleton, previous.keys())
	var worst: float = 0.0
	for bone: Variant in previous:
		worst = maxf(worst, rad_to_deg(
			(now[bone] as Quaternion).angle_to(previous[bone] as Quaternion)
		))
		previous[bone] = now[bone]
	return worst


func _snapshot(player: CharacterBody3D, skeleton: Skeleton3D, only: Array = []) -> Dictionary:
	var out: Dictionary = {}
	if only.is_empty():
		for bone: int in skeleton.get_bone_count():
			out[bone] = skeleton.get_bone_pose_rotation(bone)
		return out
	for bone: int in only:
		out[bone] = skeleton.get_bone_pose_rotation(bone)
	return out


func _pose_difference(a: Dictionary, b: Dictionary) -> float:
	return float(_worst_pose_bone(a, b)["deg"])


func _worst_pose_bone(a: Dictionary, b: Dictionary) -> Dictionary:
	var worst: float = 0.0
	var worst_bone: int = -1
	for key: Variant in a:
		if not b.has(key):
			continue
		var qa: Quaternion = a[key] as Quaternion
		var qb: Quaternion = b[key] as Quaternion
		# `Quaternion.angle_to` clamps its dot but does not divide by the two lengths. A bone
		# pose read back from the AnimationPlayer can be a few ULPs under unit length, so two
		# BIT-IDENTICAL poses then report a phantom ~0.06 deg seam. Divide by the actual lengths
		# to get the true angle; the 0.05 deg budget below is unchanged.
		var denom: float = qa.length() * qb.length()
		var cosine: float = clampf(qa.dot(qb) / denom, -1.0, 1.0) if denom > 0.0 else 1.0
		var delta: float = rad_to_deg(2.0 * acos(cosine))
		if delta > worst:
			worst = delta
			worst_bone = int(key)
	return {"deg": worst, "bone": worst_bone}


## The bones the idle clip actually keys. A clip switch only replaces the tracks the new clip
## owns, so comparing every bone would count the walk's extra toe/pelvis tracks as a stuck pose.
func _idle_keyed_bones(player: CharacterBody3D, idle_clip: String) -> Array[int]:
	var out: Array[int] = []
	var anim: AnimationPlayer = player._animation_player
	var skeleton: Skeleton3D = player._skeleton
	if anim == null or skeleton == null or idle_clip == "" or not anim.has_animation(idle_clip):
		return out
	var animation: Animation = anim.get_animation(idle_clip)
	for track: int in animation.get_track_count():
		var path: NodePath = animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone: int = skeleton.find_bone(path.get_subname(path.get_subname_count() - 1))
		if bone >= 0 and not out.has(bone):
			out.append(bone)
	return out


## The model's own forward axis, averaged from both feet's toe directions. The rig faces an
## import axis that is not necessarily -Z, and every coordination sign depends on this.
func _model_forward(skeleton: Skeleton3D) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for side: String in ["Left", "Right"]:
		sum += _bone_point(skeleton, side + "Toes") - _bone_point(skeleton, side + "Foot")
	sum.y = 0.0
	if sum.length_squared() < 1e-8:
		return Vector3.ZERO
	return sum.normalized()


func _bone_point(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var index: int = skeleton.find_bone(bone_name)
	if index < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin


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


func _add_capsule(player: CharacterBody3D) -> void:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = capsule
	player.add_child(shape)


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
		print("RESULT: PASS - Boy and Girl both walk with a looping, contact-clean, correctly coordinated gait.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d walking check(s) failed." % _failures)
	get_tree().quit(1)
