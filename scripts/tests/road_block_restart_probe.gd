extends SceneTree
## Fresh-process road-gate probe for WORD QUEST.
##
## Started by `test_road_block_gate.gd` as a separate Godot process against the SAME
## isolated save directory the parent harness wrote. It must never construct a
## TestSaveGuard (that would delete the save): it only loads the persisted profile,
## builds the production VillageWorld, asserts the gate is open (root hidden AND every
## collider disabled), then walks the player across the old tree line in BOTH
## directions. This is the quit/reopen case from the physical-device bug report.
##
## Usage:
##   Godot --headless --path <project> --script res://scripts/tests/road_block_restart_probe.gd \
##       -- --test-save-dir=<isolated dir>
##
## Prints `PROBE RESULT: PASS` or `PROBE RESULT: FAIL` and exits with the matching code.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SETTLE_FRAMES: int = 10
const CROSS_BUDGET: int = 4000

var _failures: int = 0
var _gs = null
var _ss = null
var _world: Node3D = null
var _player: Player3D = null
var _phase: int = 0
var _frames: int = 0


func _initialize() -> void:
	_gs = root.get_node_or_null("GameState")
	var save_system: Node = root.get_node_or_null("SaveSystem")
	_ss = save_system
	if _gs == null or save_system == null:
		_fail("the autoloads are unavailable in the restarted process")
		_finish()
		return
	if not bool(save_system.call("test_isolated")):
		_fail("the restarted process received no isolated test save directory")
		_finish()
		return
	_check(not bool(save_system.call("uses_production_save")),
		"the restarted process is not reading the production save")
	# Final resolved path (not merely the requested --test-save-dir) must live in TEST_ROOT.
	var resolved_path: String = str(save_system.get("save_path"))
	_check(resolved_path.begins_with("user://__test_saves__/"),
		"restarted process resolved path is under TEST_ROOT (%s)" % resolved_path)
	print("MODE test_mode=%s writes_locked=%s path=%s" % [
		str(bool(save_system.call("test_isolated"))),
		str(save_system.get("writes_locked")), resolved_path])
	if not bool(_gs.load_progress()):
		_fail("the restarted process could not read the persisted save")
		_finish()
		return
	_check(bool(_gs.call("is_mission_completed", "home")), "Home mission completed after relaunch")
	_check(bool(_gs.call("is_mission_completed", "road")) or bool(_gs.call("word_trail_completed", "road")),
		"Road completion persisted after relaunch")
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("VillageWorld.tscn did not load")
		_finish()
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("VillageWorld.tscn did not instantiate")
		_finish()
		return
	root.add_child(_world)


func _process(_delta: float) -> bool:
	if _world == null:
		return false
	_frames += 1
	if _phase == 0:
		if _frames < SETTLE_FRAMES:
			return false
		_check_gate()
		_player = _world.get_node_or_null("Player") as Player3D
		if _player == null:
			_fail("the restarted world built no Player")
			_finish()
			return false
		_place(Vector3(0.0, 1.0, -10.0))
		Input.action_press("move_up")
		_phase = 1
		_frames = 0
		return false
	if _phase == 1:
		if _player.global_position.z < -24.0:
			Input.action_release("move_up")
			_check(true, "restarted profile crosses north past the old tree line")
			Input.action_press("move_down")
			_phase = 2
			_frames = 0
			return false
		if _frames > CROSS_BUDGET:
			Input.action_release("move_up")
			_fail("restarted profile never crossed north (z=%.2f)" % _player.global_position.z)
			_finish()
			return false
		return false
	if _phase == 2:
		if _player.global_position.z > -10.0:
			Input.action_release("move_down")
			_check(true, "restarted profile returns south toward Home")
			_finish()
			return false
		if _frames > CROSS_BUDGET:
			Input.action_release("move_down")
			_fail("restarted profile never returned south (z=%.2f)" % _player.global_position.z)
			_finish()
			return false
		return false
	return false


func _place(position: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = position


func _check_gate() -> void:
	var root_node: Node3D = _world.get_node_or_null("RoadBlock") as Node3D
	if root_node == null:
		_fail("the restarted world carries no RoadBlock node")
		return
	_check(not root_node.visible, "the cleared Road barrier is not visible after relaunch")
	var body: StaticBody3D = root_node.get_node_or_null("RoadBlockBody") as StaticBody3D
	if body == null:
		_fail("the restarted barrier carries no RoadBlockBody")
		return
	var shapes: Array[Node] = root_node.find_children("*", "CollisionShape3D", true, false)
	_check(shapes.size() == 7, "the barrier owns 7 colliders after relaunch (got %d)" % shapes.size())
	var solid: int = 0
	for node: Node in shapes:
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape != null and not shape.disabled:
			solid += 1
	_check(solid == 0, "every cleared barrier collider is disabled after relaunch (%d solid)" % solid)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	# Free the world deterministically so its _exit_tree position capture lands in the
	# sandbox BEFORE the production bracket is measured, then flush queued writes.
	Input.action_release("move_up")
	Input.action_release("move_down")
	if _world != null and is_instance_valid(_world):
		_world.free()
		_world = null
	if _ss != null:
		_ss.call("flush_pending_writes")
		_check(not bool(_ss.call("has_pending_write")),
			"no pending async save escapes the restart probe sandbox")
		_check(bool(_ss.call("production_untouched")),
			"production save unchanged during the restart probe")
	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS")
		quit(0)
		return
	print("PROBE RESULT: FAIL - %d error(s)" % _failures)
	quit(1)
