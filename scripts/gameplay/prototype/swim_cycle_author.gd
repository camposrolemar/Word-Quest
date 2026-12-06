class_name SwimCycleAuthor
extends RefCounted
## Authors the learner's two water clips directly on its own rig: an alternating front-crawl
## stroke, and a separate floating pose for when the child stops swimming.
##
## WHY THIS IS AUTHORED, NOT RETARGETED
##   `bake_swim_retarget.gd` copied the CC0 Quaternius swim clip onto the Kenney rig as a
##   world-space *rotation delta* per bone (`q_src(t) * q_src_rest^-1 * q_tgt_rest`). That is only
##   correct when both rigs carry the same rest pose. They do not: measured on the two rigs, the
##   upper-arm rest direction is 69 deg apart, the forearm 92 deg, the thigh 52 deg and the spine
##   18 deg, so the same delta lands the target limb somewhere the source never went. Measured over
##   a stroke, the baked clip's upper arms sat 62-76 deg away from the stroke the source performs,
##   which is exactly the "arms out to the side, twisted, not swimming" the learner sees.
##
## HOW A LIMB IS POSED (and why the earlier attempt looked broken)
##   Two earlier versions are on record here, because the second is what produced the broken arms
##   the learner reported:
##
##   1. `_aim` turns the *idle* basis by the shortest arc to a wanted direction. Exact and stable
##      while a segment stays within ~90 deg of the idle pose, but a crawl arm sweeps a full
##      circle: at the recovery it points almost straight up out of the water, within a few degrees
##      of opposite the hanging idle arm, where the shortest arc is ill-conditioned and its twist
##      spins (measured: a 67 deg pop in one frame while the direction barely moved).
##
##   2. Pole-locked frames (`Basis(target, pole, ...)`) fixed that pop, but they *invent* each
##      segment's roll from a fixed body-lateral pole. On this low-poly rig the two segments are
##      square boxes: forcing the forearm's roll to a pole it did not inherit rotates its box
##      against the upper arm's, and at the catch and pull the arm reads as a kinked, twisted
##      stick -- visible in the close-ups as a step and a 45 deg twist at the elbow, which is the
##      "broken arms" defect.
##
##   3. Swing-only (`_swing`) fixed the pole invention and kept every arc under 120 deg (measured),
##      but it still let the forearm rotate about whatever axis `from x to` happened to be. When the
##      upper arm and forearm planes differ even slightly, that axis is not the elbow's hinge, so
##      the forearm's box twists against the upper arm's at the catch and again at the recovery --
##      the "broken arm" the learner sees.
##
##   So the elbow and knee are now posed as real hinges (`_hinge`): the forearm/shin can only turn
##   about the axis perpendicular to the plane the chain already lies in, by the exact angle that
##   takes it onto its target. Its roll is inherited untouched from the upper arm/thigh, so the two
##   boxes of a low-poly limb stay lined up through the whole stroke. The upper arm and thigh are
##   still swung onto their targets (they are ball joints), starting from the direction they
##   inherited from the girdle/hips, which keeps their swings short and well-conditioned.
##
##   The spine, neck and head still use `_aim` plus `_twist`: they rotate only a little away from
##   the idle pose, so that construction is stable there, and the twist is what rolls the body.
##
## THE STROKE: ALTERNATING FRONT CRAWL
##   One arm at a time is under the water pushing back (catch - pull - push - finish beside the
##   hip) while the other travels over the water (elbow leading, hand trailing) to enter in front of
##   the head. The arms are half a cycle apart, so at every instant one hand is in front of the head
##   and the other is beside the hip. The body rolls towards the arm that is pulling (the shoulder
##   of the recovering side lifts out of the water) and the hips roll about half as far. A
##   continuous flutter kick runs from the hips, legs close together, knees only softly bent.
##
## THE FLOAT: A SEPARATE POSE, NOT A SLOW STROKE
##   Releasing the pad used to keep the crawl cycle going at reduced amplitude, and it read as
##   "still swimming". The float is now its own posture: the body sits up to 54 deg from vertical
##   (36 deg above level) so the child is treading water with the chest and face clear of the
##   surface, the upper arms rest out to the sides, the forearms fold gently in so the hands rest
##   near the surface in front of the chest with a soft elbow and only a slow scull, and the legs
##   hang under the body with a soft knee and only a hint of movement. The chest has a small
##   breathing motion and the body sways slowly, so the child reads as alive and comfortable
##   rather than hanging. There is no pull, no recovery, no flutter, and the hands never travel
##   further than about 15 cm. Both clips share the same bone set and the same phase origin, so the
##   hand-over crossfade only has to cover the difference in posture.

