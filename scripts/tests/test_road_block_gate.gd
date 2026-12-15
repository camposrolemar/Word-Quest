extends Node
## TEST-ONLY. The Road roadblock in the production 3D village: ONE fallen tree.
##
## WHAT THIS PROVES
##   * The world carries one visible, physical windthrown tree lying across the Road corridor:
##     one solid trunk, solid limbs, visible bark, a snapped end, a root plate and foliage.
##   * Its geometry stays inside the road and its shoulders, with NOTHING near the Church
##     (marker, yard and entrance stay clear).
##   * While Road's step4 is incomplete the player cannot walk, jog or run past the tree,
##     cannot jump over it, and cannot slip around either end of the collider coverage.
##   * Steps 1-3 alone keep the tree up; completing step4 hides it and disables its
##     colliders, and the same walk then gets past the old line toward the Church.
##   * The tree follows the stored completion after save_progress() and when a new world
##     instance loads, and the same blocked-walk checks hold for the Girl.
##   * REVIEW MODE never changes this gate: an incomplete Road stays visible AND solid,
##     and a completed Road stays hidden AND open, with the saved record untouched.
##
## Mirrors the geometry of `village_world.gd` (`_road_block_fallen_tree()`), so the test
## fails loudly if the placement rule drifts. Physical test against the real
## `CharacterBody3D` capsule and the real physics server, but headless.
##
## Run (save-isolated shape, matching the suite runner; without the isolation
## argument this harness fails closed on its entry assertions):
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 60000 \
##     res://scenes/gameplay/test_road_block_harness.tscn \
##     -- --test-save-dir=user://__test_saves__/road_block_gate/local

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Mirrors of `village_world.gd` constants.
const ROAD_BLOCK_LINE_Z: float = -20.0
const FALLEN_TREE_TOP_Y: float = 2.0
const ROAD_HALF_WIDTH: float = 3.5
const ROAD_SHOULDER_WIDTH: float = 0.65

## Where the walk test starts walking north from, and the threshold the tree holds the
## player at while the obstacle is up.
const WALK_START_Z: float = 15.0
const BLOCKED_MIN_Z: float = -21.5

var _world: Node3D = null
var _player: Player3D = null
var _save: TestSaveGuard = null
var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_road_block_gate")
	# Final-resolved-path isolation proof, before any mutation: the guard only narrows
	# an already-isolated SaveSystem, so verify the resolved save_path itself (not the
	# requested --test-save-dir) is the guard's file inside TEST_ROOT. A plain launch
	# without isolation must fail loudly here instead of running against production.
	_check(SaveSystem.test_isolated(), "road gate process resolves an isolated test save")
	_check(not SaveSystem.uses_production_save(), "road gate process is not on the production save")
	_check(_save != null and _save.is_active(), "road gate save guard is active")
	_check(SaveSystem.save_path == _save.path,
		"resolved save path equals the guard path (%s)" % SaveSystem.save_path)
	_check(SaveSystem.save_path.begins_with(SaveSystem.TEST_ROOT + "/"),
		"resolved save path lives under TEST_ROOT")
	print("MODE test_mode=%s writes_locked=%s path=%s" % [
		str(SaveSystem.test_isolated()), str(SaveSystem.get("writes_locked")), SaveSystem.save_path])
	if _failures > 0:
		_finish()
		return
	# This suite proves the SHIPPING progression rule. Pin review mode off so the main
	# checks run against the real gate; the review behaviour gets its own explicit tests.
	ActivityReviewMode.set_test_override(false)
	GameState.reset_progress()
	print("== roadblock gate: production 3D village (fallen tree) ==")
	await get_tree().process_frame
	_world = load(WORLD_SCENE).instantiate() as Node3D
	add_child(_world)
	await _frames(20)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		_check(false, "the production Player exists")
		_finish()
		return
	await _test_fallen_tree_structure()
	await _test_walk_blocked("boy")
	await _test_jog_blocked()
	await _test_run_blocked()
	await _test_jump_blocked()
	await _test_ends_blocked()
	await _test_southbound_blocked()
	_test_partial_completion_keeps_barrier()
	await _test_review_mode_keeps_incomplete_road_blocked()
	await _test_step4_without_home_stays_closed()
	await _test_step4_opens_road()
	await _test_review_mode_does_not_change_gate()
	await _test_real_play_finish_opens_and_return()
	await _test_session_record_heals_gate()
	await _test_save_round_trip()
	await _test_fresh_process_restart()
	await _test_blocked_again_for_girl()
	_finish()


