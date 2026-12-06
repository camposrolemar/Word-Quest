extends SceneTree
## Bakes KayKit Walking animations onto the Kenney characterMedium rig.
## Uses corrected rest-pose compensation with proper quaternion multiplication order.

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_SCENE: String = "res://assets/models/animations/kaykit/Rig_Medium_MovementBasic.glb"
const OUT_DIR: String = "res://resources/animation"
const SAMPLES: int = 48

const CLIP_NAMES: Array[String] = ["Walking_A", "Walking_B", "Walking_C"]

const BONE_MAP: Dictionary = {
	"Hips": "hips",
	"Spine": "spine",
	"Chest": "chest",
	"Head": "head",
	"LeftArm": "upperarm.l",
	"LeftForeArm": "lowerarm.l",
	"LeftHand": "hand.l",
	"RightArm": "upperarm.r",
	"RightForeArm": "lowerarm.r",
	"RightHand": "hand.r",
	"LeftUpLeg": "upperleg.l",
	"LeftLeg": "lowerleg.l",
	"LeftFoot": "foot.l",
	"LeftToes": "toes.l",
	"RightUpLeg": "upperleg.r",
	"RightLeg": "lowerleg.r",
	"RightFoot": "foot.r",
	"RightToes": "toes.r",
}

var _failures: int = 0
var _target: Skeleton3D = null
var _source: Skeleton3D = null
var _R: Quaternion = Quaternion.IDENTITY

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var target_rig: Dictionary = _load_rig(TARGET_SCENE)
	_target = target_rig.get("skeleton") as Skeleton3D
	if _target == null:
		print("BAKE: cannot load the target rig")
		quit(1)
		return
	print("BAKE target '%s': %d bones" % [_target.name, _target.get_bone_count()])

	var source_rig: Dictionary = _load_rig(SOURCE_SCENE)
	_source = source_rig.get("skeleton") as Skeleton3D
	var player: AnimationPlayer = source_rig.get("player") as AnimationPlayer
	if _source == null or player == null:
		print("BAKE: cannot load the source rig")
		quit(1)
		return
	print("BAKE source '%s': %d bones" % [_source.name, _source.get_bone_count()])

	# Wait for tree processing
	await process_frame
	await process_frame

	# Compute R from skeleton global transforms (not Hips rest poses)
	var skel_src_rot: Quaternion = _source.global_transform.basis.get_rotation_quaternion()
	var skel_tgt_rot: Quaternion = _target.global_transform.basis.get_rotation_quaternion()
	_R = skel_tgt_rot.inverse() * skel_src_rot
	print("Source skeleton rotation: %s" % str(skel_src_rot))
	print("Target skeleton rotation: %s" % str(skel_tgt_rot))
	print("R (source->target): %s" % str(_R))
	print("R angle: %.1f degrees" % rad_to_deg(2.0 * acos(clampf(absf(_R.w), 0.0, 1.0))))

	# Also compute R from Hips rest for comparison
	var src_hips_rest: Quaternion = _source.get_bone_global_rest(_source.find_bone("hips")).basis.get_rotation_quaternion()
	var tgt_hips_rest: Quaternion = _target.get_bone_global_rest(_target.find_bone("Hips")).basis.get_rotation_quaternion()
	var R_hips: Quaternion = tgt_hips_rest * src_hips_rest.inverse()
	print("R from Hips rest: %s (angle %.1f deg)" % [str(R_hips), rad_to_deg(2.0 * acos(clampf(absf(R_hips.w), 0.0, 1.0)))])

	_report_mapping()
	for clip_name in CLIP_NAMES:
		_bake(clip_name, _source, player)
	print("")
	print("BAKE RESULT: %s (%d issue(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)

func _bake(clip_name: String, source: Skeleton3D, player: AnimationPlayer) -> void:
	var clip_found: bool = false
	for lib_name in player.get_animation_library_list():
		var lib = player.get_animation_library(lib_name)
		if lib.has_animation(clip_name):
			clip_found = true
			break
	if not clip_found:
		_fail("%s: clip not found in source" % clip_name)
		return
	var animation: Animation = player.get_animation(clip_name)
	print("")
	print("=== %s (%.3fs, %d tracks) ===" % [clip_name, animation.length, animation.get_track_count()])
	player.play(clip_name)
	var source_rest: Dictionary = {}
	for source_bone: String in BONE_MAP.values():
		var index: int = source.find_bone(source_bone)
		if index < 0:
			_fail("%s: source has no bone '%s'" % [clip_name, source_bone])
			continue
		source_rest[source_bone] = source.get_bone_global_rest(index).basis.get_rotation_quaternion()
	var target_rest: Dictionary = {}
	var order: Array[int] = []
	for target_bone: String in BONE_MAP.keys():
		var index: int = _target.find_bone(target_bone)
		if index < 0:
			_fail("%s: target has no bone '%s'" % [clip_name, target_bone])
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
	var max_deviation: float = 0.0
	var extreme_bones: Array[String] = []
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		_source.force_update_all_bone_transforms()
		var globals: Dictionary = {}
		for bone_index: int in order:
			var bone_name: String = _target.get_bone_name(bone_index)
			var source_bone: String = String(BONE_MAP[bone_name])
			# CORRECTED: rest inverse first, then current
			var delta_src: Quaternion = (source_rest[source_bone] as Quaternion).inverse() * _global_rotation(source, source.find_bone(source_bone))
			# Transform delta to target space
			var delta_tgt: Quaternion = _R * delta_src * _R.inverse()
			# Target rest
			var q_tgt_rest: Quaternion = target_rest[bone_name] as Quaternion
			# CORRECTED: rest first, then delta
			var wanted: Quaternion = (q_tgt_rest * delta_tgt).normalized()
			globals[bone_index] = wanted
			var parent: int = _target.get_bone_parent(bone_index)
			var parent_global: Quaternion = Quaternion.IDENTITY
			if globals.has(parent):
				parent_global = globals[parent]
			elif parent >= 0:
				parent_global = _target.get_bone_global_rest(parent).basis.get_rotation_quaternion()
			var local: Quaternion = (parent_global.inverse() * wanted).normalized()
			moved = maxf(moved, (1.0 - absf(local.w)) * 2.0)
			var deviation: float = rad_to_deg(2.0 * acos(clampf(absf((wanted * q_tgt_rest.inverse()).w), 0.0, 1.0)))
			if deviation > max_deviation:
				max_deviation = deviation
				if deviation > 90.0:
					extreme_bones.append("%s@%.3fs=%.1fdeg" % [bone_name, at, deviation])
			baked.track_insert_key(tracks[bone_name], at, local)
	print("  largest rotation away from rest: %.1f degrees" % rad_to_deg(2.0 * asin(clampf(sqrt(moved), 0.0, 1.0))))
	print("  max deviation from target rest: %.1f degrees" % max_deviation)
	if extreme_bones.size() > 0:
		print("  EXTREME rotations (>90 deg): %s" % str(extreme_bones))
	if moved < 0.0001:
		_fail("%s: the source animation never moved; nothing was transferred" % clip_name)
	_report_pose(baked)
	var snake_name: String = clip_name.to_snake_case()
	var path: String = "%s/%s.tres" % [OUT_DIR, snake_name]
	var error: int = ResourceSaver.save(baked, path)
	if error != OK:
		_fail("%s: could not save %s (error %d)" % [clip_name, path, error])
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
