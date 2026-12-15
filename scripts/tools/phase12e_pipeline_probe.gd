extends Node
## Phase 12E startup/gameplay-entry probe (windowed).
##
## Drives the real Title -> CharacterSelect -> PlayerHub -> VillageWorld pipeline
## through SceneRouter and the real screens, and reports each stage separately
## (scene load, destination readiness, previews, hub backdrop, village build) plus
## per-phase frame gaps. Desktop GL Compatibility proxy only: never Android evidence.
##
## Run:
##   Godot --path C:\Maglambing-Word-Quest --quit-after 20000 \
##       res://scenes/tools/phase12e_pipeline_probe.tscn \
##       -- --test-save-dir=user://__test_saves__/phase12e/pipeline

const TITLE_SCENE: String = "res://scenes/ui/TitleScreen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const HUB_SCENE: String = "res://scenes/ui/PlayerHub.tscn"
const MAP_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _save: TestSaveGuard = null
var _started_ms: int = 0
var _phase: String = "boot"
var _phase_started_ms: int = 0
var _frame_last_us: int = 0
var _frames: Dictionary = {}
var _hub_timing: bool = false
var _hub_frames: Array[float] = []
var _marks: Array[String] = []
var _last_mark: String = "boot"
var _failures: int = 0
var _cs_boy_ms: int = -1
var _cs_girl_ms: int = -1
var _cs_ready_ms: int = -1
var _cs_world_ms: int = -1
var _cs_reveal_shot: bool = false
var _cs_reveal_colors: int = 0


func _ready() -> void:
	_started_ms = Time.get_ticks_msec()
	_save = TestSaveGuard.new("phase12e_pipeline_probe")
	if _save == null or _save.path.is_empty():
		push_error("[P12E] save guard not isolated; aborting")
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
	if _hub_timing:
		_hub_frames.append(frame_ms)
	if frame_ms > 70.0:
		print("[P12E] hitch phase=%s ms=%.1f since_mark=%s" % [
			_phase, frame_ms, _last_mark])


func _set_phase(next: String) -> void:
	if not _phase.is_empty() and _phase != next:
		print("[P12E] phase_end=%s %s" % [_phase, _stats(_phase)])
	_phase = next
	_phase_started_ms = Time.get_ticks_msec()


func _mark(label: String) -> void:
	var now: int = Time.get_ticks_msec()
	var line: String = "[P12E] mark=%s t_ms=%d since_start_ms=%d phase=%s" % [
		label, now, now - _started_ms, _phase]
	print(line)
	_marks.append(line)
	_last_mark = label
	if label == "hub_activated":
		_hub_frames.clear()
		_hub_timing = true


func _stats(phase: String) -> String:
	return _stats_samples(_frames.get(phase, []) as Array)


func _stats_samples(samples: Array) -> String:
	if samples.is_empty():
		return "frames=0"
	var total: float = 0.0
	var worst: float = 0.0
	var over_33: int = 0
	var over_50: int = 0
	var over_70: int = 0
	var over_100: int = 0
	for value: Variant in samples:
		var ms: float = float(value)
		total += ms
		worst = maxf(worst, ms)
		if ms > 33.3:
			over_33 += 1
		if ms > 50.0:
			over_50 += 1
		if ms > 70.0:
			over_70 += 1
		if ms > 100.0:
			over_100 += 1
	return "frames=%d avg_ms=%.2f max_ms=%.2f over33=%d over50=%d over70=%d over100=%d" % [
		samples.size(), total / float(samples.size()), worst, over_33, over_50, over_70, over_100]