## Keys written per cycle. 48 over a 1.55 s stroke is one every 32 ms, inside what linear
## quaternion interpolation needs to stay smooth through the fast entry and recovery arcs.
const SAMPLES: int = 48
## Stroke body pitch, in radians from standing: 78 deg, i.e. 12 deg from level. Front crawl wants a
## long, nearly flat line in the water with the back just breaking the surface.
const BODY_PITCH: float = 1.3614
## How far the neck lifts the face above the body axis during the stroke, in radians (36 deg). A
## racer keeps the head in line; a Grade 3 learner swimming across a spring keeps the face clear of
## the water, which is also what the gameplay camera needs to read the avatar.
const HEAD_LIFT: float = 0.85
## Gentle body wave through the stroke, in radians: the chest rises a touch on the recovery and
## dips on the catch, so the torso is not a plank. Small on purpose.
const BODY_WAVE: float = 0.040
## Shoulder roll, in radians (17 deg) each way. Real front crawl rolls 20-35 deg; a child learning
## it rolls less, and the measured shoulder line picks up a few more degrees from the clavicle
## lift. This is what carries one shoulder out of the water for the recovery arm.
const BODY_ROLL: float = 0.30
## The pelvis rolls less than the shoulders (about 9 deg), so the body twists along the spine
## instead of turning over as one block.
const HIP_ROLL_SHARE: float = 0.45
## Where the roll peaks, as a cycle offset from the right arm's entry. The roll peaks while that
## arm is mid-pull (phase ~0.48), easing back through zero at the entry, so the body is rolling
## *into* the catch rather than after it.
##
## The sign is flipped where the roll is applied: in this body frame (headward, outward, belly) a
## *positive* turn about the headward axis lifts the right shoulder, and rolling towards the
## pulling arm means dropping it. Measured in `swim_pose_check` as the shoulder line's tilt.
const ROLL_LEAD: float = -0.23
## The left arm reads the stroke table this far behind the right: half a cycle, which is what
## makes the two arms alternate instead of moving together.
const ARM_OFFSET: float = 0.5
## Flutter kick: how far the thigh swings off the body axis (direction weight, not degrees) and how
## far the knee folds. A Grade 3 flutter is shallow -- the knees barely leave the body line.
const KICK_ARM: float = 0.20
const KNEE_FLEX: float = 0.30
## Kicks per stroke cycle. Front crawl's classic six-beat kick is three per arm stroke; four per
## cycle (two per arm stroke) is the friendly version and keeps the legs in time with the arms.
## Must stay a whole number or the loop will not close.
const KICKS_PER_CYCLE: float = 4.0
## How much of a smoothstep each key span is blended towards. See `_keyed_directions`.
const EASE_MIX: float = 0.35
## Cycle length in seconds. At SWIM_SPEED 1.1 m/s a 1.55 s cycle covers 1.7 m, about a real child's
## distance per stroke cycle.
const FORWARD_CYCLE: float = 1.55

## --- the float / treading water -----------------------------------------------
## Body pitch while floating, in radians from standing: 0.78 rad keeps the child upright and
## comfortable, with the face clear of the water and the body readable from the gameplay camera.
const FLOAT_PITCH: float = 0.78
## The head is carried level rather than looking down into the water.
const FLOAT_HEAD_LIFT: float = 0.50
## Slow body sway/roll, in radians: buoyancy drift, not a rock. Kept on a different rhythm from the
## scull and kick so the idle never reads as one rigid oscillation.
const FLOAT_SWAY: float = 0.040
const FLOAT_ROLL: float = 0.055
## Small chest breathing, two breaths per float cycle.
const FLOAT_BREATH: float = 0.024
## Gentle vertical buoyancy bob, in metres-equivalent body-axis pitch wobble. Applied as a tiny pitch
## oscillation so the whole body rises/falls as one buoyant mass instead of bouncing the hips.
const FLOAT_BOB: float = 0.018
## Float length in seconds. Long enough to feel calm, but with multiple scull/kick sub-cycles inside
## it so the character is continuously alive.
const FLOAT_CYCLE: float = 3.20
## Scull and kick rates (sub-cycles per FLOAT_CYCLE). Different rates keep arms and legs from locking
## into one robotic beat.
const FLOAT_SCULL_CYCLES: float = 3.0
const FLOAT_KICK_CYCLES: float = 4.0
## The float's arms, as directions in the float's body frame: (along the spine, out to the arm's
## own side, out of the chest/belly). Upper arms rest out to the sides and slightly forward;
## forearms are held more horizontal (lifted by axis, balanced belly) so the scull reads as a
## controlled hand sweep near the surface, not dangling arms.
const FLOAT_ARM_OUT: Vector3 = Vector3(-0.08, 0.62, 0.48)
const FLOAT_ARM_FORE: Vector3 = Vector3(0.32, -0.22, 0.50)
## Scull amplitude: primarily a lateral outward/inward sweep with a small press and forward/back
## catch. Upper arm stays relatively stable; the forearm/hand does the readable sculling work.
const FLOAT_SCULL_FORE_LAT: float = 0.28
const FLOAT_SCULL_FORE_AXIS: float = 0.08
const FLOAT_SCULL_FORE_BELLY: float = 0.06
const FLOAT_SCULL_ARM_LAT: float = 0.06
const FLOAT_SCULL_ARM_BELLY: float = 0.04
## The legs hang under the body and make a gentle alternating tread. Thigh points down and slightly
## forward; knee bends and extends subtly; foot follows the shin with a small ankle action.
const FLOAT_THIGH_DOWN: float = 0.82
const FLOAT_THIGH_FORWARD: float = 0.46
const FLOAT_KNEE_BASE: float = 0.72
const FLOAT_KNEE_KICK: float = 0.28
const FLOAT_SPLAY: float = 0.18
const FLOAT_KICK_SWING: float = 0.10
const FLOAT_FOOT_LIFT: float = 0.14

