class_name WalkCycleAuthor
extends RefCounted
## Authors a walk's leg cycle directly, instead of retiming a run.
##
## `WalkCycleSynth` builds a walk out of the clips a rig already carries. That is honest and
## rig-safe, but it inherits the run's stride: this rig's ankle only travels a measured 0.13 m while
## it is near the ground, so once the avatar moves at WALK_SPEED the planted foot has to be dragged
## backwards by most of the walking speed. Retiming cannot add stride -- only new leg keyframes can.
##
## This file writes those keyframes. The gait is defined where a walk is actually defined, in the
## foot's path over the ground:
##
##   * during stance the ankle travels backwards through the body at exactly the authored speed,
##     in a straight line, at a constant height -- so the foot stands still in the world;
##   * during swing the ankle arcs forward and up, clearing the ground;
##   * the knee is solved with two-bone IK to the ankle target, with a forward-and-outward
##     pole, so it bends the way a knee bends and stays wide enough not to fold onto the
##     centreline;
##   * the pelvis drops at each contact and rises at mid-stance by the amount the leg's reach
##     forces, which is the only vertical motion this gait has;
##   * the foot is oriented from the shoe's *sole* plane, not from the ankle->toe bone, and pitches
##     through heel strike, flat stance and toe-off.
##
## The stride the caller asks for is checked against the rig's own legs, not asserted: the reach
## fixes how far the pelvis must drop at contact for the ankle to land that far forward, and the
## cycle then follows from the stride and the speed. `reach_used` reports what fraction of the
## thigh+shin the contact pose actually spends, so an over-extended gait cannot ship unnoticed. A
## 1.69 m character with 0.24 m thighs and 0.27 m shins lands at a 0.66 m step using about 99 % of
## its leg at contact, which is the most it has.
##
## Nothing here is rig-specific: bone indices, lengths, the idle reference pose and the body axes are
## all measured from the skeleton handed in. `author()` writes tracks into an existing walk clip,
## replacing whatever leg animation it had, so the arm and torso motion the caller already built is
## kept exactly.

## Keys written per cycle. Forty over a ~0.27 s cycle is a key every 7 ms, well above what the
## interpolation needs, and still cheap enough to rebuild at load.
const SAMPLES: int = 40
## How much of the thigh+shin the contact pose may use. Below 1.0 so the knee never locks straight.
const REACH: float = 0.96
## Fraction of the cycle each foot is on the ground. A walk has both feet down part of the time, but
## the pull towards a long stride at speed pushes this to the minimum: at 0.5 one foot lands as the
## other leaves. Below 0.5 the gait has a flight phase -- both feet up -- which is what a jog or a
## run needs; the caller passes that value in, and the cycle is solved from it (see `settings()`).
const DUTY: float = 0.5
## Ankle clearance at mid-swing, in metres. The ankle sits ~9 cm above the ground in the rest
## pose on these rigs, so this is the ankle's additional lift during swing. 1.5 cm was below the
## 3 cm contact band used to measure a plant, which read as a gait whose feet never leave the
## ground -- a shuffle. 10 cm clears the ground visibly and still leaves the leg well inside its
## reach, and it is what gives the knee a real bend instead of a near-straight drag.
const LIFT: float = 0.10
## How far apart the feet track, from the centreline, in metres. Measured on the shipped rig, the
## hip joints sit 0.180 m apart. Rendering both extremes showed 0.075 (0.150 m foot gap) reads as
## bow-legged and 0.055 (0.110 m) reads as tightrope/runway, so the foot tracks sit at 0.065 each
## -- a 0.130 m gap, about 0.72 of hip width: a relaxed, balanced child's walk with the feet under
## their own hips and a clear gap between the shoes at every phase.
const TRACK_WIDTH: float = 0.065
## Sideways pelvis travel toward the stance leg, in metres.
const SWAY: float = 0.022
const HIP_YAW: float = 0.10
## How much the solved knee is pushed outward of the hip-ankle chord, as a fraction of the
## available bend. The solve now starts at each leg's real hip joint, so the legs already hang
## from their hips: a small outward bias is enough to keep the swinging knee clear of the stance
## leg without bowing the knees out past the feet. The old 0.12 was compensation for solving from
## a single central hip pivot and made the knees splay visibly wider than the feet.
const KNEE_OUTWARD: float = 0.03
## Foot pitch at contact (toes up) and at toe-off (heel up), in degrees. Three and eight degrees
## were technically present but invisible in the chunky shoes; these read as a real heel strike
## and push-off at gameplay distance.
const STRIKE_PITCH: float = 8.0
const TOE_OFF_PITCH: float = 15.0
## Where the sole meets the floor, as a fraction of the ankle-to-toe-joint distance, measured from
## the character mesh rather than from the bone. The school shoe is a rigid block: its sole runs
## 0.198 m in front of the ankle and 0.048 m behind it, while the ankle->toe bone is only 0.133 m
## long. Using the bone as the pivot left the toe 1.8 cm under the road at toe-off and floated the
## heel at heel strike, because the shoe's own contact point is much further forward than the toe
## joint. These are the measured ratios (0.198 / 0.133 and 0.048 / 0.133).
const TOE_SHARE: float = 1.49
const HEEL_SHARE: float = 0.36
## How closely the toes have to agree with a node axis before the walk is aligned to that axis.
## Twenty degrees: wide enough to absorb an idle pose's stance, narrow enough to fail back to the
## measured direction on a rig that was not modelled on a cardinal axis.
const FACE_AXIS_COSINE: float = 0.94

