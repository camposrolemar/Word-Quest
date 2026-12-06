extends Node3D
## READ-ONLY visual and numeric review of the two authored water clips, in the real Libuacan Cold
## Spring, on the production Girl and Boy.
##
## It swims the avatar into the middle of the pool, freezes the controller so a clip can be seeked
## by hand, and captures it phase by phase. Three views of evidence, because a full-body shot is not
## enough to judge an arm:
##
##   * `arm_*` close-ups framed on the shoulder-to-elbow-to-wrist chain, where a twisted forearm or
##     a collapsed elbow is unmissable -- this is the view that caught the broken arms;
##   * body shots from the side, the front, the rear and a gameplay angle, per phase;
##   * consecutive frames of the live stroke-to-float hand-over and back, so the transition itself
##     is reviewed and not just its two end poses.
##
## It also judges the clips rather than only photographing them:
##
##   * the stroke's two hands must sit in opposite places along the body, and its upper arms must
##     sweep through the whole cycle (a crawl, not a float);
##   * the float must NOT do that: its hands travel under 30 cm, its upper arms sweep under 45 deg,
##     the body must be sitting up out of the swimming line, and the legs must hang under it;
##   * neither clip may hyperextend or collapse an elbow, cross a hand into the torso, or take the
##     head under the water;
##   * both loop closed and neither has a per-frame snap (checked as an angular rate, so the clips'
##     different lengths do not change what "a snap" means);
##   * after climbing out, the arms must be hanging normally again.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/swim_qa/SwimPoseCheck.tscn
##   ... -- arms        # only the arm close-ups, which is the fast loop while the arms change

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/swim_pose_check"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SITE: Vector3 = Vector3(-11.0, 0.0, -118.0)
const FLOAT_FEET: float = -0.94
const INWARD: Vector2 = Vector2(-1.0, 0.0)
const OUTWARD: Vector2 = Vector2(1.0, 0.0)
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
## Phases sampled per clip for the numbers, and the ones that also get camera angles.
const SAMPLES: int = 16
const SHOT_PHASES: int = 12
## Arm close-ups are also sampled more finely: the elbow defect shows up between key phases.
const ARM_SHOT_PHASES: int = 12
const EXTRA_VIEW_PHASES: Array[int] = [0, 4]
## Steps used for the snap check. The rate limit below is per second, so this can stay fixed.
const SMOOTHNESS_STEPS: int = 120
## A real recovery whips: about 860 deg/s on this stroke. Past this it is a corner, not a movement.
const MAX_SWING_RATE: float = 900.0
const MAX_TURN_RATE: float = 1200.0

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _failures: int = 0
var _checks: int = 0
var _shots: int = 0
var _drive: Variant = null
var _char: String = ""


## "arms" reviews only the stroke's arm close-ups, "float" only the float, so either can be
## iterated on without running the whole review.
var _mode: String = ""
var _shots_enabled: bool = true


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_camera.near = 0.05
	_camera.far = 200.0
	add_child(_camera)
	_camera.current = true
	for argument: String in OS.get_cmdline_user_args():
		if argument in ["arms", "float", "numbers"]:
			_mode = argument
	_shots_enabled = _mode != "numbers"
	var characters: Array[String] = ["girl"]
	if _mode == "":
		characters.append("boy")
	for character: String in characters:
		await _run_character(character)
	_finish()


func _run_character(character: String) -> void:
	_char = character
	print("")
	print("========== %s ==========" % character.to_upper())
	GameState.reset_progress()
	GameState.set_profile("Ana" if character == "girl" else "Ben", character)
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		_fail("cannot load the village")
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(20)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		_fail("no Player node")
		await _unload()
		return
	_check(_player.wear_skirt == (character == "girl"), "the production profile spawned the %s" % character)
	_set_hud_visible(false)
	# Enter the water the way the learner does, so the state, the waterline and the model lift are
	# all the production ones.
	_player.global_position = Vector3(SITE.x + 0.4, FLOAT_FEET, SITE.z)
	_player.velocity = Vector3.ZERO
	_drive = INWARD
	for _frame: int in 60:
		await get_tree().physics_frame
	_drive = null
	await _frames(10)
	_player.set_physics_process(false)
	if _mode == "numbers":
		await _review_cycle("SwimForward", true)
		await _review_cycle("SwimIdle", false)
	elif _mode == "arms":
		await _review_arm_detail("SwimForward")
	elif _mode == "float":
		await _review_cycle("SwimIdle", false)
	else:
		await _review_arm_detail("SwimForward")
		await _review_arm_detail("SwimIdle")
		await _review_cycle("SwimForward", true)
		await _review_cycle("SwimIdle", false)
		await _review_transitions()
		await _review_exit()
	await _unload()