## Every bone this file writes a key for, so a water pose is complete and nothing is left holding a
## walking pose across the crossfade.
const CHAIN_BONES: Array[String] = [
	"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
	"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
	"RightShoulder", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToes",
	"RightUpLeg", "RightLeg", "RightFoot", "RightToes",
]
## Without these there is no humanoid body to swim with, so the caller keeps its own fallback.
const REQUIRED_BONES: Array[String] = [
	"Hips", "Neck", "Head",
	"LeftArm", "LeftForeArm", "RightArm", "RightForeArm",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "RightUpLeg", "RightLeg", "RightFoot",
]
## The child each *torso* bone is aimed through. Bone indices are resolved by name on the rig that
## is handed in, never assumed. Limbs are posed by `_swing` instead, which needs no table.
const AIM_CHILD: Dictionary = {
	"Hips": "Neck", "Spine": "Neck", "Chest": "Neck", "UpperChest": "Neck",
	"Neck": "Head", "Head": "Head_end",
}

## One arm's front-crawl stroke, as directions in the body's own frame:
##   x = along the body towards the head (the direction of travel),
##   y = out to that arm's own side,
##   z = under the body (towards the pool floor).
## Both arms read this same table, half a cycle apart. The phases are the stroke itself:
##
##   0.00 entry        hand enters in front of the shoulder, elbow soft, palm down
##   0.08 glide        arm reaches long under the water, elbow nearly straight
##   0.20 catch        elbow stays high, forearm drops towards vertical -- the paddle is set
##   0.32 pull         forearm sweeps down and back under the shoulder
##   0.44 mid-pull     hand passes under the chest, close to the centreline, elbow high
##   0.53 push         hand drives back past the chest, arm opening
##   0.60 finish       hand beside the hip, arm nearly straight, body rolled to that side
##   0.68 exit         elbow breaks the surface first and lifts, hand still relaxed below it
##   0.76 lift         elbow carried high and out over the water, hand hanging behind it
##   0.84 recovery     elbow leads forward, hand still below and behind the elbow
##   0.90 reach        hand swings forward beside the shoulder, arm opening
##   0.95 reach        hand carries forward over the water, arm nearly extended
##   0.98 approach     hand about to enter, still slightly above the surface
##   1.00 entry        closes on 0.00 with no seam
##
## The exit-to-entry stretch is 40% of the cycle, and the elbow is out of the body line (z
## negative) from 0.76 on: a recovery that stays under the water is the thing that makes a swim
## look like floating.
##
## The rows are read as directions, not as weights, and are normalised before they are blended
## (`_keyed_directions`). That keeps the *rate* a segment sweeps constant between rows: an
## accidentally short row would otherwise whip the segment through a huge angle per frame while
## its numbers barely changed.
const STROKE_KEYS: Array = [
	[0.00, Vector3(0.90, 0.24, 0.16), Vector3(0.86, 0.16, 0.44)],
	[0.08, Vector3(0.96, 0.20, 0.14), Vector3(0.97, 0.13, 0.20)],
	[0.20, Vector3(0.86, 0.28, 0.40), Vector3(-0.08, 0.20, 0.96)],
	[0.32, Vector3(0.54, 0.36, 0.74), Vector3(-0.42, 0.16, 0.88)],
	[0.44, Vector3(0.10, 0.40, 0.90), Vector3(-0.70, 0.10, 0.70)],
	[0.53, Vector3(-0.34, 0.38, 0.84), Vector3(-0.84, 0.08, 0.54)],
	[0.60, Vector3(-0.62, 0.28, 0.72), Vector3(-0.90, 0.06, 0.44)],
	[0.68, Vector3(-0.42, 0.46, 0.06), Vector3(-0.78, 0.18, 0.30)],
	[0.76, Vector3(-0.20, 0.85, -0.60), Vector3(-0.60, 0.32, -0.18)],
	[0.84, Vector3(0.10, 0.85, -0.60), Vector3(-0.35, 0.45, -0.20)],
	[0.90, Vector3(0.35, 0.85, -0.55), Vector3(-0.10, 0.42, -0.14)],
	[0.95, Vector3(0.62, 0.58, -0.28), Vector3(0.34, 0.26, 0.00)],
	[0.98, Vector3(0.82, 0.30, -0.06), Vector3(0.76, 0.18, 0.20)],
	[1.00, Vector3(0.90, 0.24, 0.16), Vector3(0.86, 0.16, 0.44)],
]


## The body's pitch off standing, in radians, for whichever clip: the two are different postures and
## the logs and QA quote them.
static func body_pitch(stroking: bool) -> float:
	return BODY_PITCH if stroking else FLOAT_PITCH


