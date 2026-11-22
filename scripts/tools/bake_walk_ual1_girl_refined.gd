extends SceneTree
## Phase 10 tool: bakes a Girl-only refinement of the retargeted UAL1 walk.
##
## It is a pure post-process of the already-retargeted clip -- the source
## `WalkUAL1.tres` is opened read-only:
##
##   * each leg-bone key is slerped toward that bone's rest rotation, which
##     shortens the knee's excursion (and with it the foot's clearance) without
##     touching timing, phase or the upper body;
##   * the whole cycle is retimed by one factor, so the clip's authored ground
##     speed rises. The cadence lock only plays a walk at up to
##     `WALK_CLIP_MAX_RATE` (2.0x), so a clip authored slower than
##     WALK_SPEED / 2.0 can never plant its foot and has to slide. Retiming is
##     the only way to fix that without changing WALK_SPEED.
##
## Usage (headless):
##   --script res://scripts/tools/bake_walk_ual1_girl_refined.gd -- <shin> <thigh> <cycle> <out_name>
##     shin   : slerp weight toward rest for LeftLeg/RightLeg   (1.0 = unchanged)
##     thigh  : slerp weight toward rest for LeftUpLeg/RightUpLeg
##     cycle  : new clip length in seconds (the UAL1 clip is 1.3333 s)
##     out    : resource name under res://resources/animation (no extension)

const RIG_SCENE: String = "res://assets/models/characters/kenney/characterMedium.fbx"
const SOURCE_CLIP: String = "res://resources/animation/WalkUAL1.tres"
const OUT_DIR: String = "res://resources/animation"

const SHIN_BONES: Array[String] = ["LeftLeg", "RightLeg"]
const THIGH_BONES: Array[String] = ["LeftUpLeg", "RightUpLeg"]

var _skeleton: Skeleton3D = null
var _rest: Dictionary = {}
var _failures: int = 0

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var shin: float = 0.55
	var thigh: float = 1.0
	var cycle: float = 0.30
	var out_name: String = "WalkUAL1GirlRefined"
	if args.size() >= 4:
		shin = float(args[0])
		thigh = float(args[1])
		cycle = float(args[2])
		out_name = args[3]
	if not _load_rest():
		quit(1)
		return
	var source: Animation = load(SOURCE_CLIP) as Animation
	if source == null:
		print("GIRL_BAKE: cannot load ", SOURCE_CLIP)
		quit(1)
		return
	print("GIRL_BAKE source=%s length=%.4fs tracks=%d" % [
		SOURCE_CLIP, source.length, source.get_track_count()])
	var baked: Animation = source.duplicate(true) as Animation
	if baked == null:
		print("GIRL_BAKE: could not duplicate the clip")
		quit(1)
		return
	var factor: float = cycle / source.length
	_damp_legs(baked, shin, thigh)
	_retime(baked, factor)
	baked.loop_mode = Animation.LOOP_LINEAR
	var path: String = "%s/%s.tres" % [OUT_DIR, out_name]
	var error: int = ResourceSaver.save(baked, path)
	if error != OK:
		print("GIRL_BAKE: save failed (%d)" % error)
		quit(1)
		return
	print("GIRL_BAKE wrote %s length=%.4fs (%.3fx) shin=%.2f thigh=%.2f tracks=%d keys=%d" % [
		path, baked.length, factor, shin, thigh, baked.get_track_count(),
		baked.track_get_key_count(0)])
	print("GIRL_BAKE RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)


func _load_rest() -> bool:
	var packed: PackedScene = load(RIG_SCENE) as PackedScene
	if packed == null:
		print("GIRL_BAKE: cannot load rig")
		return false
	var root: Node = packed.instantiate()
	self.root.add_child(root)
	_skeleton = _find_skeleton(root)
	if _skeleton == null:
		print("GIRL_BAKE: rig has no Skeleton3D")
		return false
	for bone_name: String in SHIN_BONES + THIGH_BONES:
		var index: int = _skeleton.find_bone(bone_name)
		if index < 0:
			print("GIRL_BAKE: rig has no bone %s" % bone_name)
			_failures += 1
			continue
		_rest[bone_name] = _skeleton.get_bone_rest(index).basis.get_rotation_quaternion().normalized()
	return _failures == 0


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


## Holds every key of a leg bone `weight` of the way from its authored rotation
## back to the rig's rest rotation. Weight 1.0 is a no-op, 0.0 pins the bone to
## rest. Slerp is used because it is the shortest path in rotation space: no axis
## assumption, no gimbal, and the loop stays closed because the first and last
## keys are transformed identically.
func _damp_legs(animation: Animation, shin: float, thigh: float) -> void:
	var changed: int = 0
	for track: int in animation.get_track_count():
		if animation.track_get_type(track) != Animation.TYPE_ROTATION_3D:
			continue
		var path: NodePath = animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone: String = String(path.get_subname(path.get_subname_count() - 1))
		var weight: float = 1.0
		if SHIN_BONES.has(bone):
			weight = clampf(shin, 0.0, 1.0)
		elif THIGH_BONES.has(bone):
			weight = clampf(thigh, 0.0, 1.0)
		else:
			continue
		if is_equal_approx(weight, 1.0):
			continue
		var rest: Quaternion = _rest[bone]
		for key: int in animation.track_get_key_count(track):
			var q: Quaternion = animation.track_get_key_value(track, key)
			animation.track_set_key_value(track, key, rest.slerp(q.normalized(), weight).normalized())
		changed += 1
	print("GIRL_BAKE damped %d leg track(s)" % changed)


## Scales every key time (and the clip length) by `factor`. Every track keeps its
## key order, which is all LOOP_LINEAR needs for a seamless wrap.
func _retime(animation: Animation, factor: float) -> void:
	if factor <= 0.0:
		_failures += 1
		return
	for track: int in animation.get_track_count():
		var count: int = animation.track_get_key_count(track)
		for key: int in count:
			animation.track_set_key_time(track, key, animation.track_get_key_time(track, key) * factor)
	animation.length = animation.length * factor