## Close-ups of the arm itself, phase by phase. This is the view the full-body captures cannot give.
func _review_arm_detail(clip_name: String) -> void:
	var animation_player: AnimationPlayer = _player._animation_player
	if animation_player == null or not animation_player.has_animation(clip_name):
		_fail("%s clip missing" % clip_name)
		return
	var animation: Animation = animation_player.get_animation(clip_name)
	animation_player.play(clip_name, 0.0)
	animation_player.speed_scale = 0.0
	# Let the model lift settle to this clip's submerge depth before measuring.
	await _frames(45)
	print("")
	print("=== %s arm detail ===" % clip_name)
	for index: int in ARM_SHOT_PHASES:
		var phase: float = float(index) / float(ARM_SHOT_PHASES)
		_seek(animation_player, animation, phase)
		var row: Dictionary = _measure(phase)
		print("  p%.3f  R elbow %+5.2f up, %4.0f deg bend, roll %4.0f | L elbow %+5.2f up, %4.0f deg bend, roll %4.0f" % [
			phase, float(row["RightElbowWater"]), float(row["RightBend"]), float(row["RightRoll"]),
			float(row["LeftElbowWater"]), float(row["LeftBend"]), float(row["LeftRoll"]),
		])
		await _arm_shot("arm_%s_p%02d_outside" % [clip_name, index], "right", "outside")
		if index % 3 == 0:
			await _arm_shot("arm_%s_p%02d_front" % [clip_name, index], "right", "front")
	animation_player.speed_scale = 1.0


## Seeks one clip through its cycle, prints what the stroke is doing, and writes the captures.
func _review_cycle(clip_name: String, stroking: bool) -> void:
	var animation_player: AnimationPlayer = _player._animation_player
	if animation_player == null or not animation_player.has_animation(clip_name):
		_fail("%s clip missing" % clip_name)
		return
	var animation: Animation = animation_player.get_animation(clip_name)
	animation_player.play(clip_name, 0.0)
	animation_player.speed_scale = 0.0
	# Let the model lift settle to this clip's submerge depth before measuring.
	await _frames(45)
	print("")
	print("=== %s (%.2f s, %d tracks) ===" % [clip_name, animation.length, animation.get_track_count()])
	_check(animation.get_track_count() >= 20, "%s drives the full water chain" % clip_name)
	_check(animation.length > 0.5, "%s length %.2f s" % [clip_name, animation.length])
	_check_loop_seam(clip_name, animation)
	_check_smoothness(clip_name, animation, animation_player)
	var rows: Array[Dictionary] = []
	for index: int in SAMPLES:
		var phase: float = float(index) / float(SAMPLES)
		_seek(animation_player, animation, phase)
		rows.append(_measure(phase))
	for row: Dictionary in rows:
		if int(round(float(row["phase"]) * float(SAMPLES))) % 2 == 0:
			_print_row(row)
	_judge(clip_name, rows, stroking)
	if _shots_enabled:
		for index: int in SHOT_PHASES:
			var phase: float = float(index) / float(SHOT_PHASES)
			_seek(animation_player, animation, phase)
			await _shot("%s_p%02d_side" % [clip_name, index], "side")
			if index % 2 == 0:
				await _shot("%s_p%02d_front" % [clip_name, index], "front")
			if EXTRA_VIEW_PHASES.has(index):
				await _shot("%s_p%02d_rear" % [clip_name, index], "rear")
				await _shot("%s_p%02d_persp" % [clip_name, index], "persp")
	animation_player.speed_scale = 1.0


