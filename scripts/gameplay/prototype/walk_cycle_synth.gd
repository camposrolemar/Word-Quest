class_name WalkCycleSynth
extends RefCounted
## Builds a walk gait for a rig out of the two clips that rig already ships.
##
## Why this exists rather than a real walk clip: the approved learner avatar is Kenney's
## `characterMedium`, and its free tier ships idle, run and jump only -- measured, not assumed,
## by `measure_models.gd`. The two genuinely free walk sources staged in `assets/models/` ride
## different skeletons:
##
##   * KayKit `Rig_Medium_MovementBasic.glb` has `Walking_A/B/C`, but on its own 23-bone rig.
##   * Quaternius `UAL1_Standard.glb` has `Walk`, but `measure_models.gd` measures it binding
##     **0** of its 56 tracks to the Kenney rig (and 56 of 56 to the Quaternius body).
##
## Retargeting across those rigs means a humanoid BoneMap plus rest-pose compensation between a
## 58-bone rig and a 23- or 65-bone one, and the result can only be judged by eye. This project
## has no live-eye verification step, so the honest move is the documented fallback: build the
## walk from the rig's *own* clips, where every key is a rotation the rig is already known to be
## able to make, and no bone axis or rest pose has to be guessed.
##
## The gait, per bone, is:
##
##     walk_bone(t) = slerp( run_pose(u), idle_pose(0), IDLE_BLEND * hold_weight )   [t = u retimed]
##     walk_pos(t)  = first_key + (run_pos(u) - first_key) * BOB_SCALE               [translation]
##
## i.e. the pack's own run motion, damped toward the pack's own standing pose, with the pelvis travel
## flattened, the cycle stretched to a walk cadence, and the cycle's *timing* warped so the stance
## lasts as long as a walk's does. The legs are held at weight 0: their motion is the part the skate
## measurement validates, and blending it away is what makes a foot travel with the body rather than
## over the ground. It is deliberately **not** an authored walk cycle, and neither the report nor the
## in-game readout claims it is.
##
## The pose samples are handed in rather than read from the Animation here, because they are
## taken from the *skeleton's* posed bones (`Skeleton3D.get_bone_pose_rotation`) after seeking the
## source clip: that is the same quantity a rotation track writes, and it keeps this file free of
## any rig-specific knowledge -- it works in bone indices, not bone names.

## How far the blended key travels from the run pose toward the standing pose, on the bones that are
## blended at all. This is the upper body: the arms swing less in a walk than in a run, and the torso
## is calmer. The legs are held at the source motion instead (see `walker`), because that is the part
## the skate measurement validates -- blending the stance leg straightens the knee and pushes the
## ankle forwards as the hip swing carries it back, which makes the foot travel with the body rather
## than over the ground. `gait_report()` prints the planted fraction, the ankle lift and the knee
## range per clip so the choice stays a measurement.
const IDLE_BLEND: float = 0.40
## A walk cycle takes longer than a run cycle. The stride stays the source run's (the thigh's swing
## is not damped), so this is set from the measured authored speed: the walk clip has to come out
## authored for about 1.2 m/s, i.e. a step a walk takes, not a jog.
const PERIOD_SCALE: float = 1.15
## The pelvis's vertical travel is the part of a run that reads as "airborne". Damping it is what
## stops the blended cycle from looking like a jog with small steps.
const BOB_SCALE: float = 0.75
## How much of the output cycle has at least one foot down. A walk never leaves the ground; this
## run clip is airborne for a measured 36% of its cycle, so the airborne phases are squeezed into
## the remainder, which turns a hop per step into a brief pass.
const WALK_DOWN_SHARE: float = 0.93
## Keys written per cycle per track. 24 is well above the 8-12 keys an imported cycle carries, so
## the blend cannot alias, and it is still a handful of quaternions per bone.
const SAMPLES: int = 24


## Blends the run's sampled poses toward the standing pose and returns the walk clip. Track paths
## and track types come from `run`; `track_bones[track]` is the skeleton bone that track drives,
## or -1 when the track is not a bone rotation.
##
## `phase_weights` holds the bones that must keep the source motion exactly: a bone listed there is
## not blended at all, which is how the legs are protected from the upper-body damping. Bones missing
## from it are blended toward the standing pose by `idle_blend`. `warp` maps each source phase to the
## output phase it is written at, which is how the cycle is re-timed; an empty warp keeps uniform
## spacing. Both are empty for a rig whose legs could not be resolved, and then this is a plain
## damped run cycle rather than a walk.
static func build(
	run: Animation,
	track_bones: PackedInt32Array,
	standing: Array,
	sampled: Array,
	idle_blend: float = IDLE_BLEND,
	period_scale: float = PERIOD_SCALE,
	bob_scale: float = BOB_SCALE,
	phase_weights: Dictionary = {},
	warp: PackedFloat32Array = PackedFloat32Array()
) -> Animation:
	var walk: Animation = Animation.new()
	walk.resource_name = "Walk (synthesized from idle + run)"
	walk.loop_mode = Animation.LOOP_LINEAR
	if run.length <= 0.0 or sampled.is_empty():
		return walk
	walk.length = run.length * period_scale
	var count: int = sampled.size()
	for track: int in run.get_track_count():
		var bone: int = track_bones[track] if track < track_bones.size() else -1
		match run.track_get_type(track):
			Animation.TYPE_ROTATION_3D:
				if bone < 0:
					_copy_as_is(walk, run, track, period_scale)
				else:
					var profile: PackedFloat32Array = phase_weights.get(bone, PackedFloat32Array())
					_blend_rotations(
						walk, run, track, bone, standing, sampled, idle_blend, profile, warp
					)
			Animation.TYPE_POSITION_3D:
				_damp_positions(walk, run, track, bob_scale, warp, run.length)
			_:
				_copy_as_is(walk, run, track, period_scale)
	return walk


