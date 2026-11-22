class_name RunCycleAuthor
extends RefCounted
## Procedural IK run cycle for the Girl. Applies poses directly to the skeleton
## each frame (no Animation resource injection, avoiding the Phase 11 crash).
##
## Phase 14: world-space foot locking during stance. The stance foot's world
## position is captured at stance entry and held constant; IK solves toward that
## locked target. Swing uses the analytic arc.

const DUTY: float = 0.38
const LIFT: float = 0.06
const TOE_OFF_PITCH: float = 12.0
const TRACK: float = 0.06
const SWAY: float = 0.012
const HEEL_SHARE: float = 0.2
const REACH: float = 0.97

static func settings(skeleton: Skeleton3D, legs: Dictionary, head: int, speed: float, stride: float) -> Dictionary:
	var p: Dictionary = {}
	if skeleton == null or head < 0:
		return p
	var hips: int = int(legs.get("hips", -1))
	if hips < 0:
		return p
	var scale: float = skeleton.global_transform.basis.get_scale().x
	if scale <= 0.0:
		return p
	var up: Vector3 = (skeleton.global_transform.basis.inverse() * Vector3.UP).normalized()
	if up.length_squared() < 0.5:
		return p
	var hips_origin: Vector3 = skeleton.get_bone_global_pose(hips).origin
	var forward: Vector3 = Vector3.FORWARD
	var sum: Vector3 = Vector3.ZERO
	for side: String in ["left", "right"]:
		var chain: Dictionary = legs[side]
		var dir: Vector3 = skeleton.get_bone_global_pose(int(chain["toe"])).origin - skeleton.get_bone_global_pose(int(chain["foot"])).origin
		dir -= up * dir.dot(up)
		if dir.length_squared() > 1e-6:
			sum += dir.normalized()
	var f: Vector3 = sum - up * sum.dot(up)
	if f.length_squared() > 1e-6:
		forward = f.normalized()
	var right: Vector3 = forward.cross(up).normalized()
	p["up"] = up
	p["forward"] = forward
	p["right"] = right
	p["scale"] = scale
	p["hips"] = hips
	p["hips_rest"] = hips_origin
	p["hips_basis"] = skeleton.get_bone_global_pose(hips).basis.orthonormalized()
	p["stride"] = stride / scale
	p["duty"] = DUTY
	p["speed"] = speed / scale
	p["cycle"] = (stride / scale) / ((speed / scale) * DUTY)
	p["lift"] = LIFT / scale
	p["track"] = TRACK / scale
	p["sway"] = SWAY / scale
	p["reference"] = {}
	p["idle_dir"] = {}
	for side: String in ["left", "right"]:
		var chain: Dictionary = legs[side]
		var bones: Array[int] = [int(chain["thigh"]), int(chain["knee"]), int(chain["foot"]), int(chain["toe"])]
		for index: int in 3:
			var bone: int = bones[index]
			p["reference"][bone] = skeleton.get_bone_global_pose(bone).basis.orthonormalized()
			p["idle_dir"][bone] = (skeleton.get_bone_global_pose(bones[index + 1]).origin - skeleton.get_bone_global_pose(bone).origin).normalized()
		p["reference"][bones[3]] = skeleton.get_bone_global_pose(bones[3]).basis.orthonormalized()
		p["thigh_%s" % side] = bones[0]
		p["knee_%s" % side] = bones[1]
		p["foot_%s" % side] = bones[2]
		p["toe_%s" % side] = bones[3]
		p["toe_pose_%s" % side] = skeleton.get_bone_pose_rotation(bones[3])
		p["l1_%s" % side] = skeleton.get_bone_global_pose(bones[0]).origin.distance_to(skeleton.get_bone_global_pose(bones[1]).origin)
		p["l2_%s" % side] = skeleton.get_bone_global_pose(bones[1]).origin.distance_to(skeleton.get_bone_global_pose(bones[2]).origin)
		p["foot_length"] = skeleton.get_bone_global_pose(bones[2]).origin.distance_to(skeleton.get_bone_global_pose(bones[3]).origin)
	p["ankle_z"] = skeleton.get_bone_global_pose(int(legs["left"]["foot"])).origin.dot(up)
	p["hip_joint_z"] = skeleton.get_bone_global_pose(int(legs["left"]["thigh"])).origin.dot(up)
	var l1: float = float(p["l1_left"]); var l2: float = float(p["l2_left"])
	var reach: float = REACH * (l1 + l2)
	var half: float = float(p["stride"]) * 0.5
	var vertical: float = sqrt(maxf(reach * reach - half * half, 0.0))
	p["bob"] = maxf(0.0, float(p["hip_joint_z"]) - (float(p["ankle_z"]) + vertical))
	p["reach_used"] = vertical / (l1 + l2)
	p["ankle_rest"] = hips_origin + up * (float(p["ankle_z"]) - hips_origin.dot(up))
	return p

