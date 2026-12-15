extends Node
## Phase 13 forensic probe (dev only, read-only investigation).
##
## Two isolated measurements, no production code touched:
##  1. School chunk: build a hub_mode VillageWorld, then synchronously replicate
##     the batcher's collect/fold/append steps (calling its static helpers) to
##     time the worst 256-entry chunk, per-entry appends, fold and commits.
##  2. Hub first frame: instantiate PlayerHub directly and time instantiate,
##     the synchronous _ready block, and the following frames (avatar builds,
##     backdrop build, deferred merge completion) with per-frame durations.
##
## Run (windowed, save-isolated):
##   Godot --path C:\Maglambing-Word-Quest --quit-after 20000 \
##       res://scenes/tools/phase13_forensic_probe.tscn \
##       -- --test-save-dir=user://__test_saves__/phase13/forensic

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"

var _save: TestSaveGuard = null
var _phase: String = "boot"
var _frame_last_us: int = 0
var _frames: Dictionary = {}
var _hub_t0_ms: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("phase13_forensic_probe")
	if _save == null or _save.path.is_empty():
		push_error("[P13] save guard not isolated; aborting")
		get_tree().quit(2)
		return
	_frame_last_us = Time.get_ticks_usec()
	set_process(true)
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run()


func _process(_delta: float) -> void:
	var now_us: int = Time.get_ticks_usec()
	var frame_ms: float = float(now_us - _frame_last_us) / 1000.0
	_frame_last_us = now_us
	if not _frames.has(_phase):
		_frames[_phase] = []
	(_frames[_phase] as Array).append(frame_ms)
	if _phase == "hub_frames" and frame_ms > 70.0:
		print("[P13] hub_hitch ms=%.1f since_ready_ms=%d" % [
			frame_ms, Time.get_ticks_msec() - _hub_t0_ms])


func _run() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await _school_forensics()
	await _hub_forensics()
	print("[P13] RESULT PASS")
	if _save != null:
		_save.finish()
	get_tree().quit(0)


func _has_player(parent: Node) -> bool:
	for child: Node in parent.get_children():
		if child is Player3D:
			return true
	return false


func _frame_stats(phase: String) -> String:
	var samples: Array = _frames.get(phase, []) as Array
	if samples.is_empty():
		return "frames=0"
	var total: float = 0.0
	var worst: float = 0.0
	var over_33: int = 0
	var over_50: int = 0
	var over_100: int = 0
	for value: Variant in samples:
		var ms: float = float(value)
		total += ms
		worst = maxf(worst, ms)
		if ms > 33.3:
			over_33 += 1
		if ms > 50.0:
			over_50 += 1
		if ms > 100.0:
			over_100 += 1
	return "frames=%d avg_ms=%.2f max_ms=%.2f over33=%d over50=%d over100=%d" % [
		samples.size(), total / float(samples.size()), worst, over_33, over_50, over_100]


func _mesh_desc(mesh: Mesh, surface: int) -> String:
	if mesh == null:
		return "null"
	var verts: int = -1
	var tris: int = StaticMeshBatcher._surface_triangles(mesh, surface)
	if mesh is ArrayMesh:
		verts = (mesh as ArrayMesh).surface_get_array_len(surface)
	elif mesh is PrimitiveMesh:
		var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays()
		if arrays.size() > Mesh.ARRAY_VERTEX:
			var pv: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			verts = pv.size()
	var path: String = mesh.resource_path
	if path == "":
		path = mesh.get_class()
	return "%s s%d v%d t%d" % [path.get_file(), surface, verts, tris]


func _group_desc(group: Dictionary, tris: int) -> String:
	var mat: Material = group.get("material") as Material
	var mat_desc: String = "null"
	if mat != null:
		mat_desc = mat.get_class()
		if mat is BaseMaterial3D:
			mat_desc += " albedo=%s" % str((mat as BaseMaterial3D).albedo_color)
	var root: String = str(group.get("root", "?"))
	return "%s|%s entries=%d tris=%d" % [
		root, mat_desc, (group.get("entries", []) as Array).size(), tris]