## Measures everything the cycle needs from the pose that is currently applied. The caller must have
## the rig's idle pose on screen: the body axes and every bone's reference orientation are read from
## the pose the learner actually stands in.
##
## Returns {} when the rig cannot support an authored swim (no arm or leg chain), and the caller
## keeps its own fallback rather than getting a half-posed swimmer.
static func settings(skeleton: Skeleton3D) -> Dictionary:
	if skeleton == null or skeleton.get_bone_count() == 0:
		return {}
	var bones: Dictionary = {}
	for bone_name: String in CHAIN_BONES:
		var index: int = skeleton.find_bone(bone_name)
		if index >= 0:
			bones[bone_name] = index
	for required: String in REQUIRED_BONES:
		if not bones.has(required):
			return {}
	var scale: float = skeleton.global_transform.basis.get_scale().x
	if scale <= 0.0:
		return {}
	var result: Dictionary = {}
	result["bones"] = bones
	result["scale"] = scale
	var up: Vector3 = (skeleton.global_transform.basis.inverse() * Vector3.UP).normalized()
	var hips: int = int(bones["Hips"])
	var hips_origin: Vector3 = skeleton.get_bone_global_pose(hips).origin
	var neck_origin: Vector3 = skeleton.get_bone_global_pose(int(bones["Neck"])).origin
	var spine: Vector3 = neck_origin - hips_origin
	if spine.length_squared() < 1e-10:
		return {}
	spine = spine.normalized()
	# The idle pose has to be standing: the whole cycle is a rotation away from it, so a rig handed
	# in mid-jump or mid-walk would otherwise author a swimmer that starts upside down.
	if spine.dot(up) < 0.5:
		return {}
	result["up"] = up
	result["spine"] = spine
	var forward: Vector3 = _forward_from_feet(skeleton, bones, up)
	if forward.length_squared() < 0.5:
		forward = skeleton.global_transform.basis.inverse() * Vector3.FORWARD
		forward -= up * forward.dot(up)
		if forward.length_squared() < 1e-8:
			return {}
	forward = forward.normalized()
	result["forward"] = forward
	# The child's own right, not the rig's. `forward x up`, because a right-handed basis has
	# right x up = back and Godot's forward is -Z: taking `up x forward` here yields the *left*,
	# and every lateral target built from it -- the clavicle leads, the arms' out-to-the-side
	# component, the float's scull -- comes out mirrored, so the arms swing across the chest
	# instead of staying in their own half of the body.
	result["right"] = forward.cross(up).normalized()
	result["hips_origin"] = hips_origin
	var reference: Dictionary = {}
	var aim_dir: Dictionary = {}
	for bone_name: String in AIM_CHILD.keys():
		if not bones.has(bone_name):
			continue
		var child_name: String = str(AIM_CHILD[bone_name])
		if not bones.has(child_name):
			continue
		var bone: int = int(bones[bone_name])
		var child: int = int(bones[child_name])
		var direction: Vector3 = (
			skeleton.get_bone_global_pose(child).origin - skeleton.get_bone_global_pose(bone).origin
		)
		if direction.length_squared() < 1e-12:
			continue
		reference[bone] = skeleton.get_bone_global_pose(bone).basis.orthonormalized()
		aim_dir[bone] = direction.normalized()
	result["reference"] = reference
	result["aim_dir"] = aim_dir
	var idle_local: Array[Quaternion] = []
	for bone: int in skeleton.get_bone_count():
		idle_local.append(skeleton.get_bone_pose_rotation(bone))
	result["idle_local"] = idle_local
	return result


## Builds one clip. `stroking` picks the full alternating crawl; otherwise the float.
## The pose is written as absolute local rotations, so playback reconstructs exactly what was
## measured here whatever the animation player was doing before.
static func author(
	skeleton: Skeleton3D, options: Dictionary, clip_name: String, cycle: float,
	stroking: bool = true
) -> Animation:
	var clip: Animation = Animation.new()
	clip.resource_name = clip_name
	clip.loop_mode = Animation.LOOP_LINEAR
	if skeleton == null or options.is_empty() or cycle <= 0.0:
		return clip
	var bones: Dictionary = options["bones"]
	var authored: Array[int] = []
	for bone_name: String in CHAIN_BONES:
		if bones.has(bone_name):
			authored.append(int(bones[bone_name]))
	if authored.is_empty():
		return clip
	clip.length = cycle
	var tracks: Dictionary = {}
	for bone: int in authored:
		var track: int = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("%s:%s" % [skeleton.name, skeleton.get_bone_name(bone)]))
		clip.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		tracks[bone] = track
	for sample: int in SAMPLES + 1:
		var phase: float = float(sample) / float(SAMPLES)
		_reset_to_idle(skeleton, options)
		if stroking:
			_pose_stroke(skeleton, options, phase)
		else:
			_pose_float(skeleton, options, phase)
		var at: float = cycle * phase
		for bone: int in authored:
			clip.track_insert_key(
				int(tracks[bone]), at, skeleton.get_bone_pose_rotation(bone).normalized()
			)
	return clip


## One sample of the stroke: the prone body rolled into the catch, both arms on the stroke table
## half a cycle apart, and the trailing flutter.
static func _pose_stroke(skeleton: Skeleton3D, options: Dictionary, phase: float) -> void:
	var up: Vector3 = options["up"]
	var forward: Vector3 = options["forward"]
	var right: Vector3 = options["right"]
	var body_axis: Vector3 = (up * cos(BODY_PITCH) + forward * sin(BODY_PITCH)).normalized()
	var belly: Vector3 = (forward * cos(BODY_PITCH) - up * sin(BODY_PITCH)).normalized()
	var wave: float = BODY_WAVE * sin(TAU * phase)
	var axis: Vector3 = body_axis.rotated(right, wave)
	# The kick leaves from the body line, so it is measured off the waved axis, and it swings in the
	# true vertical plane rather than in the body's own tilted frame.
	var lift: Vector3 = (up - axis * up.dot(axis)).normalized()
	# Negative: a positive turn about the body axis lifts the right shoulder, and the roll has to go
	# *down* on the side that is pulling.
	var roll: float = -BODY_ROLL * sin(TAU * (phase + ROLL_LEAD))
	var rolled_right: Vector3 = right.rotated(axis, roll).normalized()
	var rolled_belly: Vector3 = belly.rotated(axis, roll).normalized()
	_pose_torso(skeleton, options, axis, up, roll, HEAD_LIFT)
	for side: String in ["Left", "Right"]:
		_pose_arm(skeleton, options, side, phase, axis, rolled_right, rolled_belly)
		_pose_leg(skeleton, options, side, phase, axis, lift)