## --- structure ---------------------------------------------------------------

func _test_fallen_tree_structure() -> void:
	print("")
	print("== fallen tree structure ==")
	var root: Node3D = _road_block()
	_check(root != null, "the village carries the RoadBlock root")
	var road_roots: int = 0
	var road_bodies: int = 0
	for candidate: Node in _all_nodes(_world):
		if candidate.name == "RoadBlock":
			road_roots += 1
		if candidate.name == "RoadBlockBody":
			road_bodies += 1
	_check(road_roots == 1, "the world has exactly one RoadBlock root (%d)" % road_roots)
	_check(road_bodies == 1, "the tree has exactly one static body (%d)" % road_bodies)
	var body: StaticBody3D = root.get_node_or_null("RoadBlockBody") as StaticBody3D
	_check(body != null, "RoadBlock carries a static body")
	if body == null:
		_check(false, "no RoadBlockBody to inspect")
		return
	var trunk_colliders: int = 0
	var branch_colliders: int = 0
	var min_x: float = 999.0
	var max_x: float = -999.0
	var tree_top: float = -999.0
	var all_enabled: bool = true
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			continue
		var part: String = str(collider.get_meta("road_block_part", ""))
		if part != "trunk" and part != "branch":
			continue
		if part == "trunk":
			trunk_colliders += 1
		else:
			branch_colliders += 1
		all_enabled = all_enabled and not collider.disabled
		var aabb: AABB = _collider_aabb(collider)
		min_x = minf(min_x, aabb.position.x)
		max_x = maxf(max_x, aabb.end.x)
		tree_top = maxf(tree_top, aabb.end.y)
	_check(trunk_colliders == 1, "the obstacle has one fallen trunk (%d)" % trunk_colliders)
	_check(branch_colliders >= 3, "the fallen tree has solid branches (%d)" % branch_colliders)
	var edge: float = ROAD_HALF_WIDTH + ROAD_SHOULDER_WIDTH + 1.0
	_check(min_x >= -edge and max_x <= edge,
		"the tree fits the road and its shoulders (x %.2f..%.2f, limit %.2f)"
		% [min_x, max_x, edge])
	_check(tree_top >= 1.8, "the tree is tall enough to block a jump (top %.2f)" % tree_top)
	_check(all_enabled, "every tree collider is enabled while Road is incomplete")
	_check(root.visible, "the tree is visible while Road is incomplete")
	# The Church marker and yard must stay clear; the Road stop marker must be reachable.
	var church: Vector3 = _world.call("marker_anchor", "church")
	var road_marker: Vector3 = _world.call("marker_anchor", "road")
	var nearest_church: float = 999.0
	var nearest_road: float = 999.0
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			continue
		var aabb: AABB = _collider_aabb(collider)
		var to_church: Vector3 = _closest_point(aabb, church)
		nearest_church = minf(nearest_church, to_church.distance_to(church))
		var to_road: Vector3 = _closest_point(aabb, road_marker)
		nearest_road = minf(nearest_road, to_road.distance_to(road_marker))
	_check(nearest_church > 5.0, "no tree geometry near the Church marker (%.2f m)" % nearest_church)
	_check(nearest_road > 3.6, "the tree does not cover the Road stop marker (%.2f m)" % nearest_road)
	# The visual parts that make it read as a windthrown tree rather than a log with sticks on it.
	var limb_meshes: int = 0
	var foliage_clusters: int = 0
	var leaf_triangles: int = 0
	for candidate: Node in _all_nodes(root):
		if candidate.name.begins_with("FallenTreeBranch"):
			limb_meshes += 1
		if candidate.name.begins_with("FallenTreeLeaf"):
			foliage_clusters += 1
			var leaves: MeshInstance3D = candidate as MeshInstance3D
			if leaves != null and leaves.mesh != null:
				for surface: int in leaves.mesh.get_surface_count():
					leaf_triangles += leaves.mesh.surface_get_array_len(surface) / 3
	_check(root.get_node_or_null("FallenTreeTrunk") != null, "the trunk mesh exists")
	_check(limb_meshes >= 5, "several limbs are visible (%d)" % limb_meshes)
	_check(foliage_clusters >= 2 and leaf_triangles >= 30,
		"green foliage is visible (%d cluster(s), %d leaves)" % [foliage_clusters, leaf_triangles])
	_check(root.get_node_or_null("FallenTreeBrokenEnd") != null,
		"the snapped end is modelled rather than sawn flat")
	_check(root.get_node_or_null("FallenTreeRootPlate") != null
			and root.get_node_or_null("FallenTreeRoots") != null,
		"the exposed root plate and roots exist")
	_check(root.get_node_or_null("FallenTreeContactShadow") != null,
		"the trunk carries a contact shadow")
	_check(root.get_node_or_null("FallenTreeDebris") != null, "leaf and bark debris is scattered")
	_capture("fresh_log_visible")