## Where a source phase is written in the output cycle: `warp` is indexed by source phase, and an
## empty warp stretches the source uniformly (which is what a plain `period_scale` does).
static func _phase_time(length: float, phase: float, warp: PackedFloat32Array) -> float:
	var at: float = clampf(phase, 0.0, 1.0)
	if warp.size() < 2:
		return length * at
	var position: float = at * float(warp.size())
	var index: int = mini(int(floor(position)), warp.size() - 1)
	var next: int = mini(index + 1, warp.size() - 1)
	return length * lerpf(warp[index], warp[next], clampf(position - float(index), 0.0, 1.0))


static func _blend_rotations(
	walk: Animation, run: Animation, track: int, bone: int, standing: Array, sampled: Array,
	blend: float, profile: PackedFloat32Array, warp: PackedFloat32Array
) -> void:
	var out_track: int = walk.add_track(Animation.TYPE_ROTATION_3D)
	walk.track_set_path(out_track, run.track_get_path(track))
	walk.track_set_interpolation_type(out_track, Animation.INTERPOLATION_LINEAR)
	# The standing pose is the same key for every sample, so the blend is a pure amplitude
	# reduction toward it -- the run's timing and phase are kept, which is the point.
	var target: Quaternion = standing[bone]
	var count: int = sampled.size()
	# A profile is sampled on the same phase grid as `sampled`, so index for index.
	var uses_profile: bool = not profile.is_empty() and profile.size() == count
	for sample: int in count:
		var frame: Array = sampled[sample]
		var posed: Quaternion = frame[bone]
		var weight: float = blend * profile[sample] if uses_profile else blend
		walk.track_insert_key(
			out_track,
			_phase_time(walk.length, float(sample) / float(count), warp),
			# Keep every key unit length: repeated slerps drift a few ULPs.
			posed.slerp(target, weight).normalized()
		)
	# Close the loop with the first key's own value, so a cycle wraps without a seam.
	var closing: Quaternion = walk.track_get_key_value(out_track, 0)
	walk.track_insert_key(out_track, walk.length, closing)


static func _damp_positions(
	walk: Animation, run: Animation, track: int, scale: float, warp: PackedFloat32Array,
	source_length: float
) -> void:
	var out_track: int = walk.add_track(Animation.TYPE_POSITION_3D)
	walk.track_set_path(out_track, run.track_get_path(track))
	walk.track_set_interpolation_type(out_track, run.track_get_interpolation_type(track))
	if run.track_get_key_count(track) == 0:
		return
	var rest: Vector3 = run.track_get_key_value(track, 0)
	for key: int in run.track_get_key_count(track):
		var posed: Vector3 = run.track_get_key_value(track, key)
		walk.track_insert_key(
			out_track,
			_phase_time(walk.length, run.track_get_key_time(track, key) / source_length, warp),
			rest + (posed - rest) * scale
		)


static func _copy_as_is(walk: Animation, run: Animation, track: int, period_scale: float) -> void:
	var out_track: int = walk.add_track(run.track_get_type(track))
	walk.track_set_path(out_track, run.track_get_path(track))
	walk.track_set_interpolation_type(out_track, run.track_get_interpolation_type(track))
	for key: int in run.track_get_key_count(track):
		walk.track_insert_key(
			out_track,
			run.track_get_key_time(track, key) * period_scale,
			run.track_get_key_value(track, key)
		)


## Least-squares slope of `values` against `times`. Kept for the cadence measurement's own
## regression checks, where a line through the planted samples is the quantity under test.
static func slope(times: PackedFloat32Array, values: PackedFloat32Array) -> float:
	if times.size() != values.size() or times.size() < 2:
		return 0.0
	var mean_t: float = 0.0
	var mean_v: float = 0.0
	for i: int in times.size():
		mean_t += times[i]
		mean_v += values[i]
	mean_t /= float(times.size())
	mean_v /= float(values.size())
	var numerator: float = 0.0
	var denominator: float = 0.0
	for i: int in times.size():
		var dt: float = times[i] - mean_t
		numerator += dt * (values[i] - mean_v)
		denominator += dt * dt
	return 0.0 if is_zero_approx(denominator) else numerator / denominator