## One sample of the treading-water idle: upright, buoyant, and continuously active. The arms
## scull gently near the surface, the legs make a small alternating tread, and the torso breathes
## and bobs. Every channel has its own rhythm/phase offset so the result reads organic, not robotic.
static func _pose_float(skeleton: Skeleton3D, options: Dictionary, phase: float) -> void:
	var up: Vector3 = options["up"]
	var forward: Vector3 = options["forward"]
	var right: Vector3 = options["right"]
	# Buoyancy: a tiny pitch bob plus slow sway/roll. Different frequencies keep the body alive
	# without bouncing or rocking like a metronome.
	var bob: float = FLOAT_BOB * sin(TAU * phase * 2.0)
	var body_axis: Vector3 = (up * cos(FLOAT_PITCH + bob) + forward * sin(FLOAT_PITCH + bob)).normalized()
	var sway: float = FLOAT_SWAY * sin(TAU * phase * 1.0 + 0.4)
	var axis: Vector3 = body_axis.rotated(right, sway)
	var roll: float = FLOAT_ROLL * sin(TAU * phase * 1.0 + 1.2)
	var rolled_right: Vector3 = right.rotated(axis, roll).normalized()
	var belly: Vector3 = (forward * cos(FLOAT_PITCH + bob) - up * sin(FLOAT_PITCH + bob)).normalized()
	var rolled_belly: Vector3 = belly.rotated(axis, roll).normalized()
	_pose_torso(skeleton, options, axis, up, roll, FLOAT_HEAD_LIFT)
	# Breathing: small chest lift, independent from bob/scull/kick.
	var bones: Dictionary = options["bones"]
	if bones.has("Chest"):
		var chest: int = int(bones["Chest"])
		var chest_pose: Transform3D = skeleton.get_bone_global_pose(chest)
		var breath: float = FLOAT_BREATH * sin(TAU * phase * 2.0 + 0.8)
		skeleton.set_bone_global_pose(
			chest, Transform3D(Basis(rolled_right, breath) * chest_pose.basis, chest_pose.origin)
		)
		_refresh(skeleton)
	for side: String in ["Left", "Right"]:
		_pose_float_arm(skeleton, options, side, phase, axis, rolled_right, rolled_belly)
		_pose_float_leg(skeleton, options, side, phase, axis, up, rolled_right)


## The torso and head, shared by both clips: the pelvis laid on the body axis, the spine unwinding
## the roll progressively, and the head carried level with its own lift.
static func _pose_torso(
	skeleton: Skeleton3D, options: Dictionary, axis: Vector3, up: Vector3, roll: float,
	head_lift: float
) -> void:
	var bones: Dictionary = options["bones"]
	var hips: int = int(bones["Hips"])
	var hips_origin: Vector3 = options["hips_origin"]
	_aim(skeleton, hips, hips_origin, hips_origin + axis, options)
	_twist(skeleton, hips, axis, roll * HIP_ROLL_SHARE)
	_refresh(skeleton)
	# Each segment inherits the one above it and carries a little more of the roll, so the shoulders
	# end up with the full roll and the pelvis with less than half of it.
	for segment: Array in [["Spine", 0.62], ["Chest", 0.85], ["UpperChest", 1.0]]:
		if not bones.has(str(segment[0])):
			continue
		var bone: int = int(bones[str(segment[0])])
		var origin: Vector3 = skeleton.get_bone_global_pose(bone).origin
		_aim(skeleton, bone, origin, origin + axis, options)
		_twist(skeleton, bone, axis, roll * float(segment[1]))
		_refresh(skeleton)
	var head_dir: Vector3 = (axis * cos(head_lift) + up * sin(head_lift)).normalized()
	var neck: int = int(bones["Neck"])
	var neck_origin: Vector3 = skeleton.get_bone_global_pose(neck).origin
	_aim(skeleton, neck, neck_origin, neck_origin + head_dir, options)
	_refresh(skeleton)
	if bones.has("Head") and options["aim_dir"].has(int(bones["Head"])):
		var head: int = int(bones["Head"])
		var head_origin: Vector3 = skeleton.get_bone_global_pose(head).origin
		_aim(skeleton, head, head_origin, head_origin + head_dir, options)
		_refresh(skeleton)


## Stroke arms. The clavicle leads a little, then the upper arm and the forearm are swung onto the
## table's directions. The left arm reads the table half a cycle behind the right, which is the
## whole of the alternating stroke.
static func _pose_arm(
	skeleton: Skeleton3D, options: Dictionary, side: String, phase: float,
	axis: Vector3, rolled_right: Vector3, rolled_belly: Vector3
) -> void:
	var bones: Dictionary = options["bones"]
	var side_sign: float = 1.0 if side == "Right" else -1.0
	var arm_phase: float = fposmod(phase + (0.0 if side == "Right" else ARM_OFFSET), 1.0)
	var aims: Dictionary = _keyed_directions(STROKE_KEYS, arm_phase)
	var upper: Vector3 = aims["upper"] as Vector3
	var fore: Vector3 = aims["fore"] as Vector3
	var lateral: Vector3 = rolled_right * side_sign
	var upper_dir: Vector3 = (
		axis * upper.x + lateral * upper.y + rolled_belly * upper.z
	).normalized()
	var fore_dir: Vector3 = (
		axis * fore.x + lateral * fore.y + rolled_belly * fore.z
	).normalized()
	# A small, coupled clavicle motion: forward and down as the hand sweeps back, up and back as the
	# arm recovers. It keeps the shoulder girdle from reading as a rigid socket.
	var shoulder: String = "%sShoulder" % side
	if bones.has(shoulder):
		var shoulder_dir: Vector3 = (
			lateral + axis * (upper.x * 0.20) + rolled_belly * (upper.z * 0.16)
		).normalized()
		_swing_name(skeleton, bones, shoulder, "%sArm" % side, shoulder_dir)
		_refresh(skeleton)
	_swing_name(skeleton, bones, "%sArm" % side, "%sForeArm" % side, upper_dir)
	_refresh(skeleton)
	_hinge_name(
		skeleton, bones, "%sArm" % side, "%sForeArm" % side, "%sHand" % side, fore_dir
	)
	_refresh(skeleton)