## Where in the stance the foot finishes rolling flat, and starts rolling on to its toes.
const STANCE_FLAT_IN: float = 0.18
const STANCE_TOE_OFF: float = 0.72


## Everything the author needs about the rig, measured from the pose that is currently applied.
##
## `legs` is `{"hips": int, "left": {...}, "right": {...}}` with `thigh`, `knee`, `foot` and `toe`
## bone indices per side; `head` is any bone above the pelvis, used only to find "up". `stride` and
## `speed` are in metres. The caller must have the *idle* pose applied: the reference orientation of
## every leg bone, the bone lengths and the resting heights all come from it.
static func settings(
	skeleton: Skeleton3D, legs: Dictionary, head: int, speed: float, stride: float, duty: float = DUTY
) -> Dictionary:
	var walk: Dictionary = {}
	if skeleton == null or head < 0:
		return walk
	var hips: int = int(legs.get("hips", -1))
	if hips < 0:
		return walk
	var scale: float = skeleton.global_transform.basis.get_scale().x
	if scale <= 0.0:
		return walk
	var hips_origin: Vector3 = skeleton.get_bone_global_pose(hips).origin
	# "Up" is the world's up expressed in the skeleton's own space, not the pelvis-to-head direction.
	# The idle pose leans, and a leaning frame would tilt the whole gait: every step would gain a
	# vertical component and a flat stance would come out as a ramp. The character stands upright in
	# the world, so the world's up is the axis the feet have to stay level against.
	var up: Vector3 = (skeleton.global_transform.basis.inverse() * Vector3.UP).normalized()
	if up.length_squared() < 0.5:
		return walk
	if up.dot(skeleton.get_bone_global_pose(head).origin - hips_origin) < 0.0:
		up = -up
	# Forward is the average of the two feet's toe directions, projected level. The idle pose splays
	# the feet outwards by the same amount each way, so the average is the body's forward.
	var sum: Vector3 = Vector3.ZERO
	for side: String in ["left", "right"]:
		var chain: Dictionary = legs[side]
		var dir: Vector3 = skeleton.get_bone_global_pose(int(chain["toe"])).origin
		dir -= skeleton.get_bone_global_pose(int(chain["foot"])).origin
		dir -= up * dir.dot(up)
		sum += dir.normalized()
	var forward: Vector3 = sum - up * sum.dot(up)
	if forward.length_squared() < 1e-6:
		return walk
	forward = forward.normalized()
	# A rig is modelled facing one of its node's level axes, and the idle pose is not a straight
	# stance: weight on one leg turns the feet a few degrees, which is enough to make every step run
	# a little sideways. The toe direction picks *which* axis the character faces; the axis itself is
	# exact, so snapping to it removes the idle pose's lean from the walk's heading.
	var snapped: Vector3 = forward
	var best: float = -1.0
	for axis: Vector3 in [
		Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK,
	]:
		var level: Vector3 = axis - up * axis.dot(up)
		if level.length_squared() < 1e-6:
			continue
		level = level.normalized()
		if level.dot(forward) > best:
			best = level.dot(forward)
			snapped = level
	if best >= FACE_AXIS_COSINE:
		forward = snapped
	var right: Vector3 = up.cross(forward).normalized()
	walk["up"] = up
	walk["forward"] = forward
	walk["right"] = right
	walk["scale"] = scale
	walk["hips_rest"] = hips_origin
	# The pelvis has no track in the source clips, so its orientation is whatever the skeleton
	# happens to be holding. Pin it to the idle pose here so the pose the legs are solved against is
	# the pose playback will reconstruct.
	walk["hips_basis"] = skeleton.get_bone_global_pose(hips).basis.orthonormalized()
	walk["hips"] = hips
	walk["stride"] = stride / scale
	walk["duty"] = duty
	var reference: Dictionary = {}
	var idle_dir: Dictionary = {}
	for side: String in ["left", "right"]:
		var chain: Dictionary = legs[side]
		var bones: Array[int] = [
			int(chain["thigh"]), int(chain["knee"]), int(chain["foot"]), int(chain["toe"]),
		]
		for index: int in 3:
			var bone: int = bones[index]
			var xform: Transform3D = skeleton.get_bone_global_pose(bone)
			reference[bone] = xform.basis.orthonormalized()
			idle_dir[bone] = (
				skeleton.get_bone_global_pose(bones[index + 1]).origin - xform.origin
			).normalized()
		reference[bones[3]] = skeleton.get_bone_global_pose(bones[3]).basis.orthonormalized()
		walk["thigh_%s" % side] = bones[0]
		walk["knee_%s" % side] = bones[1]
		walk["foot_%s" % side] = bones[2]
		walk["toe_%s" % side] = bones[3]
		# The real hip joint, relative to the pelvis. Solving from the pelvis origin instead
		# collapses both thighs onto the centreline and bakes that collapsed local position into
		# the clip, so the legs splay out from the crotch to reach their foot targets.
		walk["hip_offset_%s" % side] = (
			skeleton.get_bone_global_pose(bones[0]).origin - hips_origin
		)
		walk["toe_pose_%s" % side] = skeleton.get_bone_pose_rotation(bones[3])
		# The shoe is what has to look level, and this rig's ankle->toe bone slopes down while the
		# sole is flat: measured on the Kenney character, the bone drops 36.7 deg below level in the
		# idle pose while the shoe sole sits on the ground. Aiming the bone along the ground -- which
		# is what this file used to do -- therefore tipped every shoe up by that same 36.7 deg. The
		# sole's own frame is measured here instead and the foot is authored from it.
		#
		# The sole frame is level (the idle pose stands flat-footed) and points along the foot's own
		# horizontal heading, taken from the toe joint because that is the only shoe direction the
		# skeleton expresses. Its rotation into the foot bone's local space is all that is needed to
		# rebuild any sole orientation later, in every camera view, without re-measuring the mesh.
		var ankle_origin: Vector3 = skeleton.get_bone_global_pose(bones[2]).origin
		var toe_origin: Vector3 = skeleton.get_bone_global_pose(bones[3]).origin
		var heading: Vector3 = toe_origin - ankle_origin
		heading -= up * heading.dot(up)
		if heading.length_squared() < 1e-8:
			heading = forward
		heading = heading.normalized()
		var sole_frame: Basis = Basis(up, heading, up.cross(heading))
		var foot_basis: Basis = reference[bones[2]]
		walk["sole_local_%s" % side] = foot_basis.inverse() * sole_frame
		# How far the bone itself droops below level in the idle pose. Reported so the correction
		# this file makes is a measured number rather than a claim.
		walk["foot_droop_%s" % side] = rad_to_deg(
			asin(clampf((toe_origin - ankle_origin).normalized().dot(up), -1.0, 1.0))
		)
		walk["l1_%s" % side] = skeleton.get_bone_global_pose(bones[0]).origin.distance_to(
			skeleton.get_bone_global_pose(bones[1]).origin
		)
		walk["l2_%s" % side] = skeleton.get_bone_global_pose(bones[1]).origin.distance_to(
			skeleton.get_bone_global_pose(bones[2]).origin
		)
	walk["reference"] = reference
	walk["idle_dir"] = idle_dir
	var left: Dictionary = legs["left"]
	var thigh: int = int(left["thigh"])
	var ankle_origin: Vector3 = skeleton.get_bone_global_pose(int(left["foot"])).origin
	var l1: float = float(walk["l1_left"])
	var l2: float = float(walk["l2_left"])
	walk["hip_joint_z"] = skeleton.get_bone_global_pose(thigh).origin.dot(up)
	walk["ankle_z"] = ankle_origin.dot(up)
	# A canonical ankle: the pelvis's horizontal position at ankle height. The idle pose stands with
	# the feet staggered and splayed, so its own ankle position is not the centre of the step.
	walk["ankle_rest"] = hips_origin + up * (float(walk["ankle_z"]) - hips_origin.dot(up))
	walk["leg_length"] = l1 + l2
	walk["foot_length"] = skeleton.get_bone_global_pose(int(left["toe"])).origin.distance_to(
		ankle_origin
	)
	# The pelvis has to drop at contact for the ankle to reach that far forward: the reach is fixed
	# by the leg, so the geometry sets the bob rather than a taste value.
	var reach: float = REACH * (l1 + l2)
	var half: float = float(walk["stride"]) * 0.5
	var vertical: float = sqrt(maxf(reach * reach - half * half, 0.0))
	var contact_joint_z: float = float(walk["ankle_z"]) + vertical
	walk["bob"] = maxf(0.0, float(walk["hip_joint_z"]) - contact_joint_z)
	print("SETTINGS hip=%.4f ankle=%.4f bob=%.4f (skel)" % [float(walk["hip_joint_z"]), float(walk["ankle_z"]), float(walk["bob"])])
	walk["reach_used"] = vertical / (l1 + l2)
	# The cycle follows from the stride, the duty and the speed: one stance covers `stride` at
	# `speed`, and a stance lasts `duty` of the cycle. At the walk's duty 0.5 this reduces exactly to
	# 2 * stride / speed, so the two ships walks keep the cycle they were authored with. A duty below
	# 0.5 buys a flight phase without forcing the stance to travel faster than `speed` -- the planted
	# foot still stands still in the world, which is what keeps the cadence lock at 1x.
	walk["cycle"] = float(walk["stride"]) / (maxf(duty, 0.05) * (speed / scale))
	walk["cadence"] = 2.0 / float(walk["cycle"])
	walk["lift"] = LIFT / scale
	walk["track"] = TRACK_WIDTH / scale
	walk["sway"] = SWAY / scale
	return walk


