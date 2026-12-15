extends Node
## TEST-ONLY. Phase 15D H1-a: SceneRouter.run_preview_cleanup() quiesces a
## preview village's deferred merge, detaches it out-of-tree, and frees it
## leaf-up at a per-frame budget, so the CharacterSelect -> PlayerHub swap
## frees only the CS shell.
##
## Run as a project scene so the real autoloads are instantiated:
##
##   & "C:\dev\godot\Godot.exe" --headless --path "C:\Maglambing-Word-Quest" \
##       --quit-after 12000 res://scenes/ui/test_h1a_preview_cleanup_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/phase15d/h1a_cleanup
##
## Tier A: synthetic fake tree + gate-failure (bogus destination must never
## run cleanup). Tier B: the real CharacterSelect preview village.

const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const BOGUS_SCENE: String = "res://scenes/ui/DoesNotExistPhase15d.tscn"
const MAX_POLLS: int = 1800
const ROUTER_IDLE_POLLS: int = 600

var _failures: int = 0
var _checks: int = 0
var _harness_path: String = ""
var _save: TestSaveGuard = null
var _fake_counter: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("test_h1a_preview_cleanup")
	_harness_path = scene_file_path
	print("WORD QUEST - H1-a preview cleanup test")
	if not _real_autoloads_present():
		_report()
		return
	_detach_from_current_scene()
	await _run()
	_report()


func _detach_from_current_scene() -> void:
	var tree: SceneTree = get_tree()
	if tree.current_scene == self:
		tree.current_scene = null


func _run() -> void:
	await _run_tier_a()
	await _run_tier_b()