func _run() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")

	# Boot -> Title (a normal cold launch loads the title synchronously).
	_set_phase("title_load")
	print("[P12E] godot_autoloads_ready_ms=%d" % Time.get_ticks_msec())
	SceneRouter.goto_scene(TITLE_SCENE)
	if not await _await_scene(TITLE_SCENE, 1800):
		_fail("TitleScreen did not become current")
		_finish()
		return
	_mark("title_ready")
	# A learner needs a moment to read the title before tapping PLAY: give the
	# title's CharacterSelect prewarm the same idle window.
	await _wait_frames(45)
	_mark("character_select_prewarmed=%s" % str(
		SceneRouter.is_scene_prewarmed(CHARACTER_SELECT_SCENE)))

	# PLAY -> CharacterSelect. Measure the transition and the 12D-A readiness gate.
	_set_phase("cs_transition")
	var cs_t0: int = Time.get_ticks_msec()
	if not SceneRouter.goto_scene_faded(CHARACTER_SELECT_SCENE):
		_fail("PLAY transition was refused")
		_finish()
		return
	if not await _await_scene(CHARACTER_SELECT_SCENE, 3600):
		_fail("CharacterSelect did not become current")
		_finish()
		return
	_mark("cs_activated")
	var cs: Node = get_tree().current_scene
	var waited: int = 0
	while waited < 7200:
		await get_tree().process_frame
		waited += 1
		if cs == null or not is_instance_valid(cs):
			break
		if _cs_boy_ms < 0 and cs.get("boy_preview") != null:
			_cs_boy_ms = Time.get_ticks_msec()
			_mark("cs_boy_preview")
		if _cs_girl_ms < 0 and cs.get("girl_preview") != null:
			_cs_girl_ms = Time.get_ticks_msec()
			_mark("cs_girl_preview")
		if _cs_world_ms < 0:
			var world: Node = cs.get("village") as Node
			if world != null and float(world.get("last_ready_ms")) > 0.0:
				_cs_world_ms = Time.get_ticks_msec()
				_mark("cs_hub_world_built")
		if float(cs.call("get_loading_progress")) >= 1.0:
			_cs_ready_ms = Time.get_ticks_msec()
			_mark("cs_loading_progress_1.0")
			break
	# Prove the reveal is painted: wait for the router's overlay to actually
	# leave, then save the first frame the learner can see.
	var reveal_wait: int = 0
	while reveal_wait < 180 \
			and get_tree().root.find_child("LoadingScreen", true, false) != null:
		await get_tree().process_frame
		reveal_wait += 1
	await _capture("phase12e_cs_visible.png")
	_cs_reveal_shot = true
	_check(cs != null and _cs_boy_ms >= 0, "CharacterSelect built the boy preview")
	_check(cs != null and _cs_girl_ms >= 0, "CharacterSelect built the girl preview")
	_check(_cs_ready_ms >= 0, "CharacterSelect reported loading progress 1.0")
	print("[P12E] cs_vs_play_ms transition=%d" % (_cs_ready_ms - cs_t0))
	await _wait_frames(30)  # overlay fade + first usable frames

	# START -> PlayerHub.
	_set_phase("hub_transition")
	var name_input: LineEdit = cs.get_node_or_null("UI_Layer/NameInput") as LineEdit
	var start_button: Button = cs.get_node_or_null("UI_Layer/StartButton") as Button
	if name_input == null or start_button == null:
		_fail("CharacterSelect UI missing NameInput/StartButton")
		_finish()
		return
	name_input.text = "TEST_PLAYER_ONLY"
	cs.call("_on_card_pressed", "boy")
	cs.call("_on_start_pressed")
	if not await _await_scene(HUB_SCENE, 3600):
		_fail("PlayerHub did not become current")
		_finish()
		return
	_mark("hub_activated")
	var hub: Node = get_tree().current_scene
	var hub_t0: int = Time.get_ticks_msec()
	# Phase 12F A/B metric: when the deferred backdrop merge actually completes.
	# [last_seen_batch_ms, done_ms] -- -1 means it had not finished at the mark.
	var hub_batch: Array[int] = [int(round(StaticMeshBatcher.last_batch_ms)), -1]
	var backdrop_ready: bool = false
	var showcase_ready: bool = false
	var portrait_ready: bool = false
	var hub_waited: int = 0
	while hub_waited < 3600:
		await get_tree().process_frame
		hub_waited += 1
		_poll_hub_batch(hub_batch, hub_t0)
		if hub == null or not is_instance_valid(hub):
			break
		var backdrop: Node = hub.get("_world_backdrop") as Node
		if not backdrop_ready and backdrop != null and float(backdrop.get("last_ready_ms")) > 0.0:
			backdrop_ready = true
			_mark("hub_backdrop_built")
		if not showcase_ready and hub.get("_character_viewport") != null \
				and (hub.get("_character_viewport") as SubViewport).get_child_count() > 2:
			showcase_ready = true
			_mark("hub_showcase_avatar")
		if not portrait_ready and hub.get("_profile_viewport") != null \
				and (hub.get("_profile_viewport") as SubViewport).get_child_count() > 2:
			portrait_ready = true
			_mark("hub_portrait_avatar")
		if backdrop_ready and showcase_ready and portrait_ready:
			break
	_check(backdrop_ready, "PlayerHub built its live village backdrop")
	_check(showcase_ready, "PlayerHub built its showcase avatar")
	_check(portrait_ready, "PlayerHub built its portrait avatar")
	print("[P12E] hub_backdrop_wait_ms=%d" % (Time.get_ticks_msec() - hub_t0))

	# Optional linger (Phase 12F A/B): a real learner usually looks at the hub
	# for seconds, during which its deferred batch finishes. Measure whether the
	# adventure map then reuses that batch or rebuilds it.
	var hub_wait_ms: int = 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hub-wait="):
			hub_wait_ms = int(arg.trim_prefix("--hub-wait="))
	if hub_wait_ms > 0:
		var linger_until: int = Time.get_ticks_msec() + hub_wait_ms
		while Time.get_ticks_msec() < linger_until:
			await get_tree().process_frame
			_poll_hub_batch(hub_batch, hub_t0)
		_poll_hub_batch(hub_batch, hub_t0)
		print("[P12E] hub_linger_ms=%d batch_ms=%.1f hub_batch_done_ms=%d" % [
			hub_wait_ms, StaticMeshBatcher.last_batch_ms, hub_batch[1]])

	# Adventure Map -> VillageWorld.
	_set_phase("map_transition")
	var map_t0: int = Time.get_ticks_msec()
	_hub_timing = false
	print("[P12E] hub_window %s" % _stats_samples(_hub_frames))
	hub.call("_open_village")
	if not await _await_scene(MAP_SCENE, 7200):
		_fail("VillageWorld did not become current")
		_finish()
		return
	_mark("village_activated")
	var village: Node = get_tree().current_scene
	var first_frame_ms: int = -1
	var player_ms: int = -1
	var router_done_ms: int = -1
	var map_waited: int = 0
	while map_waited < 7200:
		await get_tree().process_frame
		map_waited += 1
		if village == null or not is_instance_valid(village):
			break
		if first_frame_ms < 0 and village.get("_perf_first_frame_done"):
			first_frame_ms = Time.get_ticks_msec()
			_mark("village_first_process_frame")
		var player: Node = village.get_node_or_null("Player")
		if player_ms < 0 and player != null and player.get("_model_root") != null:
			player_ms = Time.get_ticks_msec()
			_mark("village_player_configured")
		if router_done_ms < 0 and not SceneRouter.is_changing_scene() \
				and get_tree().root.find_child("LoadingScreen", true, false) == null:
			router_done_ms = Time.get_ticks_msec()
			_mark("village_router_ready")
		if float(village.call("get_loading_progress")) >= 1.0 and router_done_ms >= 0:
			break
	_mark("village_build_complete")
	print("[P12E] map_total_ms=%d build_ms=%.1f batch_ms=%.1f steps_done=%d" % [
		Time.get_ticks_msec() - map_t0,
		float(village.get("last_ready_ms")),
		float(StaticMeshBatcher.last_batch_ms),
		int(village.get("_build_steps_done"))])
	_check(float(village.get("last_ready_ms")) > 0.0, "VillageWorld recorded its build")
	_check(player_ms >= 0, "VillageWorld configured a live Player3D")
	_check(router_done_ms >= 0, "SceneRouter finished the village transition")
	_check(_count_worlds() == 1, "exactly one VillageWorld is live (got %d)" % _count_worlds())
	_check(get_tree().root.find_child("LoadingScreen", true, false) == null,
		"no LoadingScreen remains after arrival")
	var cam: Camera3D = get_viewport().get_camera_3d()
	_check(cam != null, "a Camera3D is current after arrival")
	var player_node: Node = village.get_node_or_null("Player")
	var shape: CollisionShape3D = (player_node.get_node_or_null("CollisionShape3D")
		as CollisionShape3D) if player_node != null else null
	_check(shape != null and shape.shape != null, "the player has a collision shape")
	_check(_cs_reveal_colors >= 8,
		"the first visible CharacterSelect frame is painted (distinct sampled colours: %d)"
		% _cs_reveal_colors)
	_report_counts(village)
	# Steady-state rendering sample (Part F): measured after the card is gone,
	# with the camera live and the learner idle at spawn.
	_set_phase("village_play")
	await _wait_frames(60)
	print("[P12E] draw_calls=%d primitives=%d fps=%.1f" % [
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		Engine.get_frames_per_second()])
	_set_phase("done")

	# Repeat entry in the same process: hub -> adventure map a second time, after
	# the first world has been freed. Proves re-entry does not stack worlds or
	# arrive without its player.
	_set_phase("repeat_entry")
	var second_t0: int = Time.get_ticks_msec()
	SceneRouter.goto_scene(HUB_SCENE)
	if not await _await_scene(HUB_SCENE, 2400):
		_fail("PlayerHub did not return for the second entry")
		_finish()
		return
	var hub_again: Node = get_tree().current_scene
	print("[P12E] second_hub_ms=%d" % (Time.get_ticks_msec() - second_t0))
	hub_again.call("_open_village")
	if not await _await_scene(MAP_SCENE, 7200):
		_fail("VillageWorld did not return on the second entry")
		_finish()
		return
	var again: Node = get_tree().current_scene
	var again_wait: int = 0
	while again_wait < 7200 and is_instance_valid(again) \
			and float(again.call("get_loading_progress")) < 1.0:
		await get_tree().process_frame
		again_wait += 1
	print("[P12E] second_map_ms=%d ready_ms=%.1f batch_ms=%.1f" % [
		Time.get_ticks_msec() - second_t0,
		float(again.get("last_ready_ms")), float(StaticMeshBatcher.last_batch_ms)])
	_check(_count_worlds() == 1, "repeat entry leaves exactly one VillageWorld (got %d)" % _count_worlds())
	_check(again.get_node_or_null("Player") != null, "repeat entry has its player")
	_check(get_tree().root.find_child("LoadingScreen", true, false) == null,
		"no LoadingScreen remains after repeat entry")
	_set_phase("done2")
	_finish()


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		print("[P12E] shot=%s unavailable" % name)
		return
	var distinct: Dictionary = {}
	for y: int in range(0, image.get_height(), 16):
		for x: int in range(0, image.get_width(), 16):
			distinct[image.get_pixel(x, y).to_rgba32()] = true
	_cs_reveal_colors = distinct.size()
	var path: String = "user://%s" % name
	if image.save_png(path) != OK:
		print("[P12E] shot=%s failed" % name)
		return
	print("[P12E] shot=%s colours=%d path=%s" % [
		name, _cs_reveal_colors, ProjectSettings.globalize_path(path)])