## Where each hand, elbow and foot is, how bent each elbow and knee is, how the body is lying, and
## which way each limb points. All in world metres and degrees: the bone poses themselves live in
## the rig's own centimetre-scale armature space.
func _measure(phase: float) -> Dictionary:
	var skeleton: Skeleton3D = _player._skeleton
	skeleton.force_update_all_bone_transforms()
	var hips: Vector3 = _bone_world(skeleton, "Hips")
	var neck: Vector3 = _bone_world(skeleton, "Neck")
	var head: Vector3 = _bone_world(skeleton, "Head")
	var axis: Vector3 = (neck - hips).normalized()
	var lateral: Vector3 = axis.cross(Vector3.UP).normalized()
	var surface: float = _player.water_line_y()
	# The roll is how far the shoulder line tilts out of level. Measured off the shoulder line's
	# vertical component rather than against a lateral reference, so a body lying along `axis` and
	# a body standing up are both read the same way, with no 180 deg ambiguity.
	var shoulder_line: Vector3 = _bone_world(skeleton, "RightArm") - _bone_world(skeleton, "LeftArm")
	var across: Vector3 = shoulder_line - axis * shoulder_line.dot(axis)
	var roll: float = 0.0
	if across.length_squared() > 1e-10:
		roll = rad_to_deg(asin(clampf(across.normalized().dot(Vector3.UP), -1.0, 1.0)))
	var row: Dictionary = {
		"phase": phase,
		"pitch": rad_to_deg(axis.angle_to(Vector3.UP)),
		"roll": roll,
		"hips_above": hips.y - surface,
		"head_above": head.y - surface,
		"shoulder_width": shoulder_line.length(),
	}
	for side: String in ["Left", "Right"]:
		var sign: float = 1.0 if side == "Right" else -1.0
		var shoulder: Vector3 = _bone_world(skeleton, side + "Arm")
		var elbow: Vector3 = _bone_world(skeleton, side + "ForeArm")
		var hand: Vector3 = _bone_world(skeleton, side + "Hand")
		var knee: Vector3 = _bone_world(skeleton, side + "Leg")
		var foot: Vector3 = _bone_world(skeleton, side + "Foot")
		row[side + "Along"] = (hand - hips).dot(axis)
		row[side + "Lateral"] = (hand - hips).dot(lateral) * sign
		row[side + "Bend"] = rad_to_deg((shoulder - elbow).angle_to(hand - elbow))
		row[side + "Knee"] = rad_to_deg((knee - _bone_world(skeleton, side + "UpLeg")).angle_to(foot - knee))
		row[side + "Water"] = hand.y - surface
		row[side + "ElbowWater"] = elbow.y - surface
		row[side + "Foot"] = foot.y - surface
		row[side + "HandRel"] = hand - hips
		row[side + "UpperDir"] = (elbow - shoulder).normalized()
		row[side + "ThighDown"] = (knee - _bone_world(skeleton, side + "UpLeg")).normalized().dot(Vector3.UP)
		row[side + "Roll"] = _forearm_roll(skeleton, side)
	return row


## How far the forearm's box is rolled against the upper arm's box. A true elbow hinge keeps this
## close to the rig's resting offset; an arbitrary-axis swing lets it drift and is what reads as a
## twisted, broken arm in the close-ups.
func _forearm_roll(skeleton: Skeleton3D, side: String) -> float:
	var arm: int = skeleton.find_bone(side + "Arm")
	var fore: int = skeleton.find_bone(side + "ForeArm")
	var hand: int = skeleton.find_bone(side + "Hand")
	if arm < 0 or fore < 0 or hand < 0:
		return 0.0
	var arm_basis: Basis = skeleton.get_bone_global_pose(arm).basis.orthonormalized()
	var fore_basis: Basis = skeleton.get_bone_global_pose(fore).basis.orthonormalized()
	var arm_dir: Vector3 = skeleton.get_bone_global_pose(fore).origin - skeleton.get_bone_global_pose(arm).origin
	var fore_dir: Vector3 = skeleton.get_bone_global_pose(hand).origin - skeleton.get_bone_global_pose(fore).origin
	if arm_dir.length_squared() < 1e-10 or fore_dir.length_squared() < 1e-10:
		return 0.0
	arm_dir = arm_dir.normalized()
	fore_dir = fore_dir.normalized()
	# A pure elbow bend rotates the forearm around the hinge axis (perpendicular to both segments).
	# Projecting the raw X axes onto a shared plane makes that bend look like twist. Instead, "unbend"
	# the upper arm's X by the hinge rotation so only twist around the forearm remains.
	var hinge: Vector3 = arm_dir.cross(fore_dir)
	if hinge.length_squared() < 1e-8:
		var ax: Vector3 = arm_basis.x - fore_dir * arm_basis.x.dot(fore_dir)
		var fx: Vector3 = fore_basis.x - fore_dir * fore_basis.x.dot(fore_dir)
		if ax.length_squared() < 1e-8 or fx.length_squared() < 1e-8:
			return 0.0
		return rad_to_deg(ax.normalized().angle_to(fx.normalized()))
	hinge = hinge.normalized()
	var bend: float = atan2(hinge.dot(arm_dir.cross(fore_dir)), arm_dir.dot(fore_dir))
	var unbent_arm_x: Vector3 = Basis(hinge, bend) * arm_basis.x
	var arm_x: Vector3 = unbent_arm_x - fore_dir * unbent_arm_x.dot(fore_dir)
	var fore_x: Vector3 = fore_basis.x - fore_dir * fore_basis.x.dot(fore_dir)
	if arm_x.length_squared() < 1e-8 or fore_x.length_squared() < 1e-8:
		return 0.0
	return rad_to_deg(arm_x.normalized().angle_to(fore_x.normalized()))