## Stroke legs: both trail along the body with a continuous flutter from the hips. The knee keeps a
## soft fold and deepens it once per kick as the foot comes up, so the shin trails the thigh instead
## of the whole leg swinging like a stick. The foot follows the shin, which points the toes.
static func _pose_leg(
	skeleton: Skeleton3D, options: Dictionary, side: String, phase: float,
	axis: Vector3, lift: Vector3
) -> void:
	var bones: Dictionary = options["bones"]
	var offset: float = 0.0 if side == "Left" else 0.5
	var kick: float = TAU * (phase * KICKS_PER_CYCLE + offset)
	var swing: float = KICK_ARM * sin(kick)
	var flex: float = KNEE_FLEX * clampf(0.30 + 0.80 * sin(kick + 1.0), 0.0, 1.0)
	var thigh_dir: Vector3 = (-axis + lift * swing).normalized()
	var shin_dir: Vector3 = (thigh_dir + lift * flex).normalized()
	var foot_dir: Vector3 = (shin_dir - axis * 0.18).normalized()
	_swing_name(skeleton, bones, "%sUpLeg" % side, "%sLeg" % side, thigh_dir)
	_refresh(skeleton)
	_hinge_name(
		skeleton, bones, "%sUpLeg" % side, "%sLeg" % side, "%sFoot" % side, shin_dir
	)
	_refresh(skeleton)
	_swing_name(skeleton, bones, "%sFoot" % side, "%sToes" % side, foot_dir)
	_refresh(skeleton)


## Float arms: purposeful horizontal sculling near the water surface. The upper arm stays relatively
## stable; the forearm and hand sweep outward and inward in a smooth oval path. This is treading-water
## support, not waving or freestyle recovery. Phase-offset arms keep balance without mirrored robotics.
static func _pose_float_arm(
	skeleton: Skeleton3D, options: Dictionary, side: String, phase: float,
	axis: Vector3, rolled_right: Vector3, rolled_belly: Vector3
) -> void:
	var bones: Dictionary = options["bones"]
	var side_sign: float = 1.0 if side == "Right" else -1.0
	var lateral: Vector3 = rolled_right * side_sign
	# 0.5 offset gives alternating balance. sin drives outward/inward sweep, cos drives the small
	# press/catch so the hand traces an oval rather than a line.
	var p: float = TAU * (phase * FLOAT_SCULL_CYCLES + (0.0 if side == "Right" else 0.5))
	var sweep: float = sin(p)                  # outward / inward
	var press: float = cos(p)                  # small down-press / up-recovery
	var catch: float = sin(p + PI * 0.5)       # slight forward/back shape to the oval
	var upper: Vector3 = (
		FLOAT_ARM_OUT.x * axis + FLOAT_ARM_OUT.y * lateral + FLOAT_ARM_OUT.z * rolled_belly
		+ lateral * (FLOAT_SCULL_ARM_LAT * sweep)
		+ rolled_belly * (FLOAT_SCULL_ARM_BELLY * catch)
	).normalized()
	# Forearm does the readable scull: lateral sweep primary, small axis press, tiny belly shape.
	# Keep elbow bent by never letting the forearm align with the upper arm.
	var fore: Vector3 = (
		FLOAT_ARM_FORE.x * axis + FLOAT_ARM_FORE.y * lateral + FLOAT_ARM_FORE.z * rolled_belly
		+ lateral * (FLOAT_SCULL_FORE_LAT * sweep)
		+ axis * (FLOAT_SCULL_FORE_AXIS * press)
		+ rolled_belly * (FLOAT_SCULL_FORE_BELLY * catch)
	).normalized()
	_swing_name(skeleton, bones, "%sArm" % side, "%sForeArm" % side, upper)
	_refresh(skeleton)
	_stabilize_arm_roll(skeleton, bones, "%sArm" % side, "%sForeArm" % side, upper, rolled_belly)
	_refresh(skeleton)
	_hinge_name(
		skeleton, bones, "%sArm" % side, "%sForeArm" % side, "%sHand" % side, fore
	)
	_refresh(skeleton)