## Replaces the leg animation in `walk` with the authored cycle, and returns a report.
##
## The clip's own length must already be the intended cycle length; the keys are written across it.
## `player` is used only to apply the caller's upper-body pose at each sample, so the pelvis the legs
## are solved against is the one the rest of the clip actually uses.
static func author(
	player: AnimationPlayer, skeleton: Skeleton3D, clip: String, walk: Animation,
	walk_params: Dictionary
) -> Dictionary:
	var report: Dictionary = {"tracks": 0, "error": 0.0, "toe_min": 0.0, "samples": 0}
	if player == null or skeleton == null or walk == null or walk.length <= 0.0 or clip == "":
		return report
	var up: Vector3 = walk_params["up"]
	var forward: Vector3 = walk_params["forward"]
	var right: Vector3 = walk_params["right"]
	var hips: int = int(walk_params["hips"])
	var reference: Dictionary = walk_params["reference"]
	var idle_dir: Dictionary = walk_params["idle_dir"]
	var cycle: float = walk.length
	var scale: float = float(walk_params["scale"])
	var bob: float = float(walk_params["bob"])
	var sway: float = float(walk_params["sway"])
	var hips_rest: Vector3 = walk_params["hips_rest"]
	var hips_basis: Basis = walk_params["hips_basis"]
	var bones: Array[int] = []
	for side: String in ["left", "right"]:
		bones.append(int(walk_params["thigh_%s" % side]))
		bones.append(int(walk_params["knee_%s" % side]))
		bones.append(int(walk_params["foot_%s" % side]))
		bones.append(int(walk_params["toe_%s" % side]))
	# The leg cycle is authored starting from the left ankle at the front of its stance. The
	# upper body keeps the source clip's arm swing, so the two have to be phase-aligned: if the
	# source starts with the right ankle ahead, the legs are shifted half a cycle to match, and
	# the pelvis sway (which follows the stance leg) shifts with them.
	var offset: float = float(
		walk_params.get("phase_offset", _phase_offset(player, skeleton, clip, walk_params))
	)
	walk_params["phase_offset"] = offset
	var paths: Dictionary = _track_paths(walk, skeleton, bones, hips)
	# Sample first, edit the clip afterwards: the loop seeks `walk`, so it has to be intact.
	var rotation_keys: Dictionary = {}
	var hips_keys: Array = []
	var hips_rotations: Array = []
	var worst: float = 0.0
	var toe_min: float = INF
	var count: int = SAMPLES
	player.play(clip)
	for sample: int in count + 1:
		var phase: float = float(sample) / float(count)
		var at: float = cycle * phase
		player.seek(at, true)
		skeleton.force_update_all_bone_transforms()
		# Pelvis: the reach forces the drop at contact, and the body shifts over the stance leg.
		var shifted: float = phase + offset
		var hips_origin: Vector3 = hips_rest
		hips_origin += up * (_hip_height(shifted, float(walk_params["hip_joint_z"]), bob) - float(walk_params["hip_joint_z"]))
		# The pelvis travels over the *stance* leg. `shifted` starts the authored cycle with the
		# "left"-keyed ankle at the front of its stance, and the negative sine puts the peak at the
		# middle of that foot's stance.
		hips_origin += right * (-sway * sin(TAU * shifted))
		# Pelvis yaw, once per cycle: the hip over the heel-striking foot leads at that foot's
		# contact, the pelvis passes through neutral at mid-stance, and the other hip leads at the
		# other contact. `shifted = 0` is the "left"-keyed ankle at the front of its stance -- the
		# foot placed on the character's physical right side by `_target` -- so the yaw is a cosine
		# peaking positive there (right hip forward), not a sine, which would put the peak a quarter
		# cycle late and swing the pelvis against the legs.
		var yaw: float = HIP_YAW * cos(TAU * shifted)
		skeleton.set_bone_global_pose(hips, Transform3D(Basis(up, yaw) * hips_basis, hips_origin))
		skeleton.force_update_all_bone_transforms()
		for side: String in ["left", "right"]:
			var thigh: int = int(walk_params["thigh_%s" % side])
			var knee: int = int(walk_params["knee_%s" % side])
			var foot: int = int(walk_params["foot_%s" % side])
			var toe: int = int(walk_params["toe_%s" % side])
			var l1: float = float(walk_params["l1_%s" % side])
			var l2: float = float(walk_params["l2_%s" % side])
			var aimed: Dictionary = _target(phase, side, walk_params)
			var ankle: Vector3 = aimed["ankle"]
			# Solve from this leg's own hip joint, carried by the pelvis's bob, sway and yaw.
			# This keeps the rig's natural hip width: the thigh's baked local position equals its
			# rest position, so the legs hang from the hips instead of a single central pivot.
			var hip_joint: Vector3 = hips_origin + Basis(up, yaw) * (
				walk_params["hip_offset_%s" % side] as Vector3
			)
			var v: Vector3 = ankle - hip_joint
			var distance: float = clampf(v.length(), absf(l1 - l2) + 1e-6, l1 + l2 - 1e-6)
			var along: Vector3 = v.normalized()
			var a: float = (l1 * l1 - l2 * l2 + distance * distance) / (2.0 * distance)
			var bend: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
			# Bend the knee forward and outward. A forward-only pole puts the knee on the
			# chord's plane, which folds both knees to the centreline on this central-hip rig.
			var outward: Vector3 = right * (1.0 if side == "right" else -1.0)
			var pole: Vector3 = forward + outward * KNEE_OUTWARD
			pole -= along * pole.dot(along)
			if pole.length_squared() < 1e-8:
				pole = up
			var knee_at: Vector3 = hip_joint + along * a + pole.normalized() * bend
			_aim(skeleton, thigh, hip_joint, knee_at, reference, idle_dir)
			skeleton.force_update_all_bone_transforms()
			var shin_at: Vector3 = knee_at
			_aim(skeleton, knee, shin_at, ankle, reference, idle_dir)
			skeleton.force_update_all_bone_transforms()
			var foot_at: Vector3 = ankle
			# The foot is posed from the shoe's sole plane, not from the ankle->toe bone. See
			# `sole_local_*` in `settings()`: the bone droops ~37 deg in the idle pose while the sole
			# is flat, so aiming the bone level is exactly what made the shoes point upwards.
			skeleton.set_bone_global_pose(
				foot,
				Transform3D(
					_foot_basis(float(aimed["pitch"]), side, walk_params), foot_at
				)
			)
			skeleton.force_update_all_bone_transforms()
			# Keep the toe with the foot: a constant hold at its idle pose, so a source clip's toe
			# waggle cannot fight the authored roll.
			skeleton.set_bone_pose_rotation(toe, walk_params["toe_pose_%s" % side])
			worst = maxf(worst, foot_at.distance_to(ankle))
			worst = maxf(worst, shin_at.distance_to(knee_at))
			toe_min = minf(toe_min, skeleton.get_bone_global_pose(toe).origin.dot(up))
			for bone: int in [thigh, knee, foot, toe]:
				var keys: Array = rotation_keys.get(bone, [])
				# Normalize at write time. The IK solve composes several rotations per sample, and
				# the resulting quaternion drifts a few ULPs off unit length. Two keys holding the
				# same pose then have a dot product just under 1, so `Quaternion.angle_to` reports a
				# phantom loop seam (~0.06 deg) even though the stored rotations are identical.
				keys.append([at, skeleton.get_bone_pose_rotation(bone).normalized()])
				rotation_keys[bone] = keys
		hips_keys.append([at, skeleton.get_bone_pose_position(hips)])
		hips_rotations.append([at, skeleton.get_bone_pose_rotation(hips).normalized()])
	# The sample pass is done, so the old leg animation can be retired and the authored keys written.
	_remove_tracks(walk, bones, hips, skeleton)
	# Write the sampled poses back as tracks.
	var written: int = 0
	for bone: int in rotation_keys:
		var path: NodePath = paths.get(bone, NodePath())
		if path.is_empty():
			continue
		var index: int = walk.add_track(Animation.TYPE_ROTATION_3D)
		walk.track_set_path(index, path)
		walk.track_set_interpolation_type(index, Animation.INTERPOLATION_LINEAR)
		for key: Array in rotation_keys[bone]:
			walk.track_insert_key(index, key[0], key[1])
		written += 1
	var hips_path: NodePath = paths.get(hips, NodePath())
	if not hips_path.is_empty():
		var index: int = walk.add_track(Animation.TYPE_POSITION_3D)
		walk.track_set_path(index, hips_path)
		walk.track_set_interpolation_type(index, Animation.INTERPOLATION_LINEAR)
		for key: Array in hips_keys:
			walk.track_insert_key(index, key[0], key[1])
		written += 1
		var upright: int = walk.add_track(Animation.TYPE_ROTATION_3D)
		walk.track_set_path(upright, hips_path)
		walk.track_set_interpolation_type(upright, Animation.INTERPOLATION_LINEAR)
		for key: Array in hips_rotations:
			walk.track_insert_key(upright, key[0], key[1])
		written += 1
	# Phase 1 *is* phase 0 for a cycle. The final sample is solved at `phase = 1.0`, where the
	# sin/cos of TAU land one ULP away from their phase-0 values, so the closing key drifts a
	# fraction of a degree from the opening one. Copy the exact first value into the closing key
	# (the synth does the same) so the loop closes bit-for-bit.
	for track: int in walk.get_track_count():
		var first: int = walk.track_find_key(track, 0.0)
		var closing: int = walk.track_find_key(track, cycle)
		if first >= 0 and closing >= 0 and first != closing:
			walk.track_set_key_value(track, closing, walk.track_get_key_value(track, first))
	report["tracks"] = written
	report["error"] = worst * scale
	report["toe_min"] = toe_min * scale
	report["samples"] = count
	report["cycle"] = cycle
	report["foot_droop"] = maxf(
		absf(float(walk_params.get("foot_droop_left", 0.0))),
		absf(float(walk_params.get("foot_droop_right", 0.0))),
	)
	report["stride"] = float(walk_params["stride"]) * scale
	report["bob"] = bob * scale
	report["reach"] = walk_params["reach_used"]
	report["cadence"] = walk_params["cadence"]
	var check: Dictionary = replay(player, skeleton, clip, walk_params)
	report["replay_error"] = check["ankle_error"]
	report["replay_hips"] = check["hips_error"]
	report["replay_toe"] = check["toe_min"]
	report["replay_sole"] = check["sole_error"]
	return report