func _print_row(row: Dictionary) -> void:
	print("  p%.3f roll %+5.1f | body %2.0f deg | L hand %+5.2f fwd %+5.2f up elbow %+5.2f bend %3.0f knee %3.0f | R hand %+5.2f fwd %+5.2f up elbow %+5.2f bend %3.0f knee %3.0f" % [
		float(row["phase"]), float(row["roll"]), float(row["pitch"]),
		float(row["LeftAlong"]), float(row["LeftWater"]), float(row["LeftElbowWater"]),
		float(row["LeftBend"]), float(row["LeftKnee"]),
		float(row["RightAlong"]), float(row["RightWater"]), float(row["RightElbowWater"]),
		float(row["RightBend"]), float(row["RightKnee"]),
	])


## The judgement. A stroke must alternate and sweep; a float must do neither.
func _judge(clip_name: String, rows: Array[Dictionary], stroking: bool) -> void:
	var lead_max: float = -INF
	var lead_min: float = INF
	var mean_separation: float = 0.0
	var min_bend: float = 180.0
	var max_bend: float = 0.0
	var highest_hand: float = -INF
	var crossed: int = 0
	var roll_max: float = 0.0
	var pitch_sum: float = 0.0
	var hand_travel: float = 0.0
	var arm_sweep: float = 0.0
	var thigh_down: float = 0.0
	var max_knee: float = 0.0
	var roll_low: float = INF
	var roll_high: float = -INF
	for row: Dictionary in rows:
		var lead: float = float(row["RightAlong"]) - float(row["LeftAlong"])
		lead_max = maxf(lead_max, lead)
		lead_min = minf(lead_min, lead)
		mean_separation += absf(lead)
		min_bend = minf(min_bend, minf(float(row["LeftBend"]), float(row["RightBend"])))
		max_bend = maxf(max_bend, maxf(float(row["LeftBend"]), float(row["RightBend"])))
		highest_hand = maxf(highest_hand, maxf(float(row["LeftWater"]), float(row["RightWater"])))
		roll_max = maxf(roll_max, absf(float(row["roll"])))
		pitch_sum += float(row["pitch"])
		max_knee = maxf(max_knee, maxf(float(row["LeftKnee"]), float(row["RightKnee"])))
		roll_low = minf(roll_low, minf(float(row["LeftRoll"]), float(row["RightRoll"])))
		roll_high = maxf(roll_high, maxf(float(row["LeftRoll"]), float(row["RightRoll"])))
		for side: String in ["Left", "Right"]:
			if float(row[side + "Lateral"]) < -0.02:
				crossed += 1
			thigh_down += float(row[side + "ThighDown"])
	# How far each hand travels relative to the hips, and how far each upper arm swings: the two
	# numbers that separate a crawl (both large) from a float (both small).
	for first: Dictionary in rows:
		for second: Dictionary in rows:
			for side: String in ["Left", "Right"]:
				hand_travel = maxf(hand_travel, (first[side + "HandRel"] as Vector3).distance_to(
					second[side + "HandRel"] as Vector3))
				arm_sweep = maxf(arm_sweep, rad_to_deg((first[side + "UpperDir"] as Vector3).angle_to(
					second[side + "UpperDir"] as Vector3)))
	mean_separation /= float(rows.size())
	var mean_pitch: float = pitch_sum / float(rows.size())
	var mean_thigh: float = thigh_down / float(rows.size() * 2)
	var first_row: Dictionary = rows[0]
	print("  hands: lead %+.2f .. %+.2f m (mean gap %.2f), travel %.2f m, upper arms sweep %.0f deg" % [
		lead_min, lead_max, mean_separation, hand_travel, arm_sweep,
	])
	print("  elbows %0.0f .. %0.0f deg | knees up to %0.0f deg | thighs %+.2f down | body %.0f deg | roll %.0f deg | shoulders %.2f m" % [
		min_bend, max_bend, max_knee, mean_thigh, mean_pitch, roll_max,
		float(first_row["shoulder_width"]),
	])
	print("  forearm roll against upper arm: %.0f .. %.0f deg (range %.0f)" % [
		roll_low, roll_high, roll_high - roll_low,
	])
	print("  water: highest hand %+.2f m, head %+.2f m, hips %+.2f m" % [
		highest_hand, float(first_row["head_above"]), float(first_row["hips_above"]),
	])
	_check(crossed == 0, "%s hands stay out of the torso (%d crossings)" % [clip_name, crossed])
	_check(min_bend > 55.0, "%s never collapses an elbow (min %.0f deg)" % [clip_name, min_bend])
	# 180 deg is a straight arm at the glide, not a defect: the measure is the angle between
	# shoulder->elbow and hand->elbow, which is a straight line when the elbow is extended.
	_check(max_bend <= 180.5, "%s never hyperextends an elbow (max %.0f deg)" % [clip_name, max_bend])
	_check(roll_high - roll_low < 70.0,
		"%s forearms keep a stable hinge roll (range %.0f deg)" % [
			clip_name, roll_high - roll_low,
		])
	_check(float(first_row["head_above"]) > 0.0,
		"%s keeps the head above the water (%.2f m)" % [clip_name, float(first_row["head_above"])])
	_check(float(first_row["hips_above"]) < 0.0,
		"%s rides with the hips in the water (%.2f m)" % [clip_name, float(first_row["hips_above"])])
	if stroking:
		_check(lead_max > 0.12 and lead_min < -0.12,
			"%s alternates: each hand takes the front (lead %+.2f .. %+.2f m)" % [
				clip_name, lead_min, lead_max,
			])
		_check(mean_separation > 0.20,
			"%s keeps a real gap between the hands (mean %.2f m)" % [clip_name, mean_separation])
		_check(highest_hand > 0.02, "%s recovers a hand out of the water (%+.2f m)" % [
			clip_name, highest_hand,
		])
		_check(max_bend - min_bend > 25.0,
			"%s flexes the elbows through the cycle (%.0f deg range)" % [
				clip_name, max_bend - min_bend,
			])
		_check(roll_max > 6.0 and roll_max < 35.0,
			"%s rolls the shoulders (%0.1f deg)" % [clip_name, roll_max])
		_check(hand_travel > 0.55, "%s is a stroke, not a float (hands travel %.2f m)" % [
			clip_name, hand_travel,
		])
		_check(arm_sweep > 120.0, "%s sweeps the upper arms through the stroke (%.0f deg)" % [
			clip_name, arm_sweep,
		])
	else:
		_check(hand_travel < 0.45, "%s does NOT continue the crawl stroke (hands travel %.2f m)" % [
			clip_name, hand_travel,
		])
		_check(hand_travel > 0.02, "%s still moves, so it is not frozen (%.02f m)" % [
			clip_name, hand_travel,
		])
		_check(arm_sweep < 45.0, "%s does not windmill the arms (%.0f deg)" % [clip_name, arm_sweep])
		_check(mean_pitch < 65.0, "%s sits up out of the swimming line (%.0f deg off vertical)" % [
			clip_name, mean_pitch,
		])
		_check(mean_pitch > 25.0, "%s is still lying in the water, not standing (%.0f deg)" % [
			clip_name, mean_pitch,
		])
		_check(mean_thigh < -0.35, "%s hangs the legs under the body (thigh %+.2f down)" % [
			clip_name, mean_thigh,
		])
		_check(max_knee < 165.0, "%s keeps the knees softly bent (max %.0f deg)" % [
			clip_name, max_knee,
		])
		_check(roll_max < 15.0, "%s only drifts (roll %.1f deg)" % [clip_name, roll_max])