## Float legs: gentle alternating tread to keep the body buoyant. Not a flutter kick - small thigh
## swing, soft knee bend/extend, and a little ankle/foot action. Timed independently from the arms.
static func _pose_float_leg(
	skeleton: Skeleton3D, options: Dictionary, side: String, phase: float,
	axis: Vector3, up: Vector3, rolled_right: Vector3
) -> void:
	var bones: Dictionary = options["bones"]
	var side_sign: float = 1.0 if side == "Right" else -1.0
	var down: Vector3 = -up
	var offset: float = 0.0 if side == "Left" else 0.5
	var p: float = TAU * (phase * FLOAT_KICK_CYCLES + offset)
	var swing: float = sin(p)
	var bend: float = 0.5 + 0.5 * sin(p + 0.8) # 0..1, offset so bend doesn't mirror swing exactly
	var thigh_dir: Vector3 = (
		down * FLOAT_THIGH_DOWN
		+ axis * (FLOAT_THIGH_FORWARD + FLOAT_KICK_SWING * swing)
		+ rolled_right * side_sign * FLOAT_SPLAY
	).normalized()
	var knee: float = FLOAT_KNEE_BASE + FLOAT_KNEE_KICK * bend
	var shin_dir: Vector3 = (thigh_dir - axis * knee + down * 0.12).normalized()
	var foot_lift: float = FLOAT_FOOT_LIFT * sin(p + 1.3)
	var foot_dir: Vector3 = (shin_dir - up * (0.18 + foot_lift) + axis * (0.05 * bend)).normalized()
	_swing_name(skeleton, bones, "%sUpLeg" % side, "%sLeg" % side, thigh_dir)
	_refresh(skeleton)
	_hinge_name(
		skeleton, bones, "%sUpLeg" % side, "%sLeg" % side, "%sFoot" % side, shin_dir
	)
	_refresh(skeleton)
	_swing_name(skeleton, bones, "%sFoot" % side, "%sToes" % side, foot_dir)
	_refresh(skeleton)


## Samples the stroke table at `at`, with a light ease across each span.
##
## Rows are normalised first: a row is a direction, and blending rows of different lengths would
## make the segment speed up and slow down for no reason the stroke asks for. Within a span the
## blend is only a third of the way towards a smoothstep: a full ease-in-out concentrates all of a
## span's rotation into its middle (1.5x the average rate), which is what makes a wide arm arc read
## as a snap instead of a stroke.
static func _keyed_directions(keys: Array, at: float) -> Dictionary:
	for index: int in keys.size() - 1:
		var start: Array = keys[index]
		var end: Array = keys[index + 1]
		var from: float = float(start[0])
		var to: float = float(end[0])
		if at < from or at > to:
			continue
		var span: float = maxf(to - from, 0.0001)
		var raw: float = (at - from) / span
		var t: float = lerpf(raw, smoothstep(0.0, 1.0, raw), EASE_MIX)
		return {
			"upper": (start[1] as Vector3).normalized().lerp((end[1] as Vector3).normalized(), t),
			"fore": (start[2] as Vector3).normalized().lerp((end[2] as Vector3).normalized(), t),
		}
	var last: Array = keys[keys.size() - 1]
	return {"upper": (last[1] as Vector3).normalized(), "fore": (last[2] as Vector3).normalized()}


## Swings a limb segment onto `to`, starting from the direction it currently points.
##
## This is the whole limb solution. Because the arc starts from the pose the segment inherited from
## its parent, the segment keeps the rig's own roll: the upper arm carries the shoulder girdle's
## rotation, the forearm carries the upper arm's, and the elbow ends up a pure hinge in the plane
## through the two segments. No twist is invented, so the boxes of a low-poly arm stay aligned and
## the joint does not read as a kink. The parent chain must already be posed and refreshed.
static func _swing(skeleton: Skeleton3D, bone: int, child: int, to: Vector3) -> void:
	if to.length_squared() < 1e-10:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var from: Vector3 = skeleton.get_bone_global_pose(child).origin - pose.origin
	if from.length_squared() < 1e-12:
		return
	var arc: Quaternion = Quaternion(from.normalized(), to.normalized())
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(arc) * pose.basis, pose.origin))


## `_swing` by bone name, with the child resolved on the rig. A rig missing either bone is left
## alone rather than half-posed.
static func _swing_name(
	skeleton: Skeleton3D, bones: Dictionary, bone_name: String, child_name: String, to: Vector3
) -> void:
	if not bones.has(bone_name) or not bones.has(child_name):
		return
	_swing(skeleton, int(bones[bone_name]), int(bones[child_name]), to)


## Rotates the middle joint of a three-bone chain about its *hinge* only.
##
## `parent` is the bone above the joint (upper arm/thigh), `bone` is the joint itself (forearm/
## shin) and `child` is the bone below it (hand/foot). The hinge is the cross product of the
## incoming segment and the segment that is currently leaving the joint, so turning about it
## bends the joint without changing the plane the chain lies in and without introducing any roll
## into the bone's own basis. `_swing` would instead use the shortest arc between those two
## directions; when the two planes differ even a little its axis is not the elbow's, and the
## low-poly forearm box twists against the upper-arm box -- the broken-looking elbow.
## The angle is taken geometrically and clamped so a degenerate target can never flip the joint.
static func _hinge(
	skeleton: Skeleton3D, parent: int, bone: int, child: int, to: Vector3
) -> void:
	if to.length_squared() < 1e-10:
		return
	var parent_pose: Transform3D = skeleton.get_bone_global_pose(parent)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var incoming: Vector3 = pose.origin - parent_pose.origin
	var outgoing: Vector3 = skeleton.get_bone_global_pose(child).origin - pose.origin
	if incoming.length_squared() < 1e-12 or outgoing.length_squared() < 1e-12:
		return
	incoming = incoming.normalized()
	outgoing = outgoing.normalized()
	var hinge: Vector3 = incoming.cross(outgoing)
	if hinge.length_squared() < 1e-8:
		# Straight chain: use the plane the target asks for instead of an undefined axis.
		hinge = incoming.cross(to.normalized())
	if hinge.length_squared() < 1e-8:
		return
	hinge = hinge.normalized()
	var target: Vector3 = to.normalized()
	var angle: float = atan2(
		hinge.dot(outgoing.cross(target)), outgoing.dot(target)
	)
	angle = clampf(angle, -deg_to_rad(145.0), deg_to_rad(145.0))
	skeleton.set_bone_global_pose(
		bone, Transform3D(Basis(hinge, angle) * pose.basis, pose.origin)
	)