## Builds one hub_mode village, waits for its build to finish, then — in one
## synchronous block, before the production deferred merge can install — replays
## the batcher's collect/fold/append steps with per-operation timing. The
## production merge coroutine is simply abandoned when the world is freed.
func _school_forensics() -> void:
	_phase = "school_build"
	StaticMeshBatcher._batch_cache.erase(VILLAGE_SCENE)
	var build_t0: int = Time.get_ticks_usec()
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	var world: Node = packed.instantiate()
	world.set("hub_mode", true)
	add_child(world)
	var waited: int = 0
	while waited < 3600:
		await get_tree().process_frame
		waited += 1
		if bool(world.get("_build_finished")):
			break
	var build_ms: float = float(Time.get_ticks_usec() - build_t0) / 1000.0
	print("[P13] school_world_build_ms=%.1f %s" % [build_ms, _frame_stats("school_build")])

	_phase = "school_repl"
	var repl_t0: int = Time.get_ticks_usec()
	var world3d: Node3D = world as Node3D
	var to_batch: Transform3D = world3d.global_transform.affine_inverse()
	var groups: Dictionary = {}
	var originals: Array[MeshInstance3D] = []
	var material_keys: Dictionary = {}
	var stats: Dictionary = {"batched_meshes": 0, "batched_surfaces": 0,
		"batched_triangles": 0, "groups": 0, "skipped_meshes": 0, "skip_reasons": {}}
	var collect_us: int = 0
	var fold_us: int = 0
	var fold_max_us: int = 0
	var fold_max_desc: String = ""
	var total_meshes: int = 0
	for root_name: String in VillageWorld.STATIC_BATCH_ROOTS:
		var root_node: Node3D = world3d.get_node_or_null(root_name) as Node3D
		if root_node == null:
			continue
		var c0: int = Time.get_ticks_usec()
		var meshes: Array[MeshInstance3D] = StaticMeshBatcher._collect_meshes(root_node)
		collect_us += Time.get_ticks_usec() - c0
		total_meshes += meshes.size()
		for instance: MeshInstance3D in meshes:
			var f0: int = Time.get_ticks_usec()
			StaticMeshBatcher._gather_mesh(
				instance, root_name, to_batch, groups, originals, material_keys, stats)
			var fd: int = Time.get_ticks_usec() - f0
			fold_us += fd
			if fd > fold_max_us:
				fold_max_us = fd
				var mp: String = "?"
				if instance.mesh != null:
					mp = instance.mesh.resource_path.get_file()
				fold_max_desc = "%s|%s/%s" % [root_name, mp, instance.name]
	print("[P13] school_collect_ms=%.1f fold_ms=%.1f fold_max_ms=%.2f{%s} meshes=%d groups=%d" % [
		float(collect_us) / 1000.0, float(fold_us) / 1000.0,
		float(fold_max_us) / 1000.0, fold_max_desc, total_meshes, groups.size()])

	var append_us: int = 0
	var append_max_us: int = 0
	var append_max_desc: String = ""
	var commit_max_us: int = 0
	var commit_max_desc: String = ""
	var chunk_max_us: int = 0
	var chunk_max_desc: String = ""
	var total_entries: int = 0
	var unique_meshes: Dictionary = {}
	var root_meshes: Dictionary = {}
	for key: String in groups:
		var group: Dictionary = groups[key]
		var entries: Array = group.get("entries", []) as Array
		total_entries += entries.size()
		var root_label: String = str(group.get("root", "World"))
		var merged: ArrayMesh = root_meshes.get(root_label, null) as ArrayMesh
		if merged == null:
			merged = ArrayMesh.new()
			root_meshes[root_label] = merged
		var group_tris: int = 0
		for entry: Dictionary in entries:
			group_tris += StaticMeshBatcher._surface_triangles(
				entry["mesh"] as Mesh, int(entry["surface"]))
			unique_meshes[(entry["mesh"] as Mesh).get_instance_id()] = true
		var surface_tool: SurfaceTool = SurfaceTool.new()
		surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var since_slice: int = 0
		var chunk_us: int = 0
		for entry: Dictionary in entries:
			var a0: int = Time.get_ticks_usec()
			surface_tool.append_from(
				entry["mesh"] as Mesh, int(entry["surface"]),
				entry["transform"] as Transform3D)
			var ad: int = Time.get_ticks_usec() - a0
			append_us += ad
			chunk_us += ad
			if ad > append_max_us:
				append_max_us = ad
				append_max_desc = "%s|%s" % [
					_group_desc(group, group_tris),
					_mesh_desc(entry["mesh"] as Mesh, int(entry["surface"]))]
			since_slice += 1
			if since_slice >= 8:
				if chunk_us > chunk_max_us:
					chunk_max_us = chunk_us
					chunk_max_desc = "%s chunk=8" % _group_desc(group, group_tris)
				chunk_us = 0
				since_slice = 0
		var material: Material = group.get("material") as Material
		if material != null:
			surface_tool.set_material(material)
		var cm0: int = Time.get_ticks_usec()
		surface_tool.commit(merged)
		var cd: int = Time.get_ticks_usec() - cm0
		if cd > commit_max_us:
			commit_max_us = cd
			commit_max_desc = _group_desc(group, group_tris)
		if chunk_us > chunk_max_us:
			chunk_max_us = chunk_us
			chunk_max_desc = "%s chunk=partial%d" % [_group_desc(group, group_tris), since_slice]
	var repl_ms: float = float(Time.get_ticks_usec() - repl_t0) / 1000.0
	print("[P13] school_append_ms=%.1f append_max_ms=%.2f{%s} commit_max_ms=%.2f{%s}" % [
		float(append_us) / 1000.0, float(append_max_us) / 1000.0, append_max_desc,
		float(commit_max_us) / 1000.0, commit_max_desc])
	print("[P13] school_chunk_max_ms=%.2f{%s} entries=%d unique_meshes=%d repl_wall_ms=%.1f" % [
		float(chunk_max_us) / 1000.0, chunk_max_desc, total_entries,
		unique_meshes.size(), repl_ms])
	var fr0: int = Time.get_ticks_usec()
	world.free()
	print("[P13] school_world_free_ms=%.1f" % (float(Time.get_ticks_usec() - fr0) / 1000.0))