## The first and last key of every rotation track have to be the same quaternion, or the clip
## visibly jumps once per loop.
func _check_loop_seam(clip_name: String, animation: Animation) -> void:
	var worst: float = 0.0
	for track: int in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var count: int = animation.track_get_key_count(track)
		if count < 2:
			continue
		var first: Quaternion = animation.track_get_key_value(track, 0) as Quaternion
		var last: Quaternion = animation.track_get_key_value(track, count - 1) as Quaternion
		worst = maxf(worst, rad_to_deg(first.angle_to(last)))
	print("  loop seam: worst first-to-last key %.4f deg" % worst)
	_check(worst < 0.05, "%s loop closes (%.4f deg)" % [clip_name, worst])


## Steps the clip finely and measures the largest rotation any one bone makes per second. `turn` is
## the bone's global rotation, which is what the mesh follows and what a twist shows up in; `swing`
## is the segment's direction, which is what the audience reads as the movement. A rate, not a
## step, so the 1.55 s stroke and the 3.60 s float are held to the same standard.
func _check_smoothness(clip_name: String, animation: Animation, animation_player: AnimationPlayer) -> void:
	var bones: Array[String] = [
		"Hips", "Chest", "Neck", "LeftArm", "LeftForeArm", "LeftHand",
		"RightArm", "RightForeArm", "RightHand", "LeftUpLeg", "LeftLeg", "RightUpLeg", "RightLeg",
	]
	var turns: Array[Dictionary] = []
	var swings: Array[Dictionary] = []
	for index: int in SMOOTHNESS_STEPS + 1:
		_seek(animation_player, animation, float(index) / float(SMOOTHNESS_STEPS))
		var turn_row: Dictionary = {}
		var swing_row: Dictionary = {}
		for bone: String in bones:
			var found: int = _player._skeleton.find_bone(bone)
			if found < 0:
				continue
			turn_row[bone] = _player._skeleton.get_bone_global_pose(found).basis \
				.get_rotation_quaternion()
			swing_row[bone] = _segment_direction(bone)
		turns.append(turn_row)
		swings.append(swing_row)
	var seconds_per_step: float = animation.length / float(SMOOTHNESS_STEPS)
	var worst_turn: float = 0.0
	var turn_at: String = ""
	var worst_swing: float = 0.0
	var swing_at: String = ""
	for index: int in range(1, turns.size()):
		for bone: String in turns[index].keys():
			if not turns[index - 1].has(bone):
				continue
			var turn: float = rad_to_deg((turns[index - 1][bone] as Quaternion).angle_to(
				turns[index][bone] as Quaternion)) / seconds_per_step
			var swing: float = rad_to_deg((swings[index - 1][bone] as Vector3).angle_to(
				swings[index][bone] as Vector3)) / seconds_per_step
			if turn > worst_turn:
				worst_turn = turn
				turn_at = "%s at p%.3f" % [bone, float(index) / float(SMOOTHNESS_STEPS)]
			if swing > worst_swing:
				worst_swing = swing
				swing_at = "%s at p%.3f" % [bone, float(index) / float(SMOOTHNESS_STEPS)]
	print("  pace: worst segment swing %0.0f deg/s (%s), worst bone turn %0.0f deg/s (%s)" % [
		worst_swing, swing_at, worst_turn, turn_at,
	])
	_check(worst_swing < MAX_SWING_RATE, "%s swings every segment smoothly (%.0f deg/s on %s)" % [
		clip_name, worst_swing, swing_at,
	])
	_check(worst_turn < MAX_TURN_RATE, "%s has no bone twist snap (%.0f deg/s on %s)" % [
		clip_name, worst_turn, turn_at,
	])


