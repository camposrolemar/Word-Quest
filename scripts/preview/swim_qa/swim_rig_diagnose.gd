extends SceneTree
## Read-only diagnostic for the production swim authoring: prints the Kenney arm hierarchy and
## measures the authored chain segment-by-segment across a stroke and a float. Run headless:
##   Godot.exe --headless --path <project> --script res://scripts/preview/swim_qa/swim_rig_diagnose.gd

const KEY: String = "kenney_medium"

var _skeleton: Skeleton3D = null
var _player: AnimationPlayer = null


func _initialize() -> void:
	var packed: PackedScene = ModelLibrary.character(KEY)
	if packed == null:
		print("no model")
		quit(1)
		return
	var holder: Node3D = Node3D.new()
	holder.name = "Holder"
	root.add_child(holder)
	# `_build_model` puts the visual under a `Model` node; mimic only what matters here.
	var visual: Node = packed.instantiate()
	holder.add_child(visual)
	_skeleton = ModelLibrary.find_node_of_class(visual, "Skeleton3D") as Skeleton3D
	if _skeleton == null:
		print("no skeleton")
		quit(1)
		return
	await process_frame
	print("skeleton global basis=%s scale=%s" % [
		str(_skeleton.global_transform.basis), str(_skeleton.global_transform.basis.get_scale()),
	])
	var library: AnimationLibrary = ModelLibrary.merged_animation_library(KEY, _skeleton.name)
	_player = AnimationPlayer.new()
	_player.name = "Anim"
	holder.add_child(_player)
	_player.root_node = _player.get_path_to(_skeleton.get_parent())
	_player.add_animation_library("", library)
	var idle: String = ""
	for name: String in library.get_animation_list():
		var short: String = name.substr(name.rfind("|") + 1)
		if short in ["Idle_A", "Idle"]:
			idle = name
			break
	if idle == "":
		print("no idle clip; clips=", library.get_animation_list())
		quit(1)
		return
	_player.play(idle, 0.0)
	_player.seek(0.0, true)
	_skeleton.force_update_all_bone_transforms()
	_print_hierarchy()
	var options: Dictionary = SwimCycleAuthor.settings(_skeleton)
	if options.is_empty():
		print("settings failed")
		quit(1)
		return
	print("\naxes: up=%s forward=%s right=%s scale=%.3f hips=%s" % [
		str(options["up"]), str(options["forward"]), str(options["right"]),
		float(options["scale"]), str(options["hips_origin"]),
	])
	var stroke: Animation = SwimCycleAuthor.author(_skeleton, options, "DiagForward", SwimCycleAuthor.FORWARD_CYCLE, true)
	var floating: Animation = SwimCycleAuthor.author(_skeleton, options, "DiagFloat", SwimCycleAuthor.FLOAT_CYCLE, false)
	library.add_animation("DiagForward", stroke)
	library.add_animation("DiagFloat", floating)
	_scan("DiagForward", stroke, 16)
	_scan("DiagFloat", floating, 8)
	_arc_scan(options)
	quit(0)


func _print_hierarchy() -> void:
	print("\n=== arm hierarchy (idle pose, skeleton space) ===")
	for side: String in ["Left", "Right"]:
		for part: String in ["Shoulder", "Arm", "ForeArm", "Hand"]:
			var name: String = side + part
			var index: int = _skeleton.find_bone(name)
			if index < 0:
				print("  %s MISSING" % name)
				continue
			var parent: int = _skeleton.get_bone_parent(index)
			var parent_name: String = "-" if parent < 0 else _skeleton.get_bone_name(parent)
			var origin: Vector3 = _skeleton.get_bone_global_pose(index).origin
			var child_name: String = side + ("Arm" if part == "Shoulder" else ("ForeArm" if part == "Arm" else ("Hand" if part == "ForeArm" else "Hand_end")))
			var child: int = _skeleton.find_bone(child_name)
			var to_child: String = "-"
			if child >= 0:
				to_child = str((_skeleton.get_bone_global_pose(child).origin - origin).normalized())
			print("  %-14s parent=%-14s origin=%s child_dir=%s" % [name, parent_name, str(origin), to_child])
	var extra: PackedStringArray = PackedStringArray()
	for index: int in _skeleton.get_bone_count():
		var name: String = _skeleton.get_bone_name(index)
		if name.contains("Arm") or name.contains("Hand") or name.contains("Shoulder"):
			extra.append("%s<-p%d" % [name, _skeleton.get_bone_parent(index)])
	print("  all arm-ish bones: %s" % ", ".join(extra))


