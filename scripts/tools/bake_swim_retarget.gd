extends SceneTree
## Bakes the CC0 KinemIQ / Quaternius Universal Animation Library swim clips onto the Kenney
## `characterMedium` rig, and writes them as Animation resources the game can play.
##
## WHY A BAKE AND NOT A RUNTIME RETARGET
##   The two rigs share a humanoid T-pose and a Y-up skeleton, but not bone names: the Universal
##   Animation Library uses Unreal-style names (`pelvis`, `spine_01`, `thigh_l`), Kenney uses
##   `Hips`, `Spine`, `LeftUpLeg`. Player3D binds tracks by bone name, so the motion has to be
##   transferred once, onto Kenney's bones, and saved. Runtime does no mapping at all.
##
## THE TRANSFER
##   For every mapped bone, the clip's *world-space* rotation delta from rest is measured on the
##   source rig (`q_src(t) * q_src_rest^-1`) and applied to the target's rest orientation
##   (`delta * q_tgt_rest`). Working in world deltas is what makes different bone rolls and
##   different rest-axis conventions cancel out; only the pose transfers, never the bone length,
##   so the character's proportions are untouched.
##   Bone positions are never copied (the pelvis translation is the source's 3 m root motion),
##   so every baked clip is in place. The hips keep Kenney's own rest height.
##
##   Run:
##     Godot --headless --path C:\Maglambing-Word-Quest \
##         --script res://scripts/tools/bake_swim_retarget.gd

const TARGET_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCES: Dictionary = {
	"SwimForward": "res://assets/models/animations/swim/swim_fwd_loop.glb",
	"SwimIdle": "res://assets/models/animations/swim/swim_idle_loop.glb",
}
const OUT_DIR: String = "res://resources/animation"
const SAMPLES: int = 48
## Target bone -> source bone. Fingers are deliberately absent: the Universal rig has four
## joints per finger where Kenney has three, and a swimming stroke does not need them.
const BONE_MAP: Dictionary = {
	"Hips": "pelvis",
	"Spine": "spine_01",
	"Chest": "spine_02",
	"UpperChest": "spine_03",
	"Neck": "neck_01",
	"Head": "Head",
	"LeftShoulder": "clavicle_l",
	"LeftArm": "upperarm_l",
	"LeftForeArm": "lowerarm_l",
	"LeftHand": "hand_l",
	"RightShoulder": "clavicle_r",
	"RightArm": "upperarm_r",
	"RightForeArm": "lowerarm_r",
	"RightHand": "hand_r",
	"LeftUpLeg": "thigh_l",
	"LeftLeg": "calf_l",
	"LeftFoot": "foot_l",
	"LeftToes": "ball_l",
	"RightUpLeg": "thigh_r",
	"RightLeg": "calf_r",
	"RightFoot": "foot_r",
	"RightToes": "ball_r",
}

var _failures: int = 0
var _target: Skeleton3D = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	# Both rigs must be inside the scene tree: an AnimationPlayer only binds its tracks when it can
	# resolve node paths, so a rig that is merely instantiated samples as an unmoving rest pose.
	var target_rig: Dictionary = _load_rig(TARGET_SCENE)
	_target = target_rig.get("skeleton") as Skeleton3D
	if _target == null:
		print("BAKE: cannot load the target rig")
		quit(1)
		return
	print("BAKE target '%s': %d bones" % [_target.name, _target.get_bone_count()])
	_report_mapping()
	for clip_name: String in SOURCES:
		_bake(clip_name, str(SOURCES[clip_name]))
	print("")
	print("BAKE RESULT: %s (%d issue(s))" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)


