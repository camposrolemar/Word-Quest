extends Node
## TEST-ONLY. The asynchronous village transition used by the Player Hub.
##
## WHAT THIS PROVES
##   * `SceneRouter.prewarm_scene()` reports when a PackedScene is ready without changing
##     scene, and the same PackedScene is then used by `goto_scene_async()`.
##   * The async route keeps `is_changing_scene()` true across the load and clears it after
##     the village is current.
##   * Progress reaches the caller, including the final 1.0.
##   * The arrived village still has its player, HUD and static batches, and records its
##     own build cost for the transition probe.
##   * An invalid async path fails cleanly and does not leave the router stuck.
##
## WHAT THIS DOES NOT PROVE
##   A physical Android device, or the visual smoothness of the loading card. Both are
##   reported from the desktop windowed probe, not asserted here.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_transition_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const BATCH_PATH: String = "StaticBatches"
const PLAYER_PATH: String = "Player"
const HUD_PATH: String = "HUD"

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_3d_transition_loading")
	print("== 3D transition: async prewarm and change ==")
	await get_tree().process_frame

	GameState.reset_progress()
	GameState.set_profile("Transition Tester", "boy")
	if get_tree().current_scene == self:
		get_tree().current_scene = null

	await _run()
	_report()


func _run() -> void:
	await _check_failure_recovery()
	var prewarm_ok: bool = SceneRouter.prewarm_scene(VILLAGE_SCENE)
	_check(prewarm_ok, "prewarm_scene() accepted the village path")
	var warmed: bool = await _wait_until(
		func() -> bool: return SceneRouter.is_scene_prewarmed(VILLAGE_SCENE), 3600)
	_check(warmed, "the village PackedScene finished prewarming")
	_check(not SceneRouter.is_changing_scene(),
		"a plain prewarm does not count as a scene change")

	var progress_values: Array = []
	var progress: Callable = func(ratio: float) -> void:
		progress_values.append(ratio)
	var started: bool = SceneRouter.goto_scene_async(VILLAGE_SCENE, progress)
	_check(started, "goto_scene_async() accepted the prewarmed path")
	_check(SceneRouter.is_changing_scene(),
		"the router reports a change in progress while the async hand-off is pending")
	# Truthful progress: a prewarmed PackedScene is NOT a ready destination. The old
	# router forced 1.0 here, before the scene change even happened.
	_check(not progress_values.is_empty() and float(progress_values[-1]) < 1.0,
		"progress stays below 1.0 before the destination scene is ready (got %s)" % str(
			progress_values[-1] if not progress_values.is_empty() else "none"))

	var world: Node = await _await_scene(VILLAGE_SCENE, 900)
	_check(world != null and world is VillageWorld, "the async route arrives at VillageWorld")
	_check(not SceneRouter.is_changing_scene(), "the router clears its in-progress flag")
	_check(SceneRouter.current_scene_path() == VILLAGE_SCENE,
		"the router's current scene is VillageWorld")
	_check(not progress_values.is_empty(), "the caller received progress callbacks")
	# 1.0 is reported at genuine readiness (after arrival + first frames),
	# which can lag the scene becoming current by a frame or two.
	var reported_full: bool = await _wait_until(
		func() -> bool: return not progress_values.is_empty() and float(progress_values[-1]) >= 1.0,
		360)
	_check(reported_full, "the caller eventually receives the final 1.0")
	if not progress_values.is_empty():
		_check(is_equal_approx(float(progress_values[-1]), 1.0),
			"the final progress value is 1.0 (got %s)" % str(progress_values[-1]))
		# Monotonic, and 1.0 appears exactly once, as the final value.
		var monotonic: bool = true
		var full_count: int = 0
		for i: int in progress_values.size():
			var v: float = float(progress_values[i])
			if v >= 1.0:
				full_count += 1
			if i > 0 and v < float(progress_values[i - 1]) - 0.0001:
				monotonic = false
		_check(monotonic, "reported progress never regresses")
		_check(full_count == 1, "progress reaches 1.0 exactly once, at readiness (got %d)" % full_count)
		# The loading overlay must be gone shortly after readiness, not left up.
		var overlay_gone: bool = await _wait_until(
			func() -> bool: return get_tree().root.find_child("LoadingScreen", true, false) == null,
			180)
		_check(overlay_gone, "no LoadingScreen remains after a successful transition")

	if world != null:
		var player: Node = world.get_node_or_null(PLAYER_PATH)
		var hud: Node = world.get_node_or_null(HUD_PATH)
		var batches: Node = world.get_node_or_null(BATCH_PATH)
		_check(player != null and player.is_physics_processing(), "the avatar is processing")
		_check(hud != null, "the HUD is present")
		_check(batches != null and batches.get_child_count() > 0,
			"the static world was batched")
		# At most one batch instance per authored root in STATIC_BATCH_ROOTS (10 roots; a
		# root whose meshes are all ineligible, such as the bare School marker building,
		# contributes none). The bound guards the grouping, not the exact root list.
		_check(batches != null and batches.get_child_count() <= 10,
			"batches are grouped per authored root, not per material (got %d)" % [
				batches.get_child_count() if batches != null else -1])
		_check(VillageWorld.last_ready_ms > 0.0,
			"the world recorded its build cost (%.1f ms)" % VillageWorld.last_ready_ms)
		_check(StaticMeshBatcher.last_batch_ms > 0.0,
			"the batcher recorded its cost (%.1f ms)" % StaticMeshBatcher.last_batch_ms)
		# Destination build-progress API the router stages its bar on.
		_check(world.has_method("get_loading_progress"),
			"VillageWorld exposes get_loading_progress()")
		if world.has_method("get_loading_progress"):
			_check(is_equal_approx(float(world.call("get_loading_progress")), 1.0),
				"a built village reports loading progress 1.0")
		var fresh_packed: PackedScene = ResourceLoader.load(VILLAGE_SCENE) as PackedScene
		var fresh: Node = fresh_packed.instantiate()
		_check(fresh.has_method("get_loading_progress")
			and is_equal_approx(float(fresh.call("get_loading_progress")), 0.0),
			"an unbuilt village reports loading progress 0.0")
		fresh.free()




