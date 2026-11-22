extends SceneTree

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_SCENE: String = "res://assets/models/animations/quaternius/UAL1_Standard.glb"
const SOURCE_CLIP: String = "Walk"
const OUT_DIR: String = "res://resources/animation"
const OUT_NAME: String = "WalkUAL1Refined2"
const SAMPLES: int = 48

const BONE_MAP: Dictionary = {
	"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03",
	"Neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftArm": "upperarm_l", "LeftForeArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightArm": "upperarm_r", "RightForeArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpLeg": "thigh_l", "LeftLeg": "calf_l", "LeftFoot": "foot_l", "LeftToes": "ball_l",
	"RightUpLeg": "thigh_r", "RightLeg": "calf_r", "RightFoot": "foot_r", "RightToes": "ball_r",
}

var _failures: int = 0
var _target: Skeleton3D = null

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var target_rig: Dictionary = _load_rig(TARGET_SCENE)
	_target = target_rig.get("skeleton") as Skeleton3D
	if _target == null:
		print("BAKE: cannot load the target rig")
		quit(1)
		return
	print("BAKE target '%s': %d bones" % [_target.name, _target.get_bone_count()])
	_report_mapping()
	_bake()
	print("")
	print("BAKE RESULT: %s (%d issue(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)

func _bake() -> void:
	var rig: Dictionary = _load_rig(SOURCE_SCENE)
	var source: Skeleton3D = rig.get("skeleton") as Skeleton3D
	var player: AnimationPlayer = rig.get("player") as AnimationPlayer
	if source == null or player == null:
		_fail("cannot load the source rig")
		return
	if not player.has_animation(SOURCE_CLIP):
		_fail("source has no animation '%s'" % SOURCE_CLIP)
		return
	var animation: Animation = player.get_animation(SOURCE_CLIP)
	print("")
	print("=== %s from '%s' (%.3fs, %d tracks) ===" % [OUT_NAME, SOURCE_CLIP, animation.length, animation.get_track_count()])
	player.play(SOURCE_CLIP)
	var source_rest: Dictionary = {}
	for source_bone: String in BONE_MAP.values():
		var index: int = source.find_bone(source_bone)
		if index < 0:
			_fail("source has no bone '%s'" % source_bone)
			continue
		source_rest[source_bone] = source.get_bone_global_rest(index).basis.get_rotation_quaternion()
	var target_rest: Dictionary = {}
	var order: Array[int] = []
	for target_bone: String in BONE_MAP.keys():
		var index: int = _target.find_bone(target_bone)
		if index < 0:
			_fail("target has no bone '%s'" % target_bone)
			continue
		target_rest[target_bone] = _target.get_bone_global_rest(index).basis.get_rotation_quaternion()
		order.append(index)
	order.sort()
	var baked: Animation = Animation.new()
	baked.loop_mode = Animation.LOOP_LINEAR
	baked.length = animation.length
	var tracks: Dictionary = {}
	for bone_index: int in order:
		var bone_name: String = _target.get_bone_name(bone_index)
		var track: int = baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(track, NodePath("%s:%s" % [_target.name, bone_name]))
		baked.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		tracks[bone_name] = track
	var step: float = animation.length / float(SAMPLES)
	var moved: float = 0.0
	# First pass: compute all bone rotations for all samples.
	var all_rotations: Dictionary = {}  # sample -> { bone_name -> Quaternion }
	var all_globals: Dictionary = {}
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var globals: Dictionary = {}
		var locals: Dictionary = {}
		for bone_index: int in order:
			var bone_name: String = _target.get_bone_name(bone_index)
			var source_bone: String = String(BONE_MAP[bone_name])
			var delta: Quaternion = _global_rotation(source, source.find_bone(source_bone)) * (source_rest[source_bone] as Quaternion).inverse()
			var wanted: Quaternion = (delta * (target_rest[bone_name] as Quaternion)).normalized()
			globals[bone_index] = wanted
			var parent: int = _target.get_bone_parent(bone_index)
			var parent_global: Quaternion = Quaternion.IDENTITY
			if globals.has(parent):
				parent_global = globals[parent]
			elif parent >= 0:
				parent_global = _target.get_bone_global_rest(parent).basis.get_rotation_quaternion()
			var local: Quaternion = (parent_global.inverse() * wanted).normalized()
			locals[bone_name] = local
			moved = maxf(moved, (1.0 - absf(local.w)) * 2.0)
		all_rotations[sample] = locals
		all_globals[sample] = globals
	# Identify stance knee rotations (average of samples where foot is near ground).
	# For each leg, find the stance-phase knee rotation (when foot is at minimum height).
	# We'll use the source animation's foot height to determine stance vs swing.
	var foot_l_src: int = source.find_bone("foot_l")
	var foot_r_src: int = source.find_bone("foot_r")
	var stance_knee_l: Quaternion = Quaternion.IDENTITY
	var stance_knee_r: Quaternion = Quaternion.IDENTITY
	var stance_count_l: int = 0
	var stance_count_r: int = 0
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var fl: Vector3 = source.global_transform * source.get_bone_global_pose(foot_l_src).origin
		var fr: Vector3 = source.global_transform * source.get_bone_global_pose(foot_r_src).origin
		# If foot is near its minimum height, it's in stance.
		# Use a simple threshold: if foot_y < 0.15 (source scale), it's stance.
		if fl.y < 0.15:
			stance_knee_l = stance_knee_l.slerp(all_rotations[sample]["LeftLeg"], 1.0 / float(stance_count_l + 1))
			stance_count_l += 1
		if fr.y < 0.15:
			stance_knee_r = stance_knee_r.slerp(all_rotations[sample]["RightLeg"], 1.0 / float(stance_count_r + 1))
			stance_count_r += 1
	# If no stance samples found, use identity (no blend).
	if stance_count_l == 0:
		stance_knee_l = all_rotations[0]["LeftLeg"]
	if stance_count_r == 0:
		stance_knee_r = all_rotations[0]["RightLeg"]
	print("  stance samples: L=%d R=%d" % [stance_count_l, stance_count_r])
	# Second pass: insert keys, blending swing-phase knee rotations toward stance.
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		var locals: Dictionary = all_rotations[sample]
		for bone_name: String in locals:
			var local: Quaternion = locals[bone_name]
			# For knee bones during swing, blend toward stance knee (reduces excessive flexion).
			if bone_name == "LeftLeg" or bone_name == "RightLeg":
				# Determine if this sample is in swing (foot not near ground).
				var is_swing: bool = true
				player.seek(at, true)
				var foot_bone: int = source.find_bone("foot_l") if bone_name == "LeftLeg" else source.find_bone("foot_r")
				var foot_y: float = (source.global_transform * source.get_bone_global_pose(foot_bone).origin).y
				if foot_y < 0.15:
					is_swing = false
				if is_swing:
					var stance_knee: Quaternion = stance_knee_l if bone_name == "LeftLeg" else stance_knee_r
					local = local.slerp(stance_knee, 0.3).normalized()
			baked.track_insert_key(tracks[bone_name], at, local)
	print("  largest rotation away from rest: %.1f degrees" % rad_to_deg(2.0 * asin(clampf(sqrt(moved), 0.0, 1.0))))
	if moved < 0.0001:
		_fail("%s: the source animation never moved; nothing was transferred" % OUT_NAME)
	_report_pose(baked)
	var path: String = "%s/%s.tres" % [OUT_DIR, OUT_NAME]
	var error: int = ResourceSaver.save(baked, path)
	if error != OK:
		_fail("%s: could not save %s (error %d)" % [OUT_NAME, path, error])
		return
	print("  wrote %s (%d tracks, %d keys/track)" % [path, baked.get_track_count(), baked.track_get_key_count(0)])

func _global_rotation(skeleton: Skeleton3D, bone: int) -> Quaternion:
	var chain: Array[int] = []
	var current: int = bone
	while current >= 0:
		chain.append(current)
		current = skeleton.get_bone_parent(current)
	var transform: Transform3D = Transform3D.IDENTITY
	for index: int in range(chain.size() - 1, -1, -1):
		transform = transform * skeleton.get_bone_pose(chain[index])
	return transform.basis.get_rotation_quaternion()

func _report_pose(baked: Animation) -> void:
	for index: int in baked.get_track_count():
		var path: NodePath = baked.track_get_path(index)
		var bone: String = String(path.get_concatenated_subnames())
		if _target.find_bone(bone) < 0:
			_fail("baked track '%s' does not bind to the target" % bone)
			continue
		for key: int in baked.track_get_key_count(index):
			var value: Quaternion = baked.track_get_key_value(index, key)
			if value.length() < 0.5 or not is_finite(value.x) or not is_finite(value.y) or not is_finite(value.z) or not is_finite(value.w):
				_fail("track '%s' key %d is not a unit quaternion" % [bone, key])
	print("  pose check: %d of %d baked track(s) bind" % [baked.get_track_count(), BONE_MAP.size()])

func _report_mapping() -> void:
	var mapped: int = 0
	for bone: String in BONE_MAP.keys():
		if _target.find_bone(bone) >= 0:
			mapped += 1
	print("BAKE mapping: %d of %d Kenney bones mapped" % [mapped, BONE_MAP.size()])
	if mapped != BONE_MAP.size():
		_fail("the target rig is missing mapped bones")

func _load_rig(path: String) -> Dictionary:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return {}
	var root: Node = packed.instantiate()
	if root == null:
		return {}
	self.root.add_child(root)
	var skeleton: Skeleton3D = _find(root, "Skeleton3D") as Skeleton3D
	var player: AnimationPlayer = _find(root, "AnimationPlayer") as AnimationPlayer
	return {"root": root, "skeleton": skeleton, "player": player}

func _find(node: Node, type_name: String) -> Node:
	if node.is_class(type_name):
		return node
	for child: Node in node.get_children():
		var found: Node = _find(child, type_name)
		if found != null:
			return found
	return null

func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)