func _count_worlds() -> int:
	var count: int = 0
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.get_script() != null and node.scene_file_path == MAP_SCENE:
			count += 1
		for child: Node in node.get_children():
			stack.append(child)
	return count


func _report_counts(world: Node) -> void:
	var nodes: int = 0
	var meshes: int = 0
	var surfaces: int = 0
	var colliders: int = 0
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		nodes += 1
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			meshes += 1
			surfaces += (node as MeshInstance3D).mesh.get_surface_count()
		if node is CollisionShape3D:
			colliders += 1
		for child: Node in node.get_children():
			stack.append(child)
	print(("[P12E] counts nodes=%d meshes=%d surfaces=%d colliders=%d "
		+ "objects=%.0f resources=%.0f static_mem_mb=%.1f") % [
		nodes, meshes, surfaces, colliders,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0])


func _await_scene(path: String, max_frames: int) -> bool:
	for _i: int in max_frames:
		await get_tree().process_frame
		if SceneRouter.is_changing_scene():
			continue
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return true
	return false


func _wait_frames(count: int) -> void:
	for _i: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("[P12E] ok %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("[P12E] FAIL %s" % message)


## Records the first change of `StaticMeshBatcher.last_batch_ms` after hub activation.
## The batcher only stamps that field once a merge finishes, so a change means the
## PlayerHub backdrop merge completed (and its cache entry is now installable).
func _poll_hub_batch(state: Array[int], hub_t0: int) -> void:
	var batch: float = StaticMeshBatcher.last_batch_ms
	if state[1] < 0 and batch > 0.0 and int(round(batch)) != state[0]:
		state[1] = Time.get_ticks_msec() - hub_t0
		print("[P12E] hub_batch_complete_ms=%d batch_ms=%.1f" % [state[1], batch])
	state[0] = int(round(batch))


func _finish() -> void:
	if not _phase.is_empty():
		print("[P12E] phase_end=%s %s" % [_phase, _stats(_phase)])
	for phase: String in _frames:
		print("[P12E] frames phase=%s %s" % [phase, _stats(phase)])
	if _save != null and not _save.finish():
		_failures += 1
	print("[P12E] RESULT: %s failures=%d" % [
		"PASS" if _failures == 0 else "FAIL", _failures])
	get_tree().quit(0 if _failures == 0 else 1)