func _run_tier_a() -> void:
	print("-- Tier A: synthetic fake village --")
	var fake_root: Node3D = Node3D.new()
	fake_root.name = "FakeVillage"
	add_child(fake_root)
	_populate(fake_root, 4)
	var refs: Array[Node] = []
	var stack: Array[Node] = [fake_root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		refs.append(current)
		for child: Node in current.get_children():
			stack.append(child)
	var snapshot_count: int = refs.size()
	_check(snapshot_count >= 300, "Tier A: fake tree has >= 300 nodes (n=%d)" % snapshot_count)

	var registry: Dictionary = {"ticks": 0}
	_fake_merge(fake_root, registry)

	# Gate failure: a destination that cannot load must never trigger cleanup.
	_check(SceneRouter.register_detach_candidate(fake_root), "Tier A: register_detach_candidate accepted")
	var accepted: bool = SceneRouter.goto_scene_faded(BOGUS_SCENE)
	print("   info goto_scene_faded(bogus) returned %s (async failure also acceptable)" % str(accepted))
	_check(await _await_router_idle(), "Tier A: router returned to idle after bogus-path failure")
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(is_instance_valid(fake_root), "Tier A: fake root still valid after gate failure")
	_check(is_instance_valid(fake_root) and fake_root.get_parent() != null,
		"Tier A: fake root still has a parent after gate failure (no detach ran)")
	_check(SceneRouter.register_detach_candidate(fake_root),
		"Tier A: candidate cleared by failure (re-register returns true)")

	# Re-register, then run the seam directly.
	_check(SceneRouter.register_detach_candidate(fake_root), "Tier A: re-register accepted")
	var stats: Dictionary = await SceneRouter.run_preview_cleanup(fake_root, 4.0)
	print("   Tier A stats: %s" % str(stats))
	_check(str(stats.get("fallback", "?")) == "", "Tier A: fallback is empty (clean completion)")
	_check(int(stats.get("nodes", -1)) == snapshot_count,
		"Tier A: nodes == snapshot count (%d)" % snapshot_count)
	_check(int(stats.get("freed", -1)) == snapshot_count,
		"Tier A: freed == snapshot count (%d)" % snapshot_count)
	_check(float(stats.get("slice_max_ms", 999.0)) <= 8.0,
		"Tier A: slice_max_ms <= 8.0 (actual %.2f)" % float(stats.get("slice_max_ms", -1.0)))
	_check(not is_instance_valid(fake_root), "Tier A: fake root invalid after cleanup")
	var all_invalid: bool = true
	for ref: Node in refs:
		if is_instance_valid(ref):
			all_invalid = false
			break
	_check(all_invalid, "Tier A: every recorded node ref invalid after cleanup")

	var ticks_frozen: int = int(registry["ticks"])
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_check(int(registry["ticks"]) == ticks_frozen,
		"Tier A: fake merge ticks frozen after cleanup (%d)" % ticks_frozen)

	var stats_again: Dictionary = await SceneRouter.run_preview_cleanup(fake_root, 4.0)
	_check(str(stats_again.get("fallback", "")) == "invalid_root",
		"Tier A: second cleanup on freed root returns invalid_root without error")


func _run_tier_b() -> void:
	print("-- Tier B: real CharacterSelect preview village --")
	var cs_scene: PackedScene = load(CHARACTER_SELECT_SCENE) as PackedScene
	_check(cs_scene != null, "Tier B: CharacterSelect scene loads")
	if cs_scene == null:
		return
	var cs: Node = cs_scene.instantiate()
	add_child(cs)
	var village: Node = null
	var ready: bool = false
	for poll: int in MAX_POLLS:
		await get_tree().process_frame
		if not is_instance_valid(cs):
			break
		var boy_p: Object = cs.get("boy_preview")
		var girl_p: Object = cs.get("girl_preview")
		village = cs.get("village") as Node
		if boy_p != null and girl_p != null and village != null \
				and is_instance_valid(village) and bool(village.get("_build_finished")):
			ready = true
			break
	_check(ready, "Tier B: previews + village built (_build_finished)")
	if not ready or village == null or not is_instance_valid(village):
		return
	for settle: int in 5:
		await get_tree().process_frame

	var snapshot_count: int = 0
	var stack: Array[Node] = [village]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		snapshot_count += 1
		for child: Node in current.get_children():
			stack.append(child)
	print("   Tier B: village snapshot nodes=%d" % snapshot_count)
	_check(snapshot_count > 10000, "Tier B: village snapshot > 10000 nodes (n=%d)" % snapshot_count)

	var stats2: Dictionary = await SceneRouter.run_preview_cleanup(village, 4.0)
	print("   Tier B stats: %s" % str(stats2))
	_check(str(stats2.get("fallback", "?")) == "", "Tier B: fallback is empty (clean completion)")
	_check(int(stats2.get("freed", -1)) == snapshot_count,
		"Tier B: freed == snapshot count (%d)" % snapshot_count)
	_check(int(stats2.get("nodes", -1)) == snapshot_count,
		"Tier B: nodes == snapshot count (%d)" % snapshot_count)
	_check(not is_instance_valid(village), "Tier B: village invalid after cleanup")
	_check(is_instance_valid(cs), "Tier B: CharacterSelect shell still valid (cleanup freed no CS node)")


func _populate(parent: Node, depth_remaining: int) -> void:
	if depth_remaining <= 0:
		return
	for i: int in 4:
		_fake_counter += 1
		var child: Node3D = Node3D.new()
		child.name = "Fake_%d" % _fake_counter
		parent.add_child(child)
		_populate(child, depth_remaining - 1)


func _fake_merge(root: Node, registry: Dictionary) -> void:
	while is_instance_valid(root) and not bool(root.get_meta("wq_batch_cancelled", false)):
		registry["ticks"] = int(registry["ticks"]) + 1
		await get_tree().process_frame


func _await_router_idle() -> bool:
	for frame: int in ROUTER_IDLE_POLLS:
		await get_tree().process_frame
		if not SceneRouter.is_changing_scene():
			return true
	return false


func _real_autoloads_present() -> bool:
	var all_present: bool = get_tree().root.get_node_or_null("SceneRouter") != null \
		and get_tree().root.get_node_or_null("GameState") != null \
		and get_tree().root.get_node_or_null("SaveSystem") != null \
		and get_tree().root.get_node_or_null("AudioManager") != null
	if not all_present:
		_fail("autoloads missing")
	return all_present


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("[H1A] RESULT: PASS - %d checks." % _checks)
		get_tree().quit(0)
		return
	print("[H1A] RESULT: FAIL - %d assertion(s) failed out of %d checks." % [_failures, _checks])
	get_tree().quit(1)