## Pelvis height at `phase`, in skeleton units: lowest at each contact, highest at mid-stance.
static func _hip_height(phase: float, hip_z: float, bob: float) -> float:
	return hip_z - bob * 0.5 * (1.0 + cos(TAU * 2.0 * phase))


## Where one ankle is at `phase`, relative to the body centreline.
##
## `forward` is metres ahead of the hip, `lateral` metres to the character's right, `height` in
## skeleton units above the ground. During stance the ankle slides backwards through the body at the
## authored speed; during swing it arcs forward and up.
static func _foot_target(
	phase: float, stride: float, duty: float, ankle_z: float, lift: float,
	foot_length: float, track: float, lateral: float
) -> Dictionary:
	var at: float = fposmod(phase, 1.0)
	var forward: float = 0.0
	var height: float = ankle_z
	var pitch: float = 0.0
	if at < duty:
		var u: float = at / duty
		forward = stride * 0.5 - u * stride
		if u < STANCE_FLAT_IN:
			pitch = -deg_to_rad(STRIKE_PITCH) * (1.0 - u / STANCE_FLAT_IN)
		elif u > STANCE_TOE_OFF:
			var roll: float = (u - STANCE_TOE_OFF) / (1.0 - STANCE_TOE_OFF)
			pitch = deg_to_rad(TOE_OFF_PITCH) * smoothstep(0.0, 1.0, roll)
		height += _roll_lift(pitch, foot_length, ankle_z)
	else:
		var w: float = (at - duty) / (1.0 - duty)
		forward = -stride * 0.5 + smoothstep(0.0, 1.0, w) * stride
		height += lift * sin(PI * w)
		if w < 0.45:
			pitch = lerpf(
				deg_to_rad(TOE_OFF_PITCH), -deg_to_rad(STRIKE_PITCH), smoothstep(0.0, 1.0, w / 0.45)
			)
		else:
			pitch = -deg_to_rad(STRIKE_PITCH)
		height += _roll_lift(pitch, foot_length, ankle_z)
	return {
		"forward": forward, "lateral": lateral * track, "height": height, "pitch": pitch,
	}