## Cold avatar calibration, then a direct PlayerHub instantiation with segment
## timing: instantiate vs synchronous _ready vs the frames that follow (avatar
## builds, backdrop build, deferred merge completion), all timestamped.
func _hub_forensics() -> void:
	_phase = "hub_prep"
	StaticMeshBatcher._batch_cache.erase(VILLAGE_SCENE)
	var avatar: Player3D = Player3D.new()
	VillageWorld.configure_avatar(avatar, "boy")
	avatar.control_enabled = false
	avatar.face_movement = false
	avatar.simulate_physics = false
	avatar.analyze_gait = false
	var av0: int = Time.get_ticks_usec()
	add_child(avatar)
	var cold_ms: float = float(Time.get_ticks_usec() - av0) / 1000.0
	print("[P13] cold_avatar_build_ms=%.1f" % cold_ms)
	remove_child(avatar)
	avatar.free()

	var pw0: int = Time.get_ticks_usec()
	SceneRouter.prewarm_scene(VILLAGE_SCENE)
	var pw_waited: int = 0
	while pw_waited < 3600:
		await get_tree().process_frame
		pw_waited += 1
		if SceneRouter.is_scene_prewarmed(VILLAGE_SCENE):
			break
	print("[P13] village_prewarm_ms=%.1f ready=%s" % [
		float(Time.get_ticks_usec() - pw0) / 1000.0,
		str(SceneRouter.is_scene_prewarmed(VILLAGE_SCENE))])

	_phase = "hub_ready"
	var ld0: int = Time.get_ticks_usec()
	var packed_hub: PackedScene = load(HUB_SCENE) as PackedScene
	var load_ms: float = float(Time.get_ticks_usec() - ld0) / 1000.0
	var i0: int = Time.get_ticks_usec()
	var hub: Node = packed_hub.instantiate()
	var i1: int = Time.get_ticks_usec()
	add_child(hub)
	var i2: int = Time.get_ticks_usec()
	print("[P13] hub_load_ms=%.1f hub_instantiate_ms=%.2f hub_ready_sync_ms=%.1f" % [
		load_ms, float(i1 - i0) / 1000.0, float(i2 - i1) / 1000.0])
	_frame_last_us = Time.get_ticks_usec()

	_phase = "hub_frames"
	var hub_t0: int = Time.get_ticks_msec()
	_hub_t0_ms = hub_t0
	var seen_batch_ms: float = StaticMeshBatcher.last_batch_ms
	var portrait_ms: int = -1
	var showcase_ms: int = -1
	var backdrop_node_ms: int = -1
	var backdrop_built_ms: int = -1
	var merge_done_ms: int = -1
	var merge_wall_ms: float = 0.0
	var after_done: int = 0
	var frames_waited: int = 0
	while frames_waited < 1800:
		await get_tree().process_frame
		frames_waited += 1
		var now_ms: int = Time.get_ticks_msec() - hub_t0
		if portrait_ms < 0:
			var pv: SubViewport = hub.get("_profile_viewport") as SubViewport
			if pv != null and is_instance_valid(pv) and _has_player(pv):
				portrait_ms = now_ms
		if showcase_ms < 0:
			var cv: SubViewport = hub.get("_character_viewport") as SubViewport
			if cv != null and is_instance_valid(cv) and _has_player(cv):
				showcase_ms = now_ms
		var backdrop: Node = hub.get("_world_backdrop") as Node
		if backdrop_node_ms < 0 and backdrop != null:
			backdrop_node_ms = now_ms
		if backdrop_built_ms < 0 and backdrop != null \
				and float(backdrop.get("last_ready_ms")) > 0.0:
			backdrop_built_ms = now_ms
		if merge_done_ms < 0 and StaticMeshBatcher.last_batch_ms > 0.0 \
				and StaticMeshBatcher.last_batch_ms != seen_batch_ms:
			seen_batch_ms = StaticMeshBatcher.last_batch_ms
			merge_wall_ms = seen_batch_ms
			merge_done_ms = now_ms
		if merge_done_ms >= 0:
			after_done += 1
			if after_done >= 15:
				break
	var samples: Array = _frames.get("hub_frames", []) as Array
	var first_frames: String = ""
	for idx: int in mini(samples.size(), 12):
		if idx > 0:
			first_frames += ","
		first_frames += "%.1f" % float(samples[idx])
	print("[P13] hub_frames %s first12=[%s]" % [_frame_stats("hub_frames"), first_frames])
	print("[P13] hub_offsets_ms portrait=%d showcase=%d backdrop_node=%d backdrop_built=%d merge_done=%d merge_wall_ms=%.1f" % [
		portrait_ms, showcase_ms, backdrop_node_ms, backdrop_built_ms,
		merge_done_ms, merge_wall_ms])
	remove_child(hub)
	hub.free()
