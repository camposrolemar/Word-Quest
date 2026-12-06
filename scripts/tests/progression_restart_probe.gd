extends SceneTree
## Fresh-process progression probe for WORD QUEST.
##
## Started by `test_progression_persistence.gd` as a *separate Godot process* with the same
## user data directory, so this is a genuine relaunch rather than a reopened scene. It reads
## the save file the previous process wrote, checks that every activity record, unlock and the
## resume point came back, then builds the production `VillageWorld` and confirms the cleared
## Road barrier is really clear -- hidden AND non-solid -- in the new process.
##
## Usage (the `--` separates Godot's own arguments from these):
##   Godot --headless --path <project> --script res://scripts/tests/progression_restart_probe.gd \
##       -- --test-save-dir=<isolated dir> <expected player x> <expected player y> \
##          <expected player z> <expected player rotation_y>
##
## The isolated directory is mandatory: a restart probe must never load the player's profile.
##
## Prints `PROBE RESULT: PASS` or `PROBE RESULT: FAIL` and exits with the matching code.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const LOCATIONS: Array[String] = [
	"home", "road", "church", "sari_sari_store",
	"farm", "gymnasium", "libuacan_cold_spring", "school",
]
const STEPS: Array[String] = ["step1", "step2", "step3", "step4"]
const SETTLE_FRAMES: int = 8
const XZ_TOLERANCE: float = 0.05
const Y_TOLERANCE: float = 0.60
const ROTATION_TOLERANCE: float = 0.05

var _failures: int = 0
var _save_path: String = ""
var _expected_position: Vector3 = Vector3.ZERO
var _expected_rotation: float = 0.0
var _gs = null
var _world: Node3D = null
var _frames: int = 0
var _checked_world: bool = false


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_gs = root.get_node_or_null("GameState")
	var save_system: Node = root.get_node_or_null("SaveSystem")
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

	var numbers: Array[String] = []
	for arg: String in args:
		if not arg.begins_with("--"):
			numbers.append(arg)
	if numbers.size() < 4:
		_fail("the probe needs the expected player transform")
		_finish()
		return
	_expected_position = Vector3(float(numbers[0]), float(numbers[1]), float(numbers[2]))
	_expected_rotation = float(numbers[3])

	_save_path = str(save_system.get("save_path"))
	if not bool(_gs.load_progress()):
		_fail("the restarted process could not read the persisted save")
		_finish()
		return

	_check_records()
	_spawn_world()


func _process(_delta: float) -> bool:
	if _world == null or _checked_world:
		return false
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return false
	_checked_world = true
	_check_world()
	_finish()
	return false


# --- checks ------------------------------------------------------------------

## Everything that lives purely in the persisted save.
func _check_records() -> void:
	var missing: Array[String] = []
	for location_id: String in LOCATIONS:
		for step: String in STEPS:
			if not bool(_gs.word_trail_step_completed(location_id, step)):
				missing.append("%s/%s" % [location_id, step])
	_check(missing.is_empty(),
		"every activity record survived the restart%s" % (
			"" if missing.is_empty() else " (missing %s)" % str(missing)))
	for location_id: String in LOCATIONS:
		_check(bool(_gs.is_mission_completed(location_id)),
			"%s still counts as completed" % location_id)
		_check(bool(_gs.is_location_unlocked(location_id)), "%s is still unlocked" % location_id)
		_check(int(_gs.best_correct(location_id)) == 19,
			"%s kept its best score (%d)" % [location_id, int(_gs.best_correct(location_id))])
	_check(bool(_gs.word_trail_completed("road")), "Road PLAY is still complete")
	_check(str(_gs.player_name) == "Progression", "the player name survived the restart")
	_check(str(_gs.character_id) == "girl", "the selected character survived the restart")
	var saved: Dictionary = _gs.saved_player_position("village_world")
	_check(saved.size() == 2, "the resume point is still in the save")
	if saved.size() == 2:
		var position: Vector3 = saved.get("position", Vector3.ZERO)
		_check(position.is_equal_approx(_expected_position),
			"the resume point is unchanged (%.2f, %.2f, %.2f)" % [position.x, position.y, position.z])


## The barrier itself, in a world built from the restored progression.
func _check_world() -> void:
	var root_node: Node3D = _world.get_node_or_null("RoadBlock") as Node3D
	if root_node == null:
		_fail("the restarted world carries no RoadBlock node")
		return
	_check(not root_node.visible, "the cleared Road barrier is not visible after the restart")
	var shapes: Array[Node] = root_node.find_children("*", "CollisionShape3D", true, false)
	_check(not shapes.is_empty(), "the barrier still owns its colliders (got %d)" % shapes.size())
	var solid: int = 0
	for node: Node in shapes:
		var shape: CollisionShape3D = node as CollisionShape3D
		if shape != null and not shape.disabled:
			solid += 1
	_check(solid == 0, "every cleared barrier collider is disabled (%d still solid)" % solid)

	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player == null:
		_fail("the restarted world built no Player")
		return
	_check(
		absf(player.global_position.x - _expected_position.x) <= XZ_TOLERANCE
		and absf(player.global_position.z - _expected_position.z) <= XZ_TOLERANCE
		and absf(player.global_position.y - _expected_position.y) <= Y_TOLERANCE,
		"the avatar resumes at the saved position"
	)
	_check(
		absf(angle_difference(player.global_rotation.y, _expected_rotation)) <= ROTATION_TOLERANCE,
		"the avatar resumes the saved facing direction"
	)


# --- helpers -----------------------------------------------------------------

func _spawn_world() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("VillageWorld.tscn did not load")
		_finish()
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		_fail("VillageWorld.tscn did not instantiate as Node3D")
		_finish()
		return
	root.add_child(_world)


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS")
		quit(0)
		return
	print("PROBE RESULT: FAIL - %d error(s)" % _failures)
	quit(1)