## state: persistent dict held by the caller. Tracks locked foot world positions.
## Keys: "locked_left" (Vector3 or null), "locked_right" (Vector3 or null),
##       "prev_phase_left", "prev_phase_right" (float).
static func apply(skeleton: Skeleton3D, params: Dictionary, phase: float, state: Dictionary) -> void:
	if params.is_empty() or skeleton == null:
		return
	var up: Vector3 = params["up"]
	var forward: Vector3 = params["forward"]
	var right: Vector3 = params["right"]
	var hips: int = int(params["hips"])
	var hips_rest: Vector3 = params["hips_rest"]
	var hips_basis: Basis = params["hips_basis"]
	var bob: float = float(params["bob"])
	var hip_z: float = float(params["hip_joint_z"])
	var duty: float = float(params["duty"])
	var sway: float = float(params["sway"])
	var hips_origin: Vector3 = hips_rest + up * (_hip_height(phase, hip_z, bob) - hip_z) + right * (sway * sin(TAU * phase))
	skeleton.set_bone_global_pose(hips, Transform3D(hips_basis, hips_origin))
	# Process each foot
	for side: String in ["left", "right"]:
		var thigh: int = int(params["thigh_%s" % side])
		var knee: int = int(params["knee_%s" % side])
		var foot: int = int(params["foot_%s" % side])
		var toe: int = int(params["toe_%s" % side])
		var l1: float = float(params["l1_%s" % side])
		var l2: float = float(params["l2_%s" % side])
		var lateral: float = -1.0 if side == "left" else 1.0
		var side_phase: float = fposmod(phase + (0.0 if side == "left" else 0.5), 1.0)
		var locked_key: String = "locked_%s" % side
		var prev_key: String = "prev_%s" % side
		var prev_phase: float = float(state.get(prev_key, side_phase))
		var in_stance: bool = side_phase < duty
		var was_stance: bool = prev_phase < duty
		var entering_stance: bool = in_stance and not was_stance
		var ankle: Vector3
		var pitch: float = 0.0
		if entering_stance:
			# Lock the analytic touchdown pose (u = 0), not the last rendered swing
			# frame: a frame can land mid-swing, and locking that airborne ankle left
			# the whole stance floating by up to 21 mm (Phase 14.2).
			var plant: Dictionary = _foot_target(0.0, params)
			state[locked_key] = skeleton.global_transform * (
				params["ankle_rest"]
				+ forward * float(plant["forward"])
				+ right * float(plant["lateral"])
				+ up * (float(plant["height"]) - float(params["ankle_z"]))
			)
		if in_stance and state.has(locked_key) and state[locked_key] != null:
			# Solve toward the locked world position. The planted foot is held flat:
			# the imported shoe's lowest sole vertex sits ~0.038 m behind the toe
			# joint, so any stance pitch rotates the real contact point (up to 17 mm
			# of slide and a 9 mm lift at toe-off, Phase 14.2). A flat plant makes the
			# lock rigid - the sole point cannot move.
			var locked_world: Vector3 = state[locked_key] as Vector3
			ankle = skeleton.global_transform.affine_inverse() * locked_world
		else:
			# Swing: analytic arc.
			var aim: Dictionary = _foot_target(side_phase, params)
			ankle = params["ankle_rest"] + forward * float(aim["forward"]) + right * float(aim["lateral"]) + up * (float(aim["height"]) - float(params["ankle_z"]))
			pitch = float(aim["pitch"])
			state[locked_key] = null
		# IK solve
		var hip_joint: Vector3 = hips_origin
		var v: Vector3 = ankle - hip_joint
		var distance: float = clampf(v.length(), absf(l1 - l2) + 1e-6, l1 + l2 - 1e-6)
		var along: Vector3 = v.normalized()
		var a: float = (l1 * l1 - l2 * l2 + distance * distance) / (2.0 * distance)
		var bend: float = sqrt(maxf(l1 * l1 - a * a, 0.0))
		var pole: Vector3 = forward - along * forward.dot(along)
		if pole.length_squared() < 1e-8:
			pole = up
		var knee_at: Vector3 = hip_joint + along * a + pole.normalized() * bend
		_aim(skeleton, thigh, hip_joint, knee_at, params)
		_aim(skeleton, knee, knee_at, ankle, params)
		var toe_dir: Vector3 = _toe_direction(forward, up, right, pitch, lateral, float(params["foot_length"]))
		_aim(skeleton, foot, ankle, ankle + toe_dir, params)
		skeleton.set_bone_pose_rotation(toe, params["toe_pose_%s" % side])
		state[prev_key] = side_phase
	# Single skeleton update at the end (optimization)
	skeleton.force_update_all_bone_transforms()