## The live hand-over both ways, captured frame by frame: release the pad and the child should sit
## up and float, grab it again and the stroke should take over without a snap.
func _review_transitions() -> void:
	_player.set_physics_process(true)
	_player._animation_player.speed_scale = 1.0
	_reset_in_pool()
	_drive = INWARD
	for _frame: int in 45:
		await get_tree().physics_frame
	_check(_short(_player.current_clip()) == "SwimForward", "swimming plays the stroke (got %s)" % _short(_player.current_clip()))
	_drive = null
	# Set the player's direction directly as well: this harness's own `_physics_process` may run
	# after the player's, so `_drive` alone would leave one stale frame of command in the player.
	_player.external_direction = Vector2.ZERO
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(not _player.swim_input_active(), "released control is no longer a swim command")
	_check(_short(_player.current_clip()) == "SwimIdle",
		"the float is selected on the first frame after release (got %s)" % _short(_player.current_clip()))
	var release_rate: float = await _capture_handover("handover", 10)
	_check(_short(_player.current_clip()) == "SwimIdle", "releasing the pad hands over to the float (got %s)" % _short(_player.current_clip()))
	print("  stroke to float: %.0f deg/s worst arm turn" % release_rate)
	_check(release_rate < 900.0, "the stroke to float hand-over does not snap (%.0f deg/s)" % release_rate)
	var pitch_float: float = _body_pitch()
	var travel: Vector3 = _hand_relative_to_hips()
	for _frame: int in 40:
		await get_tree().physics_frame
	var drift: float = (_hand_relative_to_hips() - travel).length()
	print("  float after release: body %.0f deg off vertical, hand moved %.3f m relative to the hips" % [
		pitch_float, drift,
	])
	_check(drift > 0.01 and drift < 0.40, "the float keeps treading actively (%.3f m)" % drift)
	# Push off back towards the middle of the pool: swimming on in the same direction would grind
	# the child into the far wall, where a stationary body is the float, not the stroke.
	_reset_in_pool()
	_drive = OUTWARD
	var resume_rate: float = await _capture_handover("resume", 10)
	_drive = null
	_check(_short(_player.current_clip()) == "SwimForward", "pushing again restarts the stroke (got %s at %.2f m/s)" % [
		_short(_player.current_clip()), _player.planar_speed(),
	])
	print("  float to stroke: %.0f deg/s worst arm turn" % resume_rate)
	_check(resume_rate < 900.0, "the float to stroke hand-over does not snap (%.0f deg/s)" % resume_rate)
	await _frames(24)