func _bake(clip_name: String, source_path: String) -> void:
	var rig: Dictionary = _load_rig(source_path)
	var source: Skeleton3D = rig.get("skeleton") as Skeleton3D
	var player: AnimationPlayer = rig.get("player") as AnimationPlayer
	if source == null or player == null:
		_fail("%s: cannot load the source rig" % clip_name)
		return
	if player.get_animation_list().is_empty():
		_fail("%s: the source has no animation" % clip_name)
		return
	var source_clip: String = String(player.get_animation_list()[0])
	var animation: Animation = player.get_animation(source_clip)
	print("")
	print("=== %s from '%s' (%.3fs, %d tracks) ===" % [
		clip_name, source_clip, animation.length, animation.get_track_count(),
	])
	player.play(source_clip)
	var source_rest: Dictionary = {}
	for source_bone: String in BONE_MAP.values():
		var index: int = source.find_bone(source_bone)
		if index < 0:
			_fail("%s: source has no bone '%s'" % [clip_name, source_bone])
			continue
		source_rest[source_bone] = source.get_bone_global_rest(index).basis \
			.get_rotation_quaternion()
	var target_rest: Dictionary = {}
	var order: Array[int] = []
	for target_bone: String in BONE_MAP.keys():
		var index: int = _target.find_bone(target_bone)
		if index < 0:
			_fail("%s: target has no bone '%s'" % [clip_name, target_bone])
			continue
		target_rest[target_bone] = _target.get_bone_global_rest(index).basis \
			.get_rotation_quaternion()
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
	for sample: int in range(SAMPLES + 1):
		var at: float = minf(animation.length, float(sample) * step)
		player.seek(at, true)
		var globals: Dictionary = {}
		for bone_index: int in order:
			var bone_name: String = _target.get_bone_name(bone_index)
			var source_bone: String = String(BONE_MAP[bone_name])
			var delta: Quaternion = _global_rotation(source, source.find_bone(source_bone)) \
				* (source_rest[source_bone] as Quaternion).inverse()
			var wanted: Quaternion = (delta * (target_rest[bone_name] as Quaternion)).normalized()
			globals[bone_index] = wanted
			var parent: int = _target.get_bone_parent(bone_index)
			var parent_global: Quaternion = Quaternion.IDENTITY
			if globals.has(parent):
				parent_global = globals[parent]
			elif parent >= 0:
				parent_global = _target.get_bone_global_rest(parent).basis.get_rotation_quaternion()
			var local: Quaternion = (parent_global.inverse() * wanted).normalized()
			moved = maxf(moved, (1.0 - absf(local.w)) * 2.0)
			baked.track_insert_key(tracks[bone_name], at, local)
	print("  largest rotation away from rest: %.1f degrees" % rad_to_deg(2.0 * asin(
		clampf(sqrt(moved), 0.0, 1.0)
	)))
	if moved < 0.0001:
		_fail("%s: the source animation never moved; nothing was transferred" % clip_name)
	_report_pose(baked)
	var path: String = "%s/%s.tres" % [OUT_DIR, clip_name.to_snake_case()]
	var error: int = ResourceSaver.save(baked, path)
	if error != OK:
		_fail("%s: could not save %s (error %d)" % [clip_name, path, error])
		return
	print("  wrote %s (%d tracks, %d keys/track)" % [
		path, baked.get_track_count(), baked.track_get_key_count(0),
	])


## World-space rotation of a bone in its own skeleton space, composed from the local poses so it
## does not depend on whatever the engine last cached.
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


## Every baked track must resolve to a bone on the target rig and every key must be a unit
## quaternion; a mis-named track would silently do nothing in game.
func _report_pose(baked: Animation) -> void:
	for index: int in baked.get_track_count():
		var path: NodePath = baked.track_get_path(index)
		var bone: String = String(path.get_concatenated_subnames())
		if _target.find_bone(bone) < 0:
			_fail("baked track '%s' does not bind to the target" % bone)
			continue
		for key: int in baked.track_get_key_count(index):
			var value: Quaternion = baked.track_get_key_value(index, key)
			if value.length() < 0.5 or not is_finite(value.x) or not is_finite(value.y) \
					or not is_finite(value.z) or not is_finite(value.w):
				_fail("track '%s' key %d is not a unit quaternion" % [bone, key])
	print("  pose check: %d of %d baked track(s) bind" % [
		baked.get_track_count(), BONE_MAP.size(),
	])


func _report_mapping() -> void:
	var mapped: int = 0
	for bone: String in BONE_MAP.keys():
		if _target.find_bone(bone) >= 0:
			mapped += 1
	print("BAKE mapping: %d of %d Kenney bones mapped" % [mapped, BONE_MAP.size()])
	if mapped != BONE_MAP.size():
		_fail("the target rig is missing mapped bones")


## Instantiates a rig and hangs it under the scene tree root, so its AnimationPlayer can bind.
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