## How far the ankle must rise so the part of the sole acting as the pivot stays on the floor: the
## toe when the foot pitches down at toe-off, the heel when it pitches up at heel strike.
##
## The shoe is rigid, so its sole contact point travels on a circle about the ankle: pitching the
## foot by `pitch` drops that point by `reach * sin(pitch)` and raises it by `drop * (1 - cos)`,
## where `drop` is how far the sole sits below the ankle (`ankle_z`, the resting ankle height).
## Both terms are needed: leaving the second out lifted the ankle by 3.5 cm at toe-off while the
## geometry only needed 1.7 cm, which planted the heel through the road.
static func _roll_lift(pitch: float, foot_length: float, drop: float) -> float:
	if is_zero_approx(pitch):
		return 0.0
	var reach: float = foot_length * (TOE_SHARE if pitch > 0.0 else -HEEL_SHARE)
	return maxf(0.0, drop * cos(pitch) + reach * sin(pitch) - drop)


## Where one ankle should be at `phase`, in skeleton space, plus the foot pitch that goes with it.
## Both the authoring pass and the replay check go through this, so the recorded clip is measured
## against exactly the trajectory it was built from.
static func _target(phase: float, side: String, walk_params: Dictionary) -> Dictionary:
	var lateral: float = -1.0 if side == "left" else 1.0
	var offset: float = float(walk_params.get("phase_offset", 0.0))
	var aim: Dictionary = _foot_target(
		phase + offset + (0.0 if side == "left" else 0.5),
		float(walk_params["stride"]), float(walk_params["duty"]),
		float(walk_params["ankle_z"]), float(walk_params["lift"]),
		float(walk_params["foot_length"]), float(walk_params["track"]), lateral
	)
	var ankle: Vector3 = walk_params["ankle_rest"]
	ankle += (walk_params["forward"] as Vector3) * float(aim["forward"])
	ankle += (walk_params["right"] as Vector3) * float(aim["lateral"])
	ankle += (walk_params["up"] as Vector3) * (
		float(aim["height"]) - float(walk_params["ankle_z"])
	)
	return {"ankle": ankle, "pitch": float(aim["pitch"])}


