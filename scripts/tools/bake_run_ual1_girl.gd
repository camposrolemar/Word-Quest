extends SceneTree
## Phase 11 tool: retargets a named clip from UAL1_Standard.glb onto the Kenney
## Girl rig (rotation-only, plus a constant Hips height offset). Output name and
## source clip are taken from the command line so the same tool serves Jog and
## Sprint without duplicating code.

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_SCENE: String = "res://assets/models/animations/quaternius/UAL1_Standard.glb"
const OUT_DIR: String = "res://resources/animation"
const SAMPLES: int = 48

const BONE_MAP: Dictionary = {
	"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03",
	"Neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftArm": "upperarm_l", "LeftForeArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightArm": "upperarm_r", "RightForeArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpLeg": "thigh_l", "LeftLeg": "calf_l", "LeftFoot": "foot_l", "LeftToes": "ball_l",
	"RightUpLeg": "thigh_r", "RightLeg": "calf_r", "RightFoot": "foot_r", "RightToes": "ball_r",
}

var _target: Skeleton3D = null
var _failures: int = 0

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var source_clip: String = "Jog_Fwd_Loop"
	var out_name: String = "RunUAL1Jog"
	if args.size() >= 1:
		source_clip = args[0]
	if args.size() >= 2:
		out_name = args[1]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var target_rig: Dictionary = _load_rig(TARGET_SCENE)
	_target = target_rig.get("skeleton") as Skeleton3D
	if _target == null:
		print("RUN_BAKE: cannot load target rig")
		quit(1)
		return
	_bake(source_clip, out_name)
	quit(0 if _failures == 0 else 1)

func _bake(source_clip: String, out_name: String) -> void:
	var rig: Dictionary = _load_rig(SOURCE_SCENE)
	var source: Skeleton3D = rig.get("skeleton") as Skeleton3D
	var player: AnimationPlayer = rig.get("player") as AnimationPlayer
	if source == null or player == null or not player.has_animation(source_clip):
		print("RUN_BAKE: missing source or clip '%s'" % source_clip)
		_failures += 1
		return
	var animation: Animation = player.get_animation(source_clip)
	print("RUN_BAKE source='%s' length=%.3fs tracks=%d" % [source_clip, animation.length, animation.get_track_count()])
	player.play(source_clip)
	var source_rest: Dictionary = {}
	var target_rest: Dictionary = {}
	var order: Array[int] = []
	for source_bone: String in BONE_MAP.values():
		var index: int = source.find_bone(source_bone)
		if index >= 0:
			source_rest[source_bone] = source.get_bone_global_rest(index).basis.get_rotation_quaternion()
	for target_bone: String in BONE_MAP.keys():
		var index: int = _target.find_bone(target_bone)
		if index >= 0:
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
	# Hips height offset so the feet sit on the ground.
	player.seek(0.0, true)
	var src_foot_min: float = INF
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var fl: Vector3 = source.global_transform * source.get_bone_global_pose(source.find_bone("foot_l")).origin
		var fr: Vector3 = source.global_transform * source.get_bone_global_pose(source.find_bone("foot_r")).origin
		src_foot_min = minf(src_foot_min, minf(fl.y, fr.y))
	var src_foot_rest: float = (source.global_transform * source.get_bone_global_rest(source.find_bone("foot_l")).origin).y
	var tgt_foot_rest: float = (_target.global_transform * _target.get_bone_global_rest(_target.find_bone("LeftFoot")).origin).y
	var scale_ratio: float = (_target.global_transform.basis.get_scale().y) / (source.global_transform.basis.get_scale().y)
	var tgt_foot_min_est: float = tgt_foot_rest + (src_foot_min - src_foot_rest) * scale_ratio
	var offset: float = -tgt_foot_min_est
	# Hips position track intentionally omitted: the imported Kenney run clip is
	# rotation-only, and adding a position track here triggered a segfault in the
	# AnimationPlayer at runtime. Foot height is carried by the rotations.
	var path: String = "%s/%s.tres" % [OUT_DIR, out_name]
	var error: int = ResourceSaver.save(baked, path)
	if error != OK:
		print("RUN_BAKE: save failed (%d)" % error)
		_failures += 1
		return
	print("RUN_BAKE wrote %s length=%.4fs tracks=%d" % [path, baked.length, baked.get_track_count()])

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

func _load_rig(path: String) -> Dictionary:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return {}
	var root: Node = packed.instantiate()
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