static func _hip_height(phase: float, hip_z: float, bob: float) -> float:
	return hip_z - bob * 0.5 * (1.0 + cos(TAU * 2.0 * phase))

static func _foot_target(phase: float, params: Dictionary) -> Dictionary:
	var at: float = fposmod(phase, 1.0)
	var stride: float = float(params["stride"])
	var duty: float = float(params["duty"])
	var ankle_z: float = float(params["ankle_z"])
	var lift: float = float(params["lift"])
	var foot_length: float = float(params["foot_length"])
	var track: float = float(params["track"])
	var lateral: float = 1.0
	var forward: float = 0.0
	var height: float = ankle_z
	var pitch: float = 0.0
	if at < duty:
		# Flat planted stance. See the note in apply(): pitching the planted foot
		# moved the real shoe sole because its lowest vertex is behind the toe joint.
		forward = stride * 0.5 - (at / duty) * stride
		height = ankle_z
	else:
		var w: float = (at - duty) / (1.0 - duty)
		forward = -stride * 0.5 + smoothstep(0.0, 1.0, w) * stride
		# Ankle articulation lives in the swing only, and returns to flat at both
		# ends so the plant and the lift-off are continuous.
		pitch = deg_to_rad(TOE_OFF_PITCH) * sin(PI * w)
		height += lift * sin(PI * w)
		height += _roll_lift(pitch, foot_length)
	return {"forward": forward, "lateral": lateral * track, "height": height, "pitch": pitch}

static func _roll_lift(pitch: float, foot_length: float) -> float:
	if pitch > 0.0:
		return foot_length * sin(pitch)
	return foot_length * HEEL_SHARE * -sin(pitch)

static func _toe_direction(forward: Vector3, up: Vector3, right: Vector3, pitch: float, lateral: float, foot_length: float) -> Vector3:
	var dir: Vector3 = (forward + right * (0.05 * lateral)).normalized()
	dir = dir * cos(pitch) - up * sin(pitch)
	return dir.normalized()

static func _aim(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, params: Dictionary) -> void:
	var target: Vector3 = to - from
	if target.length_squared() < 1e-12:
		return
	var ref: Dictionary = params["reference"]
	var idle: Dictionary = params["idle_dir"]
	var from_dir: Vector3 = idle[bone]
	var reference_basis: Basis = ref[bone]
	var arc: Quaternion = Quaternion(from_dir, target.normalized())
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(arc) * reference_basis, from))
