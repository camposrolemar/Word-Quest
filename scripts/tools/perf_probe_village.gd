extends SceneTree
## Phase 3.0 whole-village performance probe (headless, deterministic).
##
## Measures CPU-side frame costs only: headless rendering is a dummy, so draw calls read 0 and
## must not be quoted as GPU results. Run with an isolated save dir, e.g.:
##   --script res://scripts/tools/perf_probe_village.gd -- --test-save-suite=perfprobe

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _gs: Node = null
var _save_system: Node = null
var _guard: TestSaveGuard = null


func _initialize() -> void:
	var loop: SceneTree = Engine.get_main_loop() as SceneTree
	_gs = loop.root.get_node_or_null("GameState") if loop != null else null
	_save_system = loop.root.get_node_or_null("SaveSystem") if loop != null else null
	if _gs == null or _save_system == null:
		push_error("perf_probe: autoloads unavailable")
		quit(2)
		return
	_guard = TestSaveGuard.new("perf_probe_village")
	if _guard.path.is_empty():
		push_error("perf_probe: save guard not isolated")
		quit(2)
		return
	_main.call_deferred()


func _main() -> void:
	# Optional --scaling=<0..1> user arg: render the 3D viewport at that scale (the
	# mobile-quality comparison). Desktop proxy only; device tuning still required.
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--scaling="):
			root.get_window().scaling_3d_scale = float(arg.trim_prefix("--scaling="))
			print("[perf_probe] scaling_3d_scale=%s" % root.get_window().scaling_3d_scale)
	_gs.call("set_profile", "TEST_PLAYER_ONLY", "girl")
	var world: Node3D = await _build_world("cold")
	# The world restored spawn above; clear any resume point so later legs start at spawn.
	_gs.call("clear_player_position")
	_time_save_writes()
	_gs.call("clear_player_position")
	_report_counts(world)
	_time_hot_paths(world)
	await _sim_frames(world, "idle_spawn", loaded_player(world), Vector2.ZERO, false, false, false, 150, true)
	await _sim_frames(world, "walk_spawn", loaded_player(world), Vector2(0, -1), false, false, false, 240, false)
	await _sim_frames(world, "jog_road", loaded_player(world), Vector2(0, -1), false, true, false, 240, false)
	_teleport(world, Vector3(0, 1, -35))
	await _sim_frames(world, "sprint_road", loaded_player(world), Vector2(0, -1), true, false, false, 180, false)
	_teleport(world, Vector3(-13, 1, -63))
	await _sim_frames(world, "walk_farm", loaded_player(world), Vector2(0, -1), false, false, false, 240, false)
	_teleport(world, Vector3(25, 1, -143))
	await _sim_frames(world, "walk_school", loaded_player(world), Vector2(0, -1), false, false, false, 240, false)
	# Warm rebuild (caches hot), like hub backdrop -> real village.
	world.queue_free()
	await process_frame
	await process_frame
	await physics_frame
	var world2: Node3D = await _build_world("warm")
	_report_counts(world2)
	world2.queue_free()
	await process_frame
	await process_frame
	await physics_frame
	_guard.finish()
	print("[perf_probe] DONE")
	quit(0)


func _build_world(tag: String) -> Node3D:
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	var t0: int = Time.get_ticks_usec()
	root.add_child(world)
	# _ready runs synchronously on add_child (the ready block); the deferred batch settles
	# over following frames. Record all four acceptance times separately: ready block,
	# first rendered frame, playable (player physics live), batch-settled/background done.
	var ready_block_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	await process_frame
	var first_frame_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	var playable_ms: float = -1.0
	var player_node: Node3D = world.get_node_or_null("Player") as Node3D
	if player_node != null and player_node.is_physics_processing():
		playable_ms = first_frame_ms
	# Poll for the batch root so counts and legs always measure the settled village, and
	# record how many frames the player would spend looking at the unbatched one.
	var settle_frames: int = 1
	while settle_frames < 3600:
		await process_frame
		settle_frames += 1
		if playable_ms < 0.0 and player_node != null and player_node.is_physics_processing():
			playable_ms = float(Time.get_ticks_usec() - t0) / 1000.0
		if world.get_node_or_null("StaticBatches") != null:
			break
	await physics_frame
	await physics_frame
	var ready_ms: float = float(world.get("last_ready_ms"))
	print("[perf_probe] %s_ready_ms=%.2f ready_block_ms=%.2f first_frame_ms=%.2f playable_ms=%.2f add_to_settled_ms=%.2f settle_frames=%d batch_ms=%.2f" % [
		tag, ready_ms, ready_block_ms, first_frame_ms, playable_ms,
		float(Time.get_ticks_usec() - t0) / 1000.0, settle_frames,
		float(StaticMeshBatcher.last_batch_ms)])
	return world