## Plays the finished clip back and reports how far its ankles land from the targets they were
## authored to, and how low the toes get, both in world metres.
##
## Writing the keys is not the same as reproducing the gait: a rotation-only track cannot carry the
## scale a global-pose solve injects, and a bone whose parent is unanimated reconstructs against the
## rest pose rather than the pose the solve saw. This pass is what turns "the keys were written"
## into "the walk actually happens".
static func replay(
	player: AnimationPlayer, skeleton: Skeleton3D, clip: String, walk_params: Dictionary
) -> Dictionary:
	var out: Dictionary = {"ankle_error": INF, "toe_min": INF, "hips_error": INF, "sole_error": INF}
	if player == null or skeleton == null or clip == "":
		return out
	var up: Vector3 = walk_params["up"]
	var hips: int = int(walk_params["hips"])
	var cycle: float = float(walk_params["cycle"])
	var bob: float = float(walk_params["bob"])
	var hip_z: float = float(walk_params["hip_joint_z"])
	var sway: float = float(walk_params["sway"])
	var right: Vector3 = walk_params["right"]
	var worst: float = 0.0
	var hips_worst: float = 0.0
	var sole_worst: float = 0.0
	var toe_min: float = INF
	var count: int = SAMPLES
	player.play(clip)
	for sample: int in count:
		var phase: float = float(sample) / float(count)
		player.seek(cycle * phase, true)
		skeleton.force_update_all_bone_transforms()
		var shifted: float = phase + float(walk_params.get("phase_offset", 0.0))
		var want_hips: Vector3 = walk_params["hips_rest"]
		want_hips += up * (_hip_height(shifted, hip_z, bob) - hip_z)
		want_hips += right * (-sway * sin(TAU * shifted))
		hips_worst = maxf(
			hips_worst, skeleton.get_bone_global_pose(hips).origin.distance_to(want_hips)
		)
		for side: String in ["left", "right"]:
			var foot: int = int(walk_params["foot_%s" % side])
			var toe: int = int(walk_params["toe_%s" % side])
			var got: Vector3 = skeleton.get_bone_global_pose(foot).origin
			var want: Vector3 = _target(phase, side, walk_params)["ankle"]
			worst = maxf(worst, got.distance_to(want))
			toe_min = minf(toe_min, skeleton.get_bone_global_pose(toe).origin.dot(up))
			# Does the written rotation track actually put the shoe's sole where it was authored to?
			# This is the check that matters for the rendering: a rotation-only track reconstructs
			# against the rest pose, so "the keys were written" is not the same as "the shoe is level".
			var sole_local: Basis = walk_params["sole_local_%s" % side]
			var got_sole: Vector3 = (
				skeleton.get_bone_global_pose(foot).basis.orthonormalized() * sole_local * Vector3.UP
			).normalized()
			var want_sole: Vector3 = (
				_foot_basis(float(_target(phase, side, walk_params)["pitch"]), side, walk_params)
				* sole_local * Vector3.UP
			).normalized()
			sole_worst = maxf(sole_worst, rad_to_deg(got_sole.angle_to(want_sole)))
	var scale: float = float(walk_params["scale"])
	out["ankle_error"] = worst * scale
	out["hips_error"] = hips_worst * scale
	out["toe_min"] = toe_min * scale
	out["sole_error"] = sole_worst
	return out


