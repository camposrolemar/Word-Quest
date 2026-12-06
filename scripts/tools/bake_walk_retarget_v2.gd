extends SceneTree
## Bakes KayKit Walking animations onto the Kenney characterMedium rig
## using Godot's native RetargetModifier3D. Prototype - Walking_A only by default.

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_SCENE: String = "res://assets/models/animations/kaykit/Rig_Medium_MovementBasic.glb"
const OUT_DIR: String = "res://resources/animation"
const SAMPLES: int = 48

# Profile bone -> Kenney bone name (target)
const KENNEY_MAP: Dictionary = {
	"Hips": "Hips", "Spine": "Spine", "Chest": "Chest", "UpperChest": "UpperChest",
	"Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftUpperArm": "LeftArm", "LeftLowerArm": "LeftForeArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightUpperArm": "RightArm", "RightLowerArm": "RightForeArm", "RightHand": "RightHand",
	"LeftUpperLeg": "LeftUpLeg", "LeftLowerLeg": "LeftLeg", "LeftFoot": "LeftFoot", "LeftToes": "LeftToes",
	"RightUpperLeg": "RightUpLeg", "RightLowerLeg": "RightLeg", "RightFoot": "RightFoot", "RightToes": "RightToes",
}

# Profile bone -> KayKit bone name (source)
const KAYKIT_MAP: Dictionary = {
	"Hips": "hips", "Spine": "spine", "Chest": "chest",
	"Head": "head",
	"LeftUpperArm": "upperarm.l", "LeftLowerArm": "lowerarm.l", "LeftHand": "hand.l",
	"RightUpperArm": "upperarm.r", "RightLowerArm": "lowerarm.r", "RightHand": "hand.r",
	"LeftUpperLeg": "upperleg.l", "LeftLowerLeg": "lowerleg.l", "LeftFoot": "foot.l", "LeftToes": "toes.l",
	"RightUpperLeg": "upperleg.r", "RightLowerLeg": "lowerleg.r", "RightFoot": "foot.r", "RightToes": "toes.r",
}

# Only bake these clips (set to CLIP_NAMES_ALL for full run)
const CLIP_NAMES: Array[String] = ["Walking_A"]
const CLIP_NAMES_ALL: Array[String] = ["Walking_A", "Walking_B", "Walking_C"]

var _failures: int = 0

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	print("=== Native RetargetModifier3D Bake ===")

	var tgt_packed: PackedScene = load(TARGET_SCENE) as PackedScene
	var src_packed: PackedScene = load(SOURCE_SCENE) as PackedScene
	if tgt_packed == null or src_packed == null:
		_fail("Failed to load packed scenes")
		_quit()
		return

	for clip_name: String in CLIP_NAMES:
		var err: int = await _bake_clip(clip_name, tgt_packed, src_packed)
		if err != OK:
			_fail("Failed to bake %s" % clip_name)

	_quit()

