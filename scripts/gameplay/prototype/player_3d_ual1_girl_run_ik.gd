extends Player3D
## Girl-only prototype: Phase 10 refined walk + native IK run with world-space foot locking (Phase 14).

const WALK_CLIP_PATH: String = "res://resources/animation/WalkUAL1GirlRefined.tres"

var _run_params: Dictionary = {}
var _run_state: Dictionary = {}
var _run_phase: float = 0.0
var _run_cycle: float = 0.25
## True while the IK run owns the legs. The pose pass runs in `_process`, not
## `_physics_process`, because the AnimationMixer writes the imported run clip in
## the idle frame; posing the legs in physics left them overwritten by the clip
## before anything was rendered (Phase 14.2).
var _run_active: bool = false

func _ready() -> void:
	Player3D._animation_library_cache.clear()
	super._ready()
	# Run the idle pose pass after the AnimationMixer (priority 0) has applied the
	# clip, so the clip still drives spine/arms/head and the IK owns the legs.
	process_priority = 1000
	_setup_run_params()

func _setup_run_params() -> void:
	if not _run_params.is_empty():
		return
	if _skeleton == null:
		return
	if _foot_bones.size() != 2:
		_resolve_leg_bones()
	if _foot_bones.size() != 2:
		return
	# Measure the rig in its standing (idle) pose, not the bind pose. The Kenney bind
	# pose holds the ankles ~0.2 m above the ground, and every IK target inherited that
	# offset (Phase 14.2). The walk author measures from the idle clip for the same reason.
	var idle_clip: String = _find_clip(IDLE_CLIPS)
	if idle_clip != "" and _animation_player != null:
		_animation_player.play(idle_clip)
		_animation_player.seek(0.0, true)
		_skeleton.force_update_all_bone_transforms()
	var legs: Dictionary = {
		"hips": _hips_bone,
		"left": {"thigh": _hip_bones[0], "knee": _knee_bones[0], "foot": _foot_bones[0], "toe": _foot_bones[0]},
		"right": {"thigh": _hip_bones[1], "knee": _knee_bones[1], "foot": _foot_bones[1], "toe": _foot_bones[1]},
	}
	for side_idx: int in 2:
		var side: String = "left" if side_idx == 0 else "right"
		var foot: int = _foot_bones[side_idx]
		for child: int in _skeleton.get_bone_children(foot):
			legs[side]["toe"] = child
			break
	var head: int = _highest_above(_hips_bone)
	_run_params = RunCycleAuthor.settings(_skeleton, legs, head, 8.0, 0.7)
	if not _run_params.is_empty():
		# Calibrate the stance plant height using the real shoe sole. The idle clip
		# leaves the sole on the ground (artist's standing pose); the flat planted
		# stance is solved at phase 0 and its sole height is measured, so the ankle
		# target is shifted by the difference. This keeps the sole on the ground
		# instead of a hardcoded ankle_z (Phase 14.2).
		var idle_min: float = _sole_min_world("left")
		var tmp_state: Dictionary = {}
		RunCycleAuthor.apply(_skeleton, _run_params, 0.0, tmp_state)
		_skeleton.force_update_all_bone_transforms()
		var flat_min: float = _sole_min_world("left")
		var scale: float = float(_run_params.get("scale", 1.0))
		var up: Vector3 = _run_params.get("up", Vector3.UP)
		var delta_local: float = (idle_min - flat_min) / scale
		var old_ankle_z: float = float(_run_params["ankle_z"])
		_run_params["ankle_z"] = old_ankle_z + delta_local
		var hips_origin: Vector3 = _run_params["hips_rest"]
		_run_params["ankle_rest"] = hips_origin + up * (float(_run_params["ankle_z"]) - hips_origin.dot(up))
		_run_state.clear()
		_run_cycle = float(_run_params.get("cycle", 0.25))
		print("IKRUN: params ready, cycle=%.3f, sole_cal delta=%.4fm" % [_run_cycle, (idle_min - flat_min)])

func _synthesize_walk(library: AnimationLibrary) -> void:
	if library == null:
		return
	if library.has_animation("Walk"):
		library.remove_animation("Walk")
	var baked: Animation = load(WALK_CLIP_PATH) as Animation
	if baked != null:
		baked.loop_mode = Animation.LOOP_LINEAR
		library.add_animation("Walk", baked)
		print("Prototype: using refined Girl walk (%.3fs)" % baked.length)
	else:
		super._synthesize_walk(library)

func _sole_min_world(side: String) -> float:
	var prefix: String = "Left" if side == "left" else "Right"
	var meshes: Array = []
	_collect(self, meshes)
	var best: float = INF
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null or mi.skin == null:
			continue
		var skin: Skin = mi.skin
		var arrays: Array = mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var pv: int = bones.size() / verts.size()
		var bind_bone: Dictionary = {}
		for b: int in skin.get_bind_count():
			bind_bone[b] = _skeleton.find_bone(String(skin.get_bind_name(b)))
		for v: int in verts.size():
			var best_b: int = -1
			var bw: float = -1.0
			for g: int in pv:
				if weights[v * pv + g] > bw:
					bw = weights[v * pv + g]
					best_b = bones[v * pv + g]
			if best_b < 0:
				continue
			var nm: String = String(skin.get_bind_name(best_b))
			if not (nm == prefix + "Foot" or nm == prefix + "Toes"):
				continue
			var bi: int = int(bind_bone[best_b])
			var wp: Vector3 = (_skeleton.global_transform * _skeleton.get_bone_global_pose(bi)) * (skin.get_bind_pose(best_b) * verts[v])
			best = minf(best, wp.y)
	return best

func _collect(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for child in node.get_children():
		_collect(child, out)

func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if _run_params.is_empty() or _skeleton == null:
		return
	var speed: float = planar_speed()
	if speed >= (WALK_SPEED + RUN_SPEED) * 0.5:
		_run_phase = fposmod(_run_phase + delta / _run_cycle, 1.0)
		_run_active = true
	else:
		_run_phase = 0.0
		_run_active = false
		_run_state.clear()

## Late idle pass: the AnimationMixer has already written the run clip this frame,
## so the IK solution applied here is the pose that is rendered and measured.
func _process(_delta: float) -> void:
	if not _run_active or _run_params.is_empty() or _skeleton == null:
		return
	RunCycleAuthor.apply(_skeleton, _run_params, _run_phase, _run_state)