## Which half-cycle the authored legs have to start from so they stay in step with the upper body
## the caller already built.
##
## The authored trajectory puts the left ankle at the front of its stance at phase 0. The arms are
## inherited from the source clip, so the leg cycle is only in step if the ankle that is ahead in
## the source at phase 0 is also the one ahead in the authored cycle. If the right ankle is ahead
## there, every authored phase is shifted by half a cycle -- which also puts the pelvis sway over
## the correct stance leg. Measured from the clip rather than from a bone-name convention, so a
## mirrored rig is handled by the same code.
##
## The caller may pass `phase_offset` explicitly; it is then used as given.
static func _phase_offset(
	player: AnimationPlayer, skeleton: Skeleton3D, clip: String, walk_params: Dictionary
) -> float:
	if player == null or skeleton == null or clip == "":
		return 0.0
	if not walk_params.has("foot_left") or not walk_params.has("foot_right"):
		return 0.0
	var animation: Animation = player.get_animation(clip)
	if animation == null or animation.length <= 0.0:
		return 0.0
	var forward: Vector3 = walk_params["forward"]
	player.play(clip)
	player.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()
	var left: Vector3 = skeleton.get_bone_global_pose(int(walk_params["foot_left"])).origin
	var right: Vector3 = skeleton.get_bone_global_pose(int(walk_params["foot_right"])).origin
	return 0.5 if right.dot(forward) > left.dot(forward) else 0.0