func _check_failure_recovery() -> void:
	# A failed async load must surface, release the router, and leave no
	# loading overlay behind (regression: _fail_async used to leave the black
	# LoadingScreen up forever, wedging every retry).
	var failed_paths: Array = []
	var on_failed: Callable = func(path: String) -> void: failed_paths.append(path)
	SceneRouter.scene_change_failed.connect(on_failed)
	var started: bool = SceneRouter.goto_scene_async("res://scenes/ui/DoesNotExistScene.tscn")
	_check(started, "bogus async path is accepted for threaded load")
	var failed: bool = await _wait_until(
		func() -> bool: return not failed_paths.is_empty(), 3600)
	_check(failed, "bogus async path emits scene_change_failed")
	_check(not SceneRouter.is_changing_scene(), "router is not stuck after async failure")
	_check(SceneRouter.get("_loading_screen") == null,
		"loading overlay reference is released after async failure")
	for frame: int in 30:
		await get_tree().process_frame
	_check(get_tree().root.find_child("LoadingScreen", true, false) == null,
		"no LoadingScreen remains in the tree after async failure")
	SceneRouter.scene_change_failed.disconnect(on_failed)


func _wait_until(predicate: Callable, max_frames: int) -> bool:
	for frame: int in max_frames:
		if bool(predicate.call()):
			return true
		await get_tree().process_frame
	return bool(predicate.call())


func _await_scene(path: String, max_frames: int) -> Node:
	for frame: int in max_frames:
		var current: Node = get_tree().current_scene
		if current != null and current.scene_file_path == path:
			return current
		await get_tree().process_frame
	return null


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		return
	_failures += 1
	print("FAIL: %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - %d async transition checks." % _checks)
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d of %d checks failed." % [_failures, _checks])
	get_tree().quit(1)