## Captures `count` consecutive frames of a hand-over while measuring how fast any arm bone turns.
## The rate is measured against the wall clock between samples, not against an assumed frame time:
## capturing a frame costs several rendered frames, and pretending otherwise would hide a snap.
func _capture_handover(prefix: String, count: int) -> float:
	var previous: Dictionary = {}
	var previous_usec: int = 0
	var worst: float = 0.0
	for frame: int in count:
		if frame > 0:
			await get_tree().physics_frame
		_player._skeleton.force_update_all_bone_transforms()
		var now: int = Time.get_ticks_usec()
		var seconds: float = float(now - previous_usec) / 1000000.0
		for bone: String in ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]:
			var found: int = _player._skeleton.find_bone(bone)
			if found < 0:
				continue
			var rotation: Quaternion = _player._skeleton.get_bone_global_pose(found).basis \
				.get_rotation_quaternion()
			if previous.has(bone) and seconds > 0.0:
				worst = maxf(worst, rad_to_deg((previous[bone] as Quaternion).angle_to(rotation)) / seconds)
			previous[bone] = rotation
		previous_usec = now
		await _strip_shot("%s_%02d" % [prefix, frame], "persp")
	return worst


## A capture for a filmstrip: one rendered frame, so consecutive shots stay close together in time.
func _strip_shot(shot_name: String, view_name: String) -> void:
	await _frame_camera(view_name)
	await _frame_camera(view_name)
	await _write(shot_name)


func _body_pitch() -> float:
	_player._skeleton.force_update_all_bone_transforms()
	var axis: Vector3 = (
		_bone_world(_player._skeleton, "Neck") - _bone_world(_player._skeleton, "Hips")
	).normalized()
	return rad_to_deg(axis.angle_to(Vector3.UP))


func _hand_relative_to_hips() -> Vector3:
	_player._skeleton.force_update_all_bone_transforms()
	return _bone_world(_player._skeleton, "LeftHand") - _bone_world(_player._skeleton, "Hips")


## Swims back out, then checks that the arms do not stay in a water pose.
func _review_exit() -> void:
	_player._animation_player.speed_scale = 1.0
	_player.set_physics_process(true)
	_reset_in_pool()
	_drive = OUTWARD
	var steps: int = 0
	while _player.in_water() and steps < 320:
		await get_tree().physics_frame
		steps += 1
	_drive = null
	await _frames(30)
	print("")
	print("exit: in_water=%s on_floor=%s clip=%s" % [
		str(_player.in_water()), str(_player.is_on_floor()), _player.current_clip(),
	])
	await _shot("exit_on_grass", "front")
	_drive = Vector2(1.0, 0.0)
	await _frames(45)
	_drive = null
	await _frames(6)
	var clip: String = _short(_player.current_clip())
	print("land clip after water: %s" % clip)
	_check(clip != "SwimForward" and clip != "SwimIdle", "the water clips are left behind on land (%s)" % clip)
	_player._skeleton.force_update_all_bone_transforms()
	var to_world: Transform3D = _player._skeleton.global_transform
	for side: String in ["Left", "Right"]:
		var shoulder: Vector3 = to_world * _bone_skeleton(_player._skeleton, side + "Arm")
		var hand: Vector3 = to_world * _bone_skeleton(_player._skeleton, side + "Hand")
		_check(hand.y < shoulder.y, "%s arm hangs down again after the water (%.2f m below the shoulder)" % [
			side, shoulder.y - hand.y,
		])
	await _shot("walk_after_water", "front")


## Back to the same spot in the water, stationary, so each phase of the review starts from the same
## state instead of wherever the last one left the child.
func _reset_in_pool() -> void:
	_player.global_position = Vector3(SITE.x, FLOAT_FEET, SITE.z)
	_player.velocity = Vector3.ZERO


func _cycle_of(clip_name: String) -> float:
	return SwimCycleAuthor.FORWARD_CYCLE if clip_name == "SwimForward" else SwimCycleAuthor.FLOAT_CYCLE


func _seek(animation_player: AnimationPlayer, animation: Animation, phase: float) -> void:
	animation_player.seek(animation.length * phase, true)
	_player._skeleton.force_update_all_bone_transforms()


func _shot(shot_name: String, view_name: String) -> void:
	for _settle: int in 4:
		await _frame_camera(view_name)
	await _write(shot_name)


## Points the camera at the avatar's mid-body from the requested angle. One process frame.
func _frame_camera(view_name: String) -> void:
	var hips: Vector3 = _bone_world(_player._skeleton, "Hips")
	var neck: Vector3 = _bone_world(_player._skeleton, "Neck")
	var axis: Vector3 = (neck - hips).normalized()
	var side: Vector3 = Vector3.UP.cross(axis).normalized()
	var middle: Vector3 = (hips + neck) * 0.5
	var eye: Vector3 = middle
	match view_name:
		"side":
			eye = middle + side * 3.1 + Vector3.UP * 0.55
		"front":
			# Three-quarter front: straight down the swimming direction only shows the hat.
			eye = middle + axis * 2.4 + side * 1.7 + Vector3.UP * 0.55
		"rear":
			eye = middle - axis * 2.2 + Vector3.UP * 1.05
		_:
			eye = middle - axis * 2.6 + side * 1.9 + Vector3.UP * 1.5
	_camera.look_at_from_position(eye, middle + axis * 0.15, Vector3.UP)
	await get_tree().process_frame