## --- blocked while incomplete ------------------------------------------------

func _test_walk_blocked(tag: String) -> void:
	print("")
	print("== walk blocked (%s) ==" % tag)
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	await _place_player(Vector3(0.0, 1.0, WALK_START_Z), 60)
	var start: Vector3 = _player.global_position
	print("    standing y=%.3f on_floor=%s" % [start.y, _player.is_on_floor()])
	Input.action_press("move_up")
	# 40 x 40 frames at 1.6 m/s is ~42 m: enough to reach the fallen tree at z = -18.65 and
	# prove the block stops the walk, rather than running out of budget short of it.
	for _frame in 40:
		await _frames(40)
	Input.action_release("move_up")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	print("    start.z=%.2f finish.z=%.2f" % [start.z, finish.z])
	_check(finish.z > BLOCKED_MIN_Z,
		"the learner could not walk north past the fallen tree (finish.z=%.2f)" % finish.z)
	_check(finish.z < WALK_START_Z - 4.0,
		"the learner walked north before the tree (finish.z=%.2f)" % finish.z)
	_check(finish.y > 0.0, "the learner stayed on the ground (y=%.2f)" % finish.y)


func _test_run_blocked() -> void:
	print("")
	print("== run blocked ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	await _place_player(Vector3(0.0, 1.0, WALK_START_Z), 60)
	_player.external_sprint = true
	Input.action_press("move_up")
	for _frame in 12:
		await _frames(40)
	Input.action_release("move_up")
	await _frames(10)
	_player.external_sprint = false
	var finish: Vector3 = _player.global_position
	print("    finish.z=%.2f" % finish.z)
	_check(finish.z > BLOCKED_MIN_Z,
		"the learner could not run north past the fallen tree (finish.z=%.2f)" % finish.z)


func _test_jog_blocked() -> void:
	print("")
	print("== jog blocked ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	await _place_player(Vector3(0.0, 1.0, WALK_START_Z), 60)
	_player.external_jog = true
	Input.action_press("move_up")
	for _frame in 16:
		await _frames(40)
	Input.action_release("move_up")
	await _frames(10)
	_player.external_jog = false
	var finish: Vector3 = _player.global_position
	print("    finish.z=%.2f" % finish.z)
	_check(finish.z > BLOCKED_MIN_Z,
		"the learner could not jog north past the fallen tree (finish.z=%.2f)" % finish.z)


## The tree ends at x ~= +/-4.7. The invisible meadow arms carry the same gate out to the
## world walls, so a learner cannot walk around either end through the grass. Start just
## south of the tree line and walk north through each lane.
func _test_ends_blocked() -> void:
	print("")
	print("== ends and meadow bypass blocked ==")
	for x: float in [4.4, 5.1, 5.8, 10.0, -4.4, -5.1, -5.8, -10.0]:
		await _place_player(Vector3(x, 1.0, -12.0), 30)
		Input.action_press("move_up")
		for _frame in 12:
			await _frames(40)
		Input.action_release("move_up")
		await _frames(6)
		var finish: Vector3 = _player.global_position
		print("    x=%+.1f finish.z=%.2f" % [x, finish.z])
		_check(finish.z > BLOCKED_MIN_Z,
			"the learner could not bypass the %s side at x=%+.1f (finish.z=%.2f)"
			% ["east" if x > 0.0 else "west", x, finish.z])


func _test_jump_blocked() -> void:
	print("")
	print("== jump blocked ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	await _place_player(Vector3(0.0, 1.0, WALK_START_Z), 60)
	var apex: float = -100.0
	_player.external_jump = true
	Input.action_press("jump")
	for _frame in 60:
		await _frames(1)
		apex = maxf(apex, _player.global_position.y)
	_player.external_jump = false
	Input.action_release("jump")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	print("    apex=%.2f tree_top=%.2f finish.z=%.2f" % [apex, FALLEN_TREE_TOP_Y, finish.z])
	_check(apex < FALLEN_TREE_TOP_Y - 0.3,
		"the learner's jump could not reach the tree (apex=%.2f, top=%.2f)"
		% [apex, FALLEN_TREE_TOP_Y])
	_check(finish.z > BLOCKED_MIN_Z,
		"the learner stayed south of the tree after the jump (finish.z=%.2f)" % finish.z)


## --- completion gates the tree -----------------------------------------------

func _test_partial_completion_keeps_barrier() -> void:
	print("")
	print("== steps 1-3 keep the tree ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	_check(not GameState.word_trail_completed("road"),
		"step4 alone defines Road completion")
	for step: String in ["step1", "step2", "step3"]:
		GameState.record_word_trail_step("road", step, 1, 1, [])
	_check(not GameState.word_trail_completed("road"),
		"completing steps 1-3 does not complete Road")
	_check(_road_block().visible, "the tree is still up after steps 1-3")
	_assert_gate(false, "steps 1-3 (all 7 colliders enabled)")


func _test_review_mode_keeps_incomplete_road_blocked() -> void:
	print("")
	print("== review mode cannot open an incomplete Road ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	ActivityReviewMode.set_test_override(true)
	_world.call("_sync_road_block")
	await _frames(2)
	_check(ActivityReviewMode.is_enabled(), "review mode switch is on")
	_check(not GameState.word_trail_completed("road"), "Road is still incomplete in review mode")
	_check(_road_block().visible, "an incomplete Road keeps the tree visible in review mode")
	_assert_gate(false, "review mode, incomplete Road")
	ActivityReviewMode.set_test_override(false)
	_world.call("_sync_road_block")
	await _frames(2)


## Mirrors Home PLAY's durable writes: the home_word_corner step4 record plus the
## session attempt that makes is_mission_completed("home") true.
func _complete_home() -> void:
	var hwc: Dictionary = GameState.home_word_corner.duplicate(true)
	hwc["step4_play"] = {"completed": true, "score": 20, "total": 20}
	GameState.home_word_corner = hwc
	GameState.record_attempt("home", 20, 20)


## The gate needs Home AND Road: step4 alone (only reachable today via review-mode
## bypass or a legacy save) must not open it.
func _test_step4_without_home_stays_closed() -> void:
	print("")
	print("== step4 without Home keeps the road closed ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	GameState.record_word_trail_step("road", "step4", 1, 1, [])
	_check(GameState.word_trail_completed("road"), "step4 is recorded")
	_check(not GameState.is_mission_completed("home"), "Home mission is not complete yet")
	await _frames(2)
	_assert_gate(false, "step4 without Home")


func _test_southbound_blocked() -> void:
	print("")
	print("== southbound blocked while incomplete ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	await _place_player(Vector3(0.0, 1.0, -35.0), 60)
	Input.action_press("move_down")
	for _frame in 12:
		await _frames(40)
	Input.action_release("move_down")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	print("    finish.z=%.2f" % finish.z)
	_check(finish.z > BLOCKED_MIN_Z and finish.z < -14.0,
		"the learner approaching from the north was held at the tree (finish.z=%.2f)" % finish.z)


func _test_step4_opens_road() -> void:
	print("")
	print("== step4 opens the road ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	# Step4 was recorded by _test_step4_without_home_stays_closed; completing Home now
	# must open the gate through the progression_changed signal alone (no manual sync).
	_complete_home()
	await _frames(2)
	_check(GameState.is_mission_completed("home"), "Home mission completes")
	_check(GameState.word_trail_completed("road"), "step4 completes Road")
	_check(not _road_block().visible, "the tree disappears once Home + Road are complete")
	_assert_gate(true, "Home + step4 complete")
	await _place_player(Vector3(0.0, 1.0, WALK_START_Z), 10)
	Input.action_press("move_up")
	# Same ~42 m budget as the blocked walk: the open road has to carry the learner past
	# z = -22.0 at 1.6 m/s within the window.
	for _frame in 40:
		await _frames(40)
	Input.action_release("move_up")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	print("    finish.z=%.2f" % finish.z)
	_check(finish.z < -22.0,
		"the learner walked north past the old tree (finish.z=%.2f)" % finish.z)


func _test_review_mode_does_not_change_gate() -> void:
	print("")
	print("== review mode does not change the saved gate ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	# Step 4 is already complete from the previous test. A visible tree with disabled
	# colliders was the bug: both must follow the same saved value in every mode.
	_check(GameState.word_trail_completed("road"), "Road step4 is complete before review mode")
	_check(not _road_block().visible, "the tree is hidden under the shipping rule")
	_assert_gate(true, "shipping rule, completed Road")
	ActivityReviewMode.set_test_override(true)
	_world.call("_sync_road_block")
	await _frames(2)
	_check(ActivityReviewMode.is_enabled(), "review mode switch is on")
	_check(not _road_block().visible, "a completed Road stays clear in review mode")
	_assert_gate(true, "review mode, completed Road")
	_check(GameState.word_trail_completed("road"),
		"review mode did not change the saved step4 completion")
	ActivityReviewMode.set_test_override(false)
	_world.call("_sync_road_block")
	await _frames(2)
	_check(not _road_block().visible, "turning review mode off keeps the saved gate")
	_assert_gate(true, "review mode off, completed Road")


## The full device path: finish the REAL SafeRoadPlay screen (its batched finish writes
## step4 + the session attempt), then cross north and return south in the same live
## village instance, through the overlay-close arms release, with no manual sync and
## no teleport between completion and crossing.
func _test_real_play_finish_opens_and_return() -> void:
	print("")
	print("== real Road PLAY finish opens the road and lets the learner return ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	GameState.reset_progress()
	_complete_home()
	for step: String in ["step1", "step2", "step3"]:
		GameState.record_word_trail_step("road", step, 1, 1, [])
	await _place_player(Vector3(0.0, 1.0, -10.0), 30)
	await _frames(2)
	_assert_gate(false, "before real PLAY finish")
	SafeRoadPlay.suppress_navigation = true
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load("res://scenes/ui/SafeRoadPlay.tscn") as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for frame: int in 6:
		await get_tree().process_frame
	await _play_full_local(screen)
	SafeRoadPlay.suppress_navigation = false
	_check(bool(screen.get("completed")), "real PLAY screen reached completion")
	_check(GameState.word_trail_completed("road"), "real PLAY recorded step4")
	_check(GameState.attempts_for("road") >= 1, "real PLAY recorded the session attempt")
	viewport.queue_free()
	await _frames(4)
	_assert_gate(true, "immediately after real PLAY finish (signal-driven)")
	# Overlay-close arms cycle must not re-solidify the gate.
	_world.call("set_road_gate_arms_suppressed", true)
	await _frames(2)
	_assert_gate(true, "arms suppressed after completion")
	_world.call("_on_overlay_closed")
	await _frames(2)
	_assert_gate(true, "after overlay-close arms release")
	for repeat: int in 3:
		_world.call("_sync_road_block")
		await _frames(1)
		_assert_gate(true, "idempotent resync %d" % repeat)
	_capture("open_after_finish")
	var north: Vector3 = await _cross_until(_player.global_position, "move_up", -24.0, true)
	_check(north.z < -24.0, "learner crossed north past the old tree line (z=%.2f)" % north.z)
	var south: Vector3 = await _cross_until(_player.global_position, "move_down", -10.0, false)
	_check(south.z > -10.0, "learner returned south toward Home (z=%.2f)" % south.z)
	_capture("returned_home")


## Legacy/generic profile: Road PLAY completion exists only as the durable session
## record (no canonical step4 — v1 migration, generic session path). The gate must
## honour that real completion instead of locking the learner out of Church forever.
func _test_session_record_heals_gate() -> void:
	print("")
	print("== session-record Road completion opens the gate ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	GameState.reset_progress()
	_complete_home()
	GameState.record_attempt("road", 20, 20)
	await _frames(2)
	_check(not GameState.word_trail_completed("road"), "canonical step4 absent in this profile")
	_check(GameState.is_mission_completed("road"), "durable Road session completion present")
	_assert_gate(true, "Home + Road session record (no step4)")
	var north: Vector3 = await _cross_until(Vector3(0.0, 1.0, -10.0), "move_up", -24.0, true)
	_check(north.z < -24.0, "learner crossed north on the healed profile (z=%.2f)" % north.z)
	var south: Vector3 = await _cross_until(_player.global_position, "move_down", -10.0, false)
	_check(south.z > -10.0, "learner returned south on the healed profile (z=%.2f)" % south.z)


func _test_save_round_trip() -> void:
	print("")
	print("== save round trip ==")
	if _road_block() == null:
		_check(false, "the world carries the RoadBlock root")
		return
	_check(GameState.save_progress(), "save_progress() succeeds")
	_check(bool(_world.call("_road_gate_completed")), "gate condition true after save_progress()")
	_check(not _road_block().visible, "the tree stays hidden after save_progress()")
	# Reload from disk (isolated file), free the old world properly, rebuild exactly one.
	_check(GameState.load_progress(), "isolated save reloads from disk")
	var old_world: Node3D = _world
	remove_child(old_world)
	old_world.free()
	_world = null
	await _frames(5)
	_world = load(WORLD_SCENE).instantiate() as Node3D
	add_child(_world)
	await _frames(20)
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "the reloaded world has a Player")
	var block2: Node3D = _world.get_node_or_null("RoadBlock") as Node3D
	_check(block2 != null and not block2.visible, "the tree is hidden in the reloaded world")
	_assert_gate(true, "reloaded world from disk save")
	var roots: int = 0
	for candidate: Node in _all_nodes(get_tree().root):
		if candidate.name == "RoadBlock":
			roots += 1
	_check(roots == 1, "exactly one RoadBlock exists in the whole tree after re-entry (%d)" % roots)
	var north: Vector3 = await _cross_until(Vector3(0.0, 1.0, -10.0), "move_up", -24.0, true)
	_check(north.z < -24.0, "reloaded profile crosses north (z=%.2f)" % north.z)
	var south: Vector3 = await _cross_until(_player.global_position, "move_down", -10.0, false)
	_check(south.z > -10.0, "reloaded profile returns south (z=%.2f)" % south.z)


## Fresh-process relaunch: a separate Godot process loads the same isolated save and
## must find the gate open and crossable (the device quit/reopen case).
func _test_fresh_process_restart() -> void:
	print("")
	print("== fresh-process restart keeps the gate open ==")
	var output: Array = []
	var args: PackedStringArray = PackedStringArray([
		"--headless",
		"--path", ProjectSettings.globalize_path("res://"),
		"--quit-after", "2400",
		"--script", "res://scripts/tests/road_block_restart_probe.gd",
		"--", "--test-save-dir=%s" % _save.dir,
	])
	var code: int = OS.execute(OS.get_executable_path(), args, output, true)
	var combined: String = ""
	for chunk: Variant in output:
		combined += str(chunk)
	_check(code == 0 and combined.contains("PROBE RESULT: PASS"),
		"fresh process finds the gate open and crosses both ways")
	if code != 0 or not combined.contains("PROBE RESULT: PASS"):
		print(combined)


func _test_blocked_again_for_girl() -> void:
	print("")
	print("== blocked again for the Girl ==")
	GameState.reset_progress()
	# Synthetic identity only: a real learner's registered name must never be a test fixture.
	GameState.set_profile("TEST_PLAYER_ONLY", "girl")
	await _frames(5)
	_check(_road_block() != null and _road_block().visible, "the tree is back for the Girl")
	_assert_gate(false, "fresh Girl profile")
	await _test_walk_blocked("girl")
	await _place_player(Vector3(5.8, 1.0, -12.0), 30)
	Input.action_press("move_up")
	for _frame in 12:
		await _frames(40)
	Input.action_release("move_up")
	await _frames(6)
	var meadow_finish: Vector3 = _player.global_position
	_check(meadow_finish.z > BLOCKED_MIN_Z,
		"the Girl could not bypass the east meadow gate (finish.z=%.2f)" % meadow_finish.z)


## --- helpers ---------------------------------------------------------------------

func _road_block() -> Node3D:
	var root: Node3D = _world.get_node_or_null("RoadBlock") as Node3D
	if root == null:
		print("    [WARN] RoadBlock root is missing")
	return root


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func _closest_point(aabb: AABB, point: Vector3) -> Vector3:
	return Vector3(
		clampf(point.x, aabb.position.x, aabb.end.x),
		clampf(point.y, aabb.position.y, aabb.end.y),
		clampf(point.z, aabb.position.z, aabb.end.z)
	)


## The world-space AABB of a collider, computed from the shape type.
func _collider_aabb(collider: CollisionShape3D) -> AABB:
	var local: AABB
	if collider.shape is CylinderShape3D:
		var cylinder: CylinderShape3D = collider.shape as CylinderShape3D
		local = AABB(
			Vector3(-cylinder.radius, -cylinder.height * 0.5, -cylinder.radius),
			Vector3(cylinder.radius * 2.0, cylinder.height, cylinder.radius * 2.0)
		)
	elif collider.shape is SphereShape3D:
		var sphere: SphereShape3D = collider.shape as SphereShape3D
		local = AABB(
			Vector3(-sphere.radius, -sphere.radius, -sphere.radius),
			Vector3.ONE * (sphere.radius * 2.0)
		)
	elif collider.shape is BoxShape3D:
		var box: BoxShape3D = collider.shape as BoxShape3D
		local = AABB(-box.size * 0.5, box.size)
	else:
		return AABB()
	return collider.global_transform * local


## Full gate state over the LIVE body children (not a cached list): exactly 7 shapes
## (trunk + root + 3 limbs + 2 gate arms), every one's disabled flag equal to
## expected_open, and the root visibility the inverse. Fails loudly on a wrong count
## so a builder change cannot silently shrink the gate.
func _assert_gate(expected_open: bool, label: String) -> void:
	var root: Node3D = _road_block()
	_check(root != null, "%s: RoadBlock root exists" % label)
	if root == null:
		return
	var body: StaticBody3D = root.get_node_or_null("RoadBlockBody") as StaticBody3D
	_check(body != null, "%s: RoadBlockBody exists" % label)
	if body == null:
		return
	var shapes: Array[CollisionShape3D] = []
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape != null:
			shapes.append(shape)
	_check(shapes.size() == 7,
		"%s: barrier owns 7 colliders (got %d)" % [label, shapes.size()])
	var wrong: Array[String] = []
	for shape: CollisionShape3D in shapes:
		if shape.disabled != expected_open:
			wrong.append("%s[%s]" % [str(shape.name), str(shape.get_meta("road_block_part", "?"))])
	_check(wrong.is_empty(),
		"%s: every collider disabled=%s (wrong: %s)" % [label, str(expected_open), str(wrong)])
	_check(root.visible == not expected_open,
		"%s: root visible=%s" % [label, str(root.visible)])


## Hold a movement action until the player crosses beyond_z (sampled per physics
## frame), or the budget runs out. Returns the finish position.
func _cross_until(from: Vector3, action: String, beyond_z: float, northbound: bool) -> Vector3:
	await _place_player(from, 30)
	Input.action_press(action)
	var finish: Vector3 = _player.global_position
	for i: int in 1500:
		await get_tree().physics_frame
		finish = _player.global_position
		if northbound and finish.z < beyond_z:
			break
		if not northbound and finish.z > beyond_z:
			break
	Input.action_release(action)
	await _frames(10)
	return _player.global_position


## Rendered evidence only (windowed runs): saves the live frame beside the isolated
## save. Headless runs skip (dummy image).
func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless" or _save == null:
		return
	await get_tree().process_frame
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		return
	var path: String = "%s/%s.png" % [_save.dir, label]
	image.save_png(path)
	print("   capture saved: %s" % path)


# --- real SafeRoadPlay finish (mirrors test_safe_road_play.gd helpers) -------------

const PLAY_TARGETS: Array[String] = [
	"we", "can", "help", "said", "and", "we", "said", "can", "and", "help",
	"we", "can", "help", "and", "said", "we", "and", "said", "can", "help",
]


func _find_choice_local(screen: Node, target: String) -> Button:
	var stack: Array[Node] = [screen]
	while not stack.is_empty():
		var node: Node = stack.pop_back() as Node
		if node is Button:
			var button: Button = node as Button
			if button.text.strip_edges().to_lower() == target.to_lower() and button.visible and not button.disabled:
				return button
		for child: Node in node.get_children():
			stack.append(child)
	return null


func _play_full_local(screen: Control) -> void:
	screen.call("_reset_result_state")
	screen.set("phase", "part1")
	screen.set("item_index", 0)
	screen.set("score", 0)
	screen.set("part1_score", 0)
	screen.set("part2_score", 0)
	screen.set("completed", false)
	screen.set("completion_recorded", false)
	screen.set("wrong_choice", "")
	screen.call("_rebuild")
	await get_tree().process_frame
	for index: int in 20:
		var right: Button = _find_choice_local(screen, PLAY_TARGETS[index])
		if right != null:
			right.pressed.emit()
			await get_tree().process_frame
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null and next.visible and not next.disabled:
			next.pressed.emit()
			await get_tree().process_frame


func _place_player(position: Vector3, settle: int) -> void:
	_player.external_direction = Vector2.ZERO
	_player.external_jump = false
	_player.velocity = Vector3.ZERO
	_player.global_position = position
	await _frames(settle)


func _frames(count: int) -> void:
	for _frame in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	ActivityReviewMode.clear_test_override()
	if _world != null and is_instance_valid(_world):
		_world.free()
	# Production bracket: freeing the world fires VillageWorld._exit_tree's position
	# capture, and deferred checkpoint writes may still be queued on the worker.
	# Flush them into the sandbox first, then prove nothing escaped to production.
	SaveSystem.flush_pending_writes()
	_check(not SaveSystem.has_pending_write(), "no pending async save escapes the road gate sandbox")
	_check(SaveSystem.production_untouched(), "production save unchanged during the road gate run")
	if _save != null:
		if not _save.finish():
			_failures += 1
	print("== roadblock gate: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
