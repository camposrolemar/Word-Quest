extends Node
## Phase 15B teardown forensic probe (dev only, read-only investigation).
##
## Builds a real CharacterSelect (own VillageWorld backdrop + boy/girl previews),
## then times synchronous subtree frees in components: previews, village,
## SubViewport container, CS remainder. A second fresh instance measures the
## whole-tree free (what the router's scene swap pays in one flush).
##
## Run (windowed, save-isolated):
##   Godot --path C:\Maglambing-Word-Quest --quit-after 20000 \
##       res://scenes/tools/phase15b_teardown_probe.tscn \
##       -- --test-save-dir=user://__test_saves__/phase15b/teardown

const CS_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("phase15b_teardown_probe")
	if _save == null or _save.path.is_empty():
		push_error("[P15B] save guard not isolated; aborting")
		get_tree().quit(2)
		return
	if get_tree().current_scene == self:
		get_tree().current_scene = null
	_run()


func _count_descendants(root: Node) -> int:
	var count: int = 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		count += 1
		for child: Node in node.get_children():
			stack.append(child)
	return count


func _await_cs_ready(cs: Node) -> bool:
	var waited: int = 0
	while waited < 3600:
		await get_tree().process_frame
		waited += 1
		var boy: Node = cs.get("boy_preview") as Node
		var girl: Node = cs.get("girl_preview") as Node
		var village: Node = cs.get("village") as Node
		if boy != null and girl != null and village != null \
				and bool(village.get("_build_finished")):
			# Let _play_idle coroutines settle before freeing previews.
			for _i: int in 5:
				await get_tree().process_frame
			return true
	return false


func _make_cs() -> Node:
	var packed: PackedScene = load(CS_SCENE) as PackedScene
	var cs: Node = packed.instantiate()
	add_child(cs)
	return cs


func _run() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	SceneRouter.prewarm_scene(VILLAGE_SCENE)
	var pw: int = 0
	while pw < 3600:
		await get_tree().process_frame
		pw += 1
		if SceneRouter.is_scene_prewarmed(VILLAGE_SCENE):
			break
	print("[P15B] village_prewarmed=%s" % str(SceneRouter.is_scene_prewarmed(VILLAGE_SCENE)))

	# Instance 1: component frees.
	var cs1: Node = await _make_cs()
	if not await _await_cs_ready(cs1):
		print("[P15B] FAIL cs1 never ready")
		get_tree().quit(1)
		return
	var village: Node = cs1.get("village") as Node
	var boy: Node = cs1.get("boy_preview") as Node
	var girl: Node = cs1.get("girl_preview") as Node
	var vc: Node = cs1.get_node_or_null("ViewportContainer")
	print("[P15B] counts village=%d previews=%d cs_total=%d" % [
		_count_descendants(village), _count_descendants(boy) + _count_descendants(girl),
		_count_descendants(cs1)])
	var t0: int = Time.get_ticks_usec()
	boy.get_parent().remove_child(boy)
	boy.free()
	var boy_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	girl.get_parent().remove_child(girl)
	girl.free()
	var girl_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	village.get_parent().remove_child(village)
	village.free()
	var village_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	vc.free()
	var viewport_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	cs1.free()
	var remainder_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("[P15B] components boy_ms=%.1f girl_ms=%.1f village_ms=%.1f viewport_ms=%.1f remainder_ms=%.1f sum_ms=%.1f" % [
		boy_ms, girl_ms, village_ms, viewport_ms, remainder_ms,
		boy_ms + girl_ms + village_ms + viewport_ms + remainder_ms])

	# Instance 2: whole-tree free in one shot (the router swap equivalent).
	var cs2: Node = await _make_cs()
	if not await _await_cs_ready(cs2):
		print("[P15B] FAIL cs2 never ready")
		get_tree().quit(1)
		return
	var total_nodes: int = _count_descendants(cs2)
	t0 = Time.get_ticks_usec()
	cs2.free()
	var total_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	print("[P15B] whole_tree_free_ms=%.1f nodes=%d" % [total_ms, total_nodes])
	print("[P15B] RESULT PASS")
	if _save != null:
		_save.finish()
	get_tree().quit(0)