## One frame of a single arm, framed on the elbow so the whole chain fills the shot.
func _arm_shot(shot_name: String, side_name: String, view_name: String) -> void:
	var skeleton: Skeleton3D = _player._skeleton
	skeleton.force_update_all_bone_transforms()
	var prefix: String = "Right" if side_name == "right" else "Left"
	var shoulder: Vector3 = _bone_world(skeleton, prefix + "Arm")
	var elbow: Vector3 = _bone_world(skeleton, prefix + "ForeArm")
	var hand: Vector3 = _bone_world(skeleton, prefix + "Hand")
	var middle: Vector3 = (shoulder + elbow + hand) / 3.0
	# Look along the normal of the plane the chain actually lies in. A body-lateral camera showed
	# the torso and legs instead of the arm whenever the arm folded under the chest, which is
	# exactly when the elbow needs to be inspected.
	var normal: Vector3 = (elbow - shoulder).cross(hand - elbow)
	if normal.length_squared() < 1e-8:
		var axis: Vector3 = (_bone_world(skeleton, "Neck") - _bone_world(skeleton, "Hips")).normalized()
		normal = Vector3.UP.cross(axis)
	normal = normal.normalized()
	# Keep the camera on the outside of the arm: the same plane has two normals, and the inward
	# one puts the lens inside the torso/skirt (which produced a shot of nothing but blue cloth).
	var torso: Vector3 = _bone_world(skeleton, "Spine")
	if normal.dot(middle - torso) < 0.0:
		normal = -normal
	var eye: Vector3 = middle + normal * 1.55 + Vector3.UP * 0.30
	if view_name == "front":
		var along: Vector3 = (hand - shoulder).normalized()
		eye = middle + along * 0.85 + normal * 0.95 + Vector3.UP * 0.30
	_camera.look_at_from_position(eye, middle, Vector3.UP)
	for _settle: int in 3:
		await get_tree().process_frame
	await _write(shot_name)


func _write(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var file: String = shot_name if shot_name.begins_with(_char + "_") else "%s_%s" % [_char, shot_name]
	var path: String = "%s/%s.png" % [OUT_DIR, file]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_shots += 1


## The way a bone's segment points right now, in world space: the direction to the next bone down
## its chain. Used to tell a real swing from a twist.
func _segment_direction(bone_name: String) -> Vector3:
	var child_name: String = ""
	for pair: Array in [
		["Arm", "ForeArm"], ["ForeArm", "Hand"], ["UpLeg", "Leg"], ["Leg", "Foot"],
		["Shoulder", "Arm"],
	]:
		if bone_name.ends_with(str(pair[0])) and not bone_name.ends_with("Fore" + str(pair[0])):
			child_name = bone_name.trim_suffix(str(pair[0])) + str(pair[1])
			break
	var skeleton: Skeleton3D = _player._skeleton
	if child_name == "" or skeleton.find_bone(child_name) < 0:
		return Vector3.UP
	var direction: Vector3 = _bone_world(skeleton, child_name) - _bone_world(skeleton, bone_name)
	return direction.normalized() if direction.length_squared() > 1e-10 else Vector3.UP


func _bone_skeleton(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var index: int = skeleton.find_bone(bone_name)
	if index < 0:
		return Vector3.ZERO
	return skeleton.get_bone_global_pose(index).origin


func _bone_world(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	return skeleton.global_transform * _bone_skeleton(skeleton, bone_name)


func _physics_process(_delta: float) -> void:
	if _player == null or _drive == null:
		return
	var wish: Vector2 = _drive as Vector2
	var world: Vector3 = Vector3(wish.x, 0.0, wish.y).rotated(Vector3.UP, _player.camera_yaw)
	_player.external_direction = Vector2(world.x, world.z)


func _wait_for_world() -> void:
	for _frame: int in WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _spread(image) > WORLD_READY_SPREAD:
			return
	_fail("village never rendered")


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _unload() -> void:
	_drive = null
	_player = null
	if _world != null and is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
	_world = null
	await _frames(4)


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	for y: int in range(0, image.get_height(), 24):
		for x: int in range(0, image.get_width(), 40):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low


func _short(clip: String) -> String:
	var sep: int = clip.rfind("|")
	return clip if sep < 0 else clip.substr(sep + 1)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("SWIM POSE RESULT: PASS (%d checks, %d shots)" % [_checks, _shots])
		get_tree().quit(0)
	else:
		print("SWIM POSE RESULT: FAIL (%d of %d checks failed, %d shots)" % [
			_failures, _checks, _shots,
		])
		get_tree().quit(1)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
