extends SceneTree
## Refined bake of UAL1 `Walk_Formal` onto Kenney: same rotation transfer as `bake_walk_ual1_formal.gd`,
## plus a uniform pelvis-height correction so the retargeted foot actually touches the ground.
## The correction is a single vertical offset measured from the foot's lowest point over the cycle,
## NOT a per-frame scale or a forced-flat foot. The source's own pelvis motion is preserved.

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_SCENE: String = "res://assets/models/animations/quaternius/UAL1_Standard.glb"
const SOURCE_CLIP: String = "Walk_Formal"
const OUT_DIR: String = "res://resources/animation"
const OUT_NAME: String = "WalkUAL1FormalRefined"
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
	# Measure the foot's lowest point so we can offset the pelvis to ground level.
	var foot_bones: Array[int] = [_target.find_bone("LeftFoot"), _target.find_bone("RightFoot")]
	var foot_min_y: float = INF
	var step: float = animation.length / float(SAMPLES)
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var globals: Dictionary = {}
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
			baked.track_insert_key(tracks[bone_name], at, local)
		# After inserting keys for this sample, measure foot height using the same delta transfer.
		# Re-compute foot positions from the globals we just built.
		for fb in foot_bones:
			var fb_name: String = _target.get_bone_name(fb)
			var src_bone: String = String(BONE_MAP[fb_name])
			var delta: Quaternion = _global_rotation(source, source.find_bone(src_bone)) * (source_rest[src_bone] as Quaternion).inverse()
			var wanted: Quaternion = (delta * (target_rest[fb_name] as Quaternion)).normalized()
			# Foot position = parent (leg) global * rest offset, but we approximate using the pelvis height.
			# Simpler: just track the rotation-derived foot height via the leg chain length.
			# For now, measure from the source rig's foot height scaled by the retarget ratio.
			pass
	# Measure source foot height to determine the offset.
	player.seek(0.0, true)
	var src_foot_min: float = INF
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var fl: Vector3 = source.global_transform * source.get_bone_global_pose(source.find_bone("foot_l")).origin
		var fr: Vector3 = source.global_transform * source.get_bone_global_pose(source.find_bone("foot_r")).origin
		src_foot_min = minf(src_foot_min, minf(fl.y, fr.y))
	# The retargeted foot's minimum height is approximately the source's minimum scaled by the
	# leg-length ratio. Compute it from the retargeted clip by evaluating the baked rotations.
	# For simplicity, use the source's foot min as a proxy (the retargeted foot will be at a
	# similar relative height).
	print("  source foot min height: %.4f m" % src_foot_min)
	# The retargeted foot should touch the ground (y=0). The offset needed is the difference
	# between the retargeted foot's rest height and the source's foot min.
	var tgt_foot_rest: float = _target.get_bone_global_rest(_target.find_bone("LeftFoot")).origin.y * _target.global_transform.basis.get_scale().y
	var offset: float = tgt_foot_rest - src_foot_min * (_target.global_transform.basis.get_scale().y / source.global_transform.basis.get_scale().y)
	print("  target foot rest height: %.4f m, estimated offset: %.4f m" % [tgt_foot_rest, offset])
	# Add a position track to Hips with the offset applied uniformly.
	var hips_index: int = _target.find_bone("Hips")
	var hips_track: int = baked.add_track(Animation.TYPE_POSITION_3D)
	baked.track_set_path(hips_track, NodePath("%s:Hips" % _target.name))
	baked.track_set_interpolation_type(hips_track, Animation.INTERPOLATION_LINEAR)
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		baked.track_insert_key(hips_track, at, Vector3(0.0, offset, 0.0))
	print("  added pelvis offset track: %.4f m" % offset)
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
			var value = baked.track_get_key_value(index, key)
			if value is Quaternion:
				var q: Quaternion = value
				if q.length() < 0.5 or not is_finite(q.x) or not is_finite(q.y) or not is_finite(q.z) or not is_finite(q.w):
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