## `_hinge` by bone name. A rig missing any of the three bones is left alone rather than half-posed.
static func _hinge_name(
	skeleton: Skeleton3D, bones: Dictionary, parent_name: String, bone_name: String,
	child_name: String, to: Vector3
) -> void:
	if not bones.has(parent_name) or not bones.has(bone_name) or not bones.has(child_name):
		return
	_hinge(
		skeleton, int(bones[parent_name]), int(bones[bone_name]), int(bones[child_name]), to
	)


## Removes twist accumulated by a shortest-arc swing. The float arm's upper arm sweeps slowly
## through a small range; swinging it by shortest arc can roll it around its own axis, and that roll
## shows up as a broken-looking forearm because the hinge below inherits it. After the swing, rotate
## the bone around its own direction until its basis X (the axis the forearm roll check reads) is as
## aligned as it can be with `reference` projected onto the plane perpendicular to the bone.
static func _stabilize_arm_roll(
	skeleton: Skeleton3D, bones: Dictionary, bone_name: String, child_name: String,
	direction: Vector3, reference: Vector3
) -> void:
	if not bones.has(bone_name) or not bones.has(child_name):
		return
	var bone: int = int(bones[bone_name])
	var child: int = int(bones[child_name])
	var dir: Vector3 = direction.normalized()
	if dir.length_squared() < 1e-10:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var current: Vector3 = pose.basis.x - dir * pose.basis.x.dot(dir)
	var wanted: Vector3 = reference - dir * reference.dot(dir)
	if current.length_squared() < 1e-8 or wanted.length_squared() < 1e-8:
		return
	current = current.normalized()
	wanted = wanted.normalized()
	var angle: float = atan2(dir.dot(current.cross(wanted)), current.dot(wanted))
	if absf(angle) < 1e-5:
		return
	skeleton.set_bone_global_pose(
		bone, Transform3D(Basis(dir, angle) * pose.basis, pose.origin)
	)


## Rotates `bone` until the vector from it to its aim child points from `from` to `to`, keeping the
## idle pose's twist. Only the torso uses this now: it rotates a little from the idle pose, where
## the shortest arc is stable, and its twist is what rolls the body.
static func _aim(
	skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, options: Dictionary
) -> void:
	var target: Vector3 = to - from
	if target.length_squared() < 1e-12:
		return
	var reference: Dictionary = options["reference"]
	var aims: Dictionary = options["aim_dir"]
	if not reference.has(bone) or not aims.has(bone):
		return
	var arc: Quaternion = Quaternion(aims[bone] as Vector3, target.normalized())
	skeleton.set_bone_global_pose(
		bone, Transform3D(Basis(arc) * (reference[bone] as Basis), from)
	)


## Rolls a bone about the body's long axis without moving it off that axis. `_aim` can only choose
## the segment's direction, not its twist, so this is how the spine itself rolls and the shoulders
## swing out of the water. The bone's origin lies on the axis, so keeping it fixed is exact.
static func _twist(skeleton: Skeleton3D, bone: int, axis: Vector3, angle: float) -> void:
	if absf(angle) < 1e-5 or axis.length_squared() < 1e-8:
		return
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	skeleton.set_bone_global_pose(
		bone, Transform3D(Basis(axis.normalized(), angle) * pose.basis, pose.origin)
	)


## Every bone back to the idle pose, so a bone this file does not pose (a hand, a toe) is written
## as the idle rotation rather than whatever the previous frame left behind.
static func _reset_to_idle(skeleton: Skeleton3D, options: Dictionary) -> void:
	var idle: Array[Quaternion] = options["idle_local"]
	for bone: int in mini(idle.size(), skeleton.get_bone_count()):
		skeleton.set_bone_pose_rotation(bone, idle[bone])


static func _refresh(skeleton: Skeleton3D) -> void:
	skeleton.force_update_all_bone_transforms()


## The body's heading, taken from the feet in the idle pose: the average toe direction projected
## level. A rig that will not give one falls back to the caller's world forward.
static func _forward_from_feet(skeleton: Skeleton3D, bones: Dictionary, up: Vector3) -> Vector3:
	var sum: Vector3 = Vector3.ZERO
	for side: String in ["Left", "Right"]:
		if not bones.has("%sToes" % side) or not bones.has("%sFoot" % side):
			continue
		var toes: int = int(bones["%sToes" % side])
		var foot: int = int(bones["%sFoot" % side])
		var step: Vector3 = (
			skeleton.get_bone_global_pose(toes).origin - skeleton.get_bone_global_pose(foot).origin
		)
		step -= up * step.dot(up)
		if step.length_squared() > 1e-10:
			sum += step.normalized()
	if sum.length_squared() < 1e-8:
		return Vector3.ZERO
	sum -= up * sum.dot(up)
	return sum.normalized() if sum.length_squared() > 1e-8 else Vector3.ZERO