func loaded_player(world: Node3D) -> Node3D:
	return world.get_node_or_null("Player") as Node3D


func _teleport(world: Node3D, pos: Vector3) -> void:
	var player: Node3D = loaded_player(world)
	player.global_position = pos
	player.set("velocity", Vector3.ZERO)


func _report_counts(world: Node3D) -> void:
	var nodes: int = 0
	var meshes_visible: int = 0
	var meshes_total: int = 0
	var surfaces_visible: int = 0
	var colliders: int = 0
	var multimesh: int = 0
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		nodes += 1
		if node is MeshInstance3D:
			meshes_total += 1
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.is_visible_in_tree() and mi.mesh != null:
				meshes_visible += 1
				surfaces_visible += mi.mesh.get_surface_count()
		if node is CollisionShape3D:
			colliders += 1
		if node is MultiMeshInstance3D:
			multimesh += 1
		for child: Node in node.get_children():
			stack.append(child)
	for child: Node in world.get_children():
		var rn: int = 0
		var rm: int = 0
		var rv: int = 0
		var rs: int = 0
		var rc: int = 0
		var rstack: Array[Node] = [child]
		while not rstack.is_empty():
			var rn_node: Node = rstack.pop_back()
			rn += 1
			if rn_node is MeshInstance3D:
				rm += 1
				var rmi: MeshInstance3D = rn_node as MeshInstance3D
				if rmi.is_visible_in_tree() and rmi.mesh != null:
					rv += 1
					rs += rmi.mesh.get_surface_count()
			if rn_node is CollisionShape3D:
				rc += 1
			for grandchild: Node in rn_node.get_children():
				rstack.append(grandchild)
		print("[perf_probe] root=%s nodes=%d meshes=%d visible=%d surfaces=%d colliders=%d" % [
			child.name, rn, rm, rv, rs, rc])
	print(("[perf_probe] counts nodes=%d mesh_total=%d mesh_visible=%d surfaces_visible=%d "
		+ "colliders=%d multimesh_instances=%d monitors: objects=%.0f resources=%.0f "
		+ "static_mem_mb=%.1f draw_calls=%.0f primitives=%.0f video_mem_mb=%.1f "
		+ "time_process_ms=%.2f time_physics_ms=%.2f fps=%.1f") % [
		nodes, meshes_total, meshes_visible, surfaces_visible, colliders, multimesh,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_FPS)])


func _stats_line(tag: String, samples_ms: Array[float]) -> void:
	if samples_ms.is_empty():
		print("[perf_probe] %s no samples" % tag)
		return
	var sorted: Array[float] = samples_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for v: float in samples_ms:
		total += v
	var n: int = sorted.size()
	var p95: float = sorted[clampi(int(ceil(0.95 * float(n))) - 1, 0, n - 1)]
	var p99: float = sorted[clampi(int(ceil(0.99 * float(n))) - 1, 0, n - 1)]
	print(("[perf_probe] %s frames=%d mean_ms=%.3f p50_ms=%.3f p95_ms=%.3f p99_ms=%.3f "
		+ "max_ms=%.3f over16ms=%d over33ms=%d over50ms=%d") % [
		tag, n, total / float(n), sorted[n / 2], p95, p99, sorted[n - 1],
		_count_over(samples_ms, 16.67), _count_over(samples_ms, 33.33),
		_count_over(samples_ms, 50.0)])


func _count_over(samples: Array[float], limit: float) -> int:
	var c: int = 0
	for v: float in samples:
		if v > limit:
			c += 1
	return c