func _bake_clip(clip_name: String, tgt_packed: PackedScene, src_packed: PackedScene) -> int:
	print("\n--- Baking %s ---" % clip_name)
	var tgt_root: Node = tgt_packed.instantiate()
	var src_root: Node = src_packed.instantiate()
	root.add_child(tgt_root)
	root.add_child(src_root)
	await process_frame
	await process_frame

	var tgt_skel: Skeleton3D = _find(tgt_root, "Skeleton3D") as Skeleton3D
	var src_skel: Skeleton3D = _find(src_root, "Skeleton3D") as Skeleton3D
	var src_ap: AnimationPlayer = _find(src_root, "AnimationPlayer") as AnimationPlayer
	if tgt_skel == null or src_skel == null or src_ap == null:
		print("  FAIL: missing nodes")
		_cleanup(tgt_root, src_root)
		return FAILED

	# Rename bones to profile names
	var tgt_old_to_prof: Dictionary = {}
	for prof_name: String in KENNEY_MAP.keys():
		var old_name: String = KENNEY_MAP[prof_name]
		var idx: int = tgt_skel.find_bone(old_name)
		if idx >= 0:
			tgt_old_to_prof[old_name] = prof_name
			tgt_skel.set_bone_name(idx, prof_name)

	var src_rename: Dictionary = {}
	for prof_name: String in KAYKIT_MAP.keys():
		var old_name: String = KAYKIT_MAP[prof_name]
		var idx: int = src_skel.find_bone(old_name)
		if idx >= 0:
			src_rename[old_name] = prof_name
			src_skel.set_bone_name(idx, prof_name)

	_rename_anim_tracks(src_ap, src_rename, src_skel)

	# Setup RetargetModifier3D
	var profile: SkeletonProfileHumanoid = SkeletonProfileHumanoid.new()
	var rm: RetargetModifier3D = RetargetModifier3D.new()
	rm.name = "RetargetMod"
	rm.profile = profile
	rm.use_global_pose = false
	rm.enable = 2 # ROTATION only

	var tgt_global: Transform3D = tgt_skel.global_transform
	var tgt_parent: Node = tgt_skel.get_parent()
	tgt_parent.remove_child(tgt_skel)
	src_skel.add_child(rm)
	rm.add_child(tgt_skel)
	tgt_global.basis = tgt_global.basis.orthonormalized()
	tgt_global.origin = Vector3.ZERO
	tgt_skel.global_transform = tgt_global
	await process_frame
	await process_frame
	await process_frame

	if not src_ap.has_animation(clip_name):
		print("  FAIL: no clip %s" % clip_name)
		_cleanup(tgt_root, src_root)
		return FAILED

	var anim: Animation = src_ap.get_animation(clip_name)
	src_ap.play(clip_name)

	# Build output animation with Kenney bone names
	var baked: Animation = Animation.new()
	baked.loop_mode = Animation.LOOP_LINEAR
	baked.length = anim.length

	# Map profile name -> Kenney original bone name for output tracks
	var prof_to_kenney: Dictionary = {}
	for prof_name: String in KENNEY_MAP.keys():
		prof_to_kenney[prof_name] = KENNEY_MAP[prof_name]

	# Only bake mapped bones that exist in target
	var bone_order: Array[int] = []
	var track_map: Dictionary = {} # bone_index -> track_index
	for prof_name: String in KENNEY_MAP.keys():
		var idx: int = tgt_skel.find_bone(prof_name)
		if idx < 0:
			continue
		bone_order.append(idx)
	bone_order.sort()

	for bone_idx: int in bone_order:
		var prof_name: String = tgt_skel.get_bone_name(bone_idx)
		var kenney_name: String = prof_to_kenney.get(prof_name, prof_name)
		var track: int = baked.add_track(Animation.TYPE_ROTATION_3D)
		baked.track_set_path(track, NodePath("%s:%s" % ["Skeleton3D", kenney_name]))
		baked.track_set_interpolation_type(track, Animation.INTERPOLATION_LINEAR)
		track_map[bone_idx] = track

	# Sample
	var step: float = anim.length / float(SAMPLES)
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(anim.length, float(sample) * step)
		src_ap.seek(at, true)
		await process_frame
		await process_frame
		tgt_skel.force_update_all_bone_transforms()
		for bone_idx: int in bone_order:
			var rot: Quaternion = tgt_skel.get_bone_pose_rotation(bone_idx)
			baked.track_insert_key(track_map[bone_idx], at, rot)

	# Verify motion
	var moved: float = 0.0
	for bone_idx: int in bone_order:
		var track: int = track_map[bone_idx]
		var k0: Quaternion = baked.track_get_key_value(track, 0)
		for k: int in range(1, baked.track_get_key_count(track)):
			var kv: Quaternion = baked.track_get_key_value(track, k)
			var dev: float = rad_to_deg(2.0 * acos(clampf(absf(k0.dot(kv)), 0.0, 1.0)))
			moved = maxf(moved, dev)
	print("  max rotation deviation from first key: %.1f deg" % moved)

	if moved < 0.1:
		print("  FAIL: animation appears static")
		_cleanup(tgt_root, src_root)
		return FAILED

	var out_name: String = clip_name.to_lower().replace("walking_", "walking_") + "_v2.tres"
	# Use clearer naming
	out_name = clip_name.to_snake_case() + "_v2.tres"
	var out_path: String = "%s/%s" % [OUT_DIR, out_name]
	var save_err: int = ResourceSaver.save(baked, out_path)
	if save_err != OK:
		print("  FAIL: save error %d" % save_err)
		_cleanup(tgt_root, src_root)
		return FAILED
	print("  wrote %s (%d tracks, %d keys/track)" % [out_path, baked.get_track_count(), baked.track_get_key_count(0)])

	_cleanup(tgt_root, src_root)
	return OK

func _rename_anim_tracks(ap: AnimationPlayer, rename: Dictionary, skel: Skeleton3D) -> void:
	for lib_name: String in ap.get_animation_library_list():
		var lib: AnimationLibrary = ap.get_animation_library(lib_name)
		for anim_name: String in lib.get_animation_list():
			var anim: Animation = lib.get_animation(anim_name)
			for i: int in anim.get_track_count():
				var path: NodePath = anim.track_get_path(i)
				var bone_name: String = String(path.get_concatenated_subnames())
				if rename.has(bone_name):
					var node_part: String = String(path.get_concatenated_names())
					anim.track_set_path(i, NodePath("%s:%s" % [node_part, rename[bone_name]]))

func _cleanup(tgt_root: Node, src_root: Node) -> void:
	if tgt_root != null and is_instance_valid(tgt_root):
		tgt_root.queue_free()
	if src_root != null and is_instance_valid(src_root):
		src_root.queue_free()

func _find(n: Node, t: String) -> Node:
	if n.is_class(t):
		return n
	for c: Node in n.get_children():
		var f: Node = _find(c, t)
		if f != null:
			return f
	return null

func _fail(msg: String) -> void:
	_failures += 1
	print("FAIL: %s" % msg)

func _quit() -> void:
	print("\nRESULT: %s (%d failures)" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)