func _scan(clip_name: String, animation: Animation, samples: int) -> void:
	_player.play(clip_name, 0.0)
	_player.speed_scale = 0.0
	print("\n=== %s (%.2f s) ===" % [clip_name, animation.length])
	for index: int in samples:
		var phase: float = float(index) / float(samples)
		_player.seek(animation.length * phase, true)
		_skeleton.force_update_all_bone_transforms()
		var hips: Vector3 = _world("Hips")
		var neck: Vector3 = _world("Neck")
		var axis: Vector3 = (neck - hips).normalized()
		var lateral: Vector3 = Vector3.UP.cross(axis).normalized()
		var line: String = "  p%.3f" % phase
		for side: String in ["Right", "Left"]:
			var shoulder: Vector3 = _world(side + "Arm")
			var elbow: Vector3 = _world(side + "ForeArm")
			var hand: Vector3 = _world(side + "Hand")
			var upper: Vector3 = (elbow - shoulder).normalized()
			var fore: Vector3 = (hand - elbow).normalized()
			var bend: float = rad_to_deg(upper.angle_to(fore))
			# Which side of the arm plane the elbow folds to, and whether it folds inward.
			var side_sign: float = 1.0 if side == "Right" else -1.0
			var outward: float = fore.dot(lateral * side_sign)
			var fold: float = (shoulder - elbow).dot(fore)
			line += " | %s bend=%3.0f outer=%+.2f fold=%+.2f upper=%s fore=%s" % [
				side.substr(0, 1), bend, outward, fold, str(upper), str(fore),
			]
		print(line)
	_player.speed_scale = 1.0


## Measures how far each `_swing` actually has to turn a segment from the direction it inherited.
## A swing above ~120 deg means the shortest arc is close to the antipodal case: the arc's axis is
## ill-conditioned, which shows up as a twist at the joint even when the end direction is right.
func _arc_scan(options: Dictionary) -> void:
	print("\n=== swing arc angles (deg, from inherited direction to target) ===")
	var up: Vector3 = options["up"]
	var forward: Vector3 = options["forward"]
	var right: Vector3 = options["right"]
	var bones: Dictionary = options["bones"]
	for index: int in 32:
		var phase: float = float(index) / 32.0
		SwimCycleAuthor._reset_to_idle(_skeleton, options)
		var body_axis: Vector3 = (up * cos(SwimCycleAuthor.BODY_PITCH) + forward * sin(SwimCycleAuthor.BODY_PITCH)).normalized()
		var belly: Vector3 = (forward * cos(SwimCycleAuthor.BODY_PITCH) - up * sin(SwimCycleAuthor.BODY_PITCH)).normalized()
		var wave: float = SwimCycleAuthor.BODY_WAVE * sin(TAU * phase)
		var axis: Vector3 = body_axis.rotated(right, wave)
		var roll: float = -SwimCycleAuthor.BODY_ROLL * sin(TAU * (phase + SwimCycleAuthor.ROLL_LEAD))
		var rolled_right: Vector3 = right.rotated(axis, roll).normalized()
		var rolled_belly: Vector3 = belly.rotated(axis, roll).normalized()
		SwimCycleAuthor._pose_torso(_skeleton, options, axis, up, roll, SwimCycleAuthor.HEAD_LIFT)
		var line: String = "  p%.3f" % phase
		for side: String in ["Right", "Left"]:
			var side_sign: float = 1.0 if side == "Right" else -1.0
			var arm_phase: float = fposmod(phase + (0.0 if side == "Right" else SwimCycleAuthor.ARM_OFFSET), 1.0)
			var aims: Dictionary = SwimCycleAuthor._keyed_directions(SwimCycleAuthor.STROKE_KEYS, arm_phase)
			var upper: Vector3 = aims["upper"] as Vector3
			var fore: Vector3 = aims["fore"] as Vector3
			var lateral: Vector3 = rolled_right * side_sign
			var upper_dir: Vector3 = (axis * upper.x + lateral * upper.y + rolled_belly * upper.z).normalized()
			var fore_dir: Vector3 = (axis * fore.x + lateral * fore.y + rolled_belly * fore.z).normalized()
			var shoulder_name: String = "%sShoulder" % side
			var arm_name: String = "%sArm" % side
			var fore_name: String = "%sForeArm" % side
			var hand_name: String = "%sHand" % side
			var shoulder_dir: Vector3 = (lateral + axis * (upper.x * 0.20) + rolled_belly * (upper.z * 0.16)).normalized()
			var shoulder_arc: float = _arc_angle(shoulder_name, arm_name, shoulder_dir, bones)
			SwimCycleAuthor._swing_name(_skeleton, bones, shoulder_name, arm_name, shoulder_dir)
			SwimCycleAuthor._refresh(_skeleton)
			var upper_arc: float = _arc_angle(arm_name, fore_name, upper_dir, bones)
			SwimCycleAuthor._swing_name(_skeleton, bones, arm_name, fore_name, upper_dir)
			SwimCycleAuthor._refresh(_skeleton)
			var fore_arc: float = _arc_angle(fore_name, hand_name, fore_dir, bones)
			line += " | %s sh=%3.0f up=%3.0f fore=%3.0f" % [
				side.substr(0, 1), shoulder_arc, upper_arc, fore_arc,
			]
		print(line)


func _arc_angle(bone_name: String, child_name: String, to: Vector3, bones: Dictionary) -> float:
	if not bones.has(bone_name) or not bones.has(child_name):
		return -1.0
	var bone: int = int(bones[bone_name])
	var child: int = int(bones[child_name])
	var from: Vector3 = (
		_skeleton.get_bone_global_pose(child).origin - _skeleton.get_bone_global_pose(bone).origin
	).normalized()
	return rad_to_deg(from.angle_to(to.normalized()))


func _world(name: String) -> Vector3:
	var index: int = _skeleton.find_bone(name)
	if index < 0:
		return Vector3.ZERO
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(index).origin