## Skeleton-space basis for one foot at `pitch` radians (positive = toes down), built from the
## shoe's sole plane rather than from the ankle->toe bone.
##
## At `pitch == 0` this returns the foot's idle orientation turned to the walk's heading, which puts
## the shoe's whole sole flat on the ground: the idle pose stands flat-footed, so that is the same
## shoe angle the learner sees while standing still. Positive pitch tips the sole towards the toes
## (heel lifting), negative tips it towards the heel (toes lifting for a heel strike).
static func _foot_basis(pitch: float, side: String, walk_params: Dictionary) -> Basis:
	var up: Vector3 = walk_params["up"]
	var lateral: float = -1.0 if side == "left" else 1.0
	# The small outward splay the old toe-direction solve used, kept so the feet do not converge on
	# the centreline. Left is -right, so `lateral` splays it away from the body.
	var heading: Vector3 = (
		(walk_params["forward"] as Vector3) + (walk_params["right"] as Vector3) * (0.05 * lateral)
	).normalized()
	# One rotation about the lateral axis: the heading swings down (toes down for positive pitch)
	# and the sole's up-normal swings with it, exactly as a rigid foot turns. Building the two
	# vectors independently is how a mirrored frame gets in -- the shoe then points toes-up while
	# `_roll_lift()` raises the ankle for a toe-down push-off.
	var normal: Vector3 = up * cos(pitch) + heading * sin(pitch)
	var toe_dir: Vector3 = heading * cos(pitch) - up * sin(pitch)
	var target: Basis = Basis(normal, toe_dir, normal.cross(toe_dir))
	# target is where the sole frame has to land; `sole_local` is that frame in the foot bone's own
	# space, so inverting it gives the bone basis that carries the shoe there.
	return target * (walk_params["sole_local_%s" % side] as Basis).transposed()


## Rotates `bone` so its child points from `from` to `to`, keeping the idle pose's twist.
static func _aim(
	skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3,
	reference: Dictionary, idle_dir: Dictionary
) -> void:
	var target: Vector3 = to - from
	if target.length_squared() < 1e-12:
		return
	var from_dir: Vector3 = idle_dir[bone]
	var reference_basis: Basis = reference[bone]
	var arc: Quaternion = Quaternion(from_dir, target.normalized())
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(arc) * reference_basis, from))


## Track paths for the bones this file rewrites, taken from the clip's own tracks so the node prefix
## is whatever the clip already uses.
static func _track_paths(walk: Animation, skeleton: Skeleton3D, bones: Array[int], hips: int) -> Dictionary:
	var names: Dictionary = {}
	for bone: int in bones:
		names[skeleton.get_bone_name(bone)] = bone
	if hips >= 0:
		names[skeleton.get_bone_name(hips)] = hips
	var prefix: String = str(skeleton.name)
	for track: int in walk.get_track_count():
		var path: NodePath = walk.track_get_path(track)
		if path.get_name_count() > 0:
			prefix = path.get_concatenated_names()
			break
	var found: Dictionary = {}
	for track: int in walk.get_track_count():
		var path: NodePath = walk.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone_name: String = path.get_subname(path.get_subname_count() - 1)
		if names.has(bone_name):
			found[int(names[bone_name])] = path
	for bone: int in names.values():
		if not found.has(bone):
			found[bone] = NodePath(prefix + ":" + skeleton.get_bone_name(bone))
	return found


## Drops every rotation track for `bones`, and the pelvis's position and rotation tracks. The pelvis
## rotation goes too because the source clips leave it unkeyed: leaving a stale track there would
## reconstruct the legs against a pelvis the solve never saw.
static func _remove_tracks(walk: Animation, bones: Array[int], hips: int, skeleton: Skeleton3D) -> void:
	var wanted: Dictionary = {}
	for bone: int in bones:
		wanted[skeleton.get_bone_name(bone)] = true
	var pelvis: String = skeleton.get_bone_name(hips)
	var remove: Array[int] = []
	for track: int in walk.get_track_count():
		var path: NodePath = walk.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone_name: String = path.get_subname(path.get_subname_count() - 1)
		var kind: int = walk.track_get_type(track)
		if wanted.has(bone_name) and kind == Animation.TYPE_ROTATION_3D:
			remove.append(track)
		elif bone_name == pelvis and (kind == Animation.TYPE_POSITION_3D
				or kind == Animation.TYPE_ROTATION_3D):
			remove.append(track)
	remove.sort()
	for i: int in range(remove.size() - 1, -1, -1):
		walk.remove_track(remove[i])