func _sim_frames(world: Node3D, tag: String, player: Node3D, dir: Vector2, sprint: bool,
		jog: bool, stroll: bool, frames: int, use_process: bool) -> void:
	if player == null:
		print("[perf_probe] %s NO PLAYER" % tag)
		return
	var samples: Array[float] = []
	var last: int = Time.get_ticks_usec()
	var phys_before: float = Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var proc_before: float = Performance.get_monitor(Performance.TIME_PROCESS)
	for i: int in frames:
		if use_process:
			await process_frame
		else:
			# VillageWorld._process zeroes external_direction from the touch pad every idle
			# frame, so re-assert movement just before each physics tick runs.
			await physics_frame
			player.set("external_direction", dir)
			player.set("external_sprint", sprint)
			player.set("external_jog", jog)
			player.set("external_walk", stroll)
		var now: int = Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
	if not use_process:
		await physics_frame
	player.set("external_direction", dir * 0.0)
	player.set("external_sprint", false)
	player.set("external_jog", false)
	player.set("external_walk", false)
	_stats_line(tag, samples)
	print("[perf_probe] %s end_pos=%s clip=%s speed=%.2f phys_cpu_delta_ms=%.2f proc_cpu_delta_ms=%.2f" % [
		tag, str(player.global_position), str(player.call("current_clip")),
		float(player.call("planar_speed")),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) - phys_before,
		Performance.get_monitor(Performance.TIME_PROCESS) - proc_before])


func _time_save_writes() -> void:
	var samples: Array[float] = []
	var runs: int = 40
	for i: int in runs:
		var t0: int = Time.get_ticks_usec()
		_gs.call("save_player_position", Vector3(0.1 * float(i), 0.0, -10.0 - float(i)), 0.5, "village_world")
		samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	var path: String = _guard.path
	var size: int = -1
	if FileAccess.file_exists(path):
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f != null:
			size = int(f.get_length())
			f.close()
	_stats_line("save_player_position_ms", samples)
	print("[perf_probe] save_file_bytes=%d path=%s" % [size, path])
	var async_samples: Array[float] = []
	for i: int in runs:
		var ta: int = Time.get_ticks_usec()
		_gs.call("save_player_position", Vector3(0.1 * float(i), 0.0, -10.0 - float(i)), 0.5, "village_world", true)
		async_samples.append(float(Time.get_ticks_usec() - ta) / 1000.0)
	_stats_line("save_player_position_deferred_dispatch_ms", async_samples)
	_save_system.call("flush_pending_writes")
	var payload: Dictionary = _save_system.call("read_save")
	var write_samples: Array[float] = []
	for i: int in 40:
		var tw: int = Time.get_ticks_usec()
		_save_system.call("write_save", payload)
		write_samples.append(float(Time.get_ticks_usec() - tw) / 1000.0)
	_stats_line("write_save_only_ms", write_samples)
	var wrapped: Dictionary = {"version": 2, "payload": payload}
	var str_samples: Array[float] = []
	for i: int in 40:
		var ts: int = Time.get_ticks_usec()
		JSON.stringify(wrapped)
		str_samples.append(float(Time.get_ticks_usec() - ts) / 1000.0)
	_stats_line("json_stringify_only_ms", str_samples)


func _time_hot_paths(world: Node3D) -> void:
	var n: int = 600
	var t0: int = Time.get_ticks_usec()
	for i: int in n:
		world.call("_update_nameplate_anchor")
	print("[perf_probe] nameplate_anchor_each_ms=%.4f" % (
		float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)))
	t0 = Time.get_ticks_usec()
	for i: int in n:
		world.call("_update_interaction")
	print("[perf_probe] interaction_each_ms=%.4f" % (
		float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)))
	var player: Node3D = loaded_player(world)
	if player != null:
		t0 = Time.get_ticks_usec()
		for i: int in n:
			player.call("_animation_clip_names")
		print("[perf_probe] clip_names_each_ms=%.4f" % (
			float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)))
		t0 = Time.get_ticks_usec()
		var walk_pref: Array[String] = ["Walk"]
		for i: int in n:
			player.call("_find_clip", walk_pref)
		print("[perf_probe] find_clip_walk_each_ms=%.4f" % (
			float(Time.get_ticks_usec() - t0) / 1000.0 / float(n)))
