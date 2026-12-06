extends SceneTree
## Fresh-process resume probe for the persistent player position.
##
## Started by `test_player_position.gd` as a *separate Godot process* with the same user data
## directory, so this is a genuine relaunch rather than a reopened scene. It reads the save
## file the previous process wrote, builds the production `VillageWorld`, and checks that the
## avatar is standing where the previous process left it -- and that a cleared, out-of-bounds
## or other-world position still falls back to the default spawn.
##
## Usage (the `--` separates Godot's own arguments from these):
##   Godot --headless --path <project> --script res://scripts/tests/position_restart_probe.gd \
##       -- --test-save-dir=<isolated dir> <expected x> <expected y> <expected z> \
##          <expected rotation_y>
##
## The isolated directory is mandatory: the probe reads whatever save path SaveSystem resolved
## from it and refuses to run without one, so a restart can never load the player's profile.
##
## Prints `PROBE RESULT: PASS` or `PROBE RESULT: FAIL` and exits with the matching code.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const WORLD_SCRIPT: String = "res://scripts/gameplay/village_world.gd"
## Frames to let the world and its physics settle before a stage is judged. The village builds
## synchronously in headless mode, so this is only long enough for gravity to seat the capsule.
const SETTLE_FRAMES: int = 10
const XZ_TOLERANCE: float = 0.05
const Y_TOLERANCE: float = 0.60
const ROTATION_TOLERANCE: float = 0.05
const RESTORED_SPAWN: Vector3 = Vector3(0.0, 0.0, 17.0)

var _failures: int = 0
var _save_path: String = ""
var _world_id: String = ""
var _expected_position: Vector3 = Vector3.ZERO
var _expected_rotation: float = 0.0
var _gs = null
var _world: Node3D = null
var _stage: int = 0
var _frames: int = 0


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

	# The isolated path was already resolved from the command line before this process opened
	# anything; load it exactly as a cold start does.
	_save_path = str(save_system.get("save_path"))
	_world_id = _read_world_id()
	if _world_id.is_empty():
		_fail("VillageWorld declares no world id")
		_finish()
		return
	if not bool(_gs.load_progress()):
		_fail("the restarted process could not read the persisted save")
		_finish()
		return
	if not bool(_gs.has_saved_position):
		_fail("the persisted save carries no player position")
		_finish()
		return
	_spawn_world()


func _process(_delta: float) -> bool:
	if _world == null:
		return false
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return false
	_frames = 0
	match _stage:
		0:
			_check_restart_restore()
		1:
			_check_second_instance_restore()
		2:
			_check_cleared_position_falls_back()
		3:
			_check_out_of_bounds_falls_back()
	return false


# --- stages ------------------------------------------------------------------

## Stage 0: the relaunched process put the avatar back where the last session left it.
func _check_restart_restore() -> void:
	var player: Node3D = _player()
	if player == null:
		_fail("the world built no Player")
		_finish()
		return
	var restored: Vector3 = player.global_position
	_check(
		_near_expected(restored),
		"the restored avatar stands at the saved position (got %.3f, %.3f, %.3f, want %.3f, %.3f, %.3f)"
		% [restored.x, restored.y, restored.z,
			_expected_position.x, _expected_position.y, _expected_position.z]
	)
	_check(
		absf(angle_difference(player.global_rotation.y, _expected_rotation)) <= ROTATION_TOLERANCE,
		"the restored avatar faces the saved direction (got %.3f, want %.3f)"
		% [player.global_rotation.y, _expected_rotation]
	)
	_check(bool(player.is_on_floor()), "the restored avatar is grounded instead of falling")
	_check(
		Vector2(player.velocity.x, player.velocity.z).length() <= 0.25,
		"no leftover velocity flings the restored avatar"
	)
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		_fail("the world built no CameraRig")
	else:
		var distance: float = rig.global_position.distance_to(player.global_position)
		_check(
			distance > 1.0 and distance < 15.0,
			"the camera is framed on the restored avatar (%.2f m away)" % distance
		)

	# Walk somewhere else, write it, then replace the world the way leaving to a menu and
	# coming back through the Adventure Map does.
	var moved: Vector3 = Vector3(-8.25, 0.05, -61.5)
	player.global_position = moved
	player.global_rotation.y = -0.9
	_check(bool(_world.call("_capture_player_position")),
		"the live world wrote the new position through GameState")
	_expected_position = moved
	_expected_rotation = -0.9
	_detach_world()
	_spawn_world()
	_stage = 1


## Stage 1: a *second* VillageWorld instance (Adventure Map re-entry) restores the same spot
## instead of dropping back to the spawn.
func _check_second_instance_restore() -> void:
	var player: Node3D = _player()
	if player == null:
		_fail("the second world built no Player")
		_finish()
		return
	_check(_near_expected(player.global_position),
		"a re-entered VillageWorld restores the position instead of the spawn (got %.3f, %.3f, %.3f, want %.3f, %.3f, %.3f)"
		% [player.global_position.x, player.global_position.y, player.global_position.z,
			_expected_position.x, _expected_position.y, _expected_position.z])
	_detach_world()

	# A save with no resume point at all must use the existing default spawn.
	_gs.clear_player_position()
	_gs.save_progress()
	if not bool(_gs.saved_player_position(_world_id).is_empty()):
		_fail("clearing the position left a resume point behind")
	_spawn_world()
	_stage = 2


## Stage 2: no resume point -> the default spawn, unchanged.
func _check_cleared_position_falls_back() -> void:
	var player: Node3D = _player()
	if player == null:
		_fail("the fallback world built no Player")
		_finish()
		return
	_check(_near_spawn(player.global_position),
		"a save without a position spawns the avatar at the default spawn")
	_detach_world()

	# A stored position outside the village bounds must be refused by the world itself.
	_gs.player_position = Vector3(500.0, 0.0, 500.0)
	_gs.player_world_id = _world_id
	_gs.has_saved_position = true
	_gs.save_progress()
	_spawn_world()
	_stage = 3


## Stage 3: an out-of-bounds stored position -> the default spawn, not a hole in the world.
func _check_out_of_bounds_falls_back() -> void:
	var player: Node3D = _player()
	if player == null:
		_fail("the bounds-check world built no Player")
		_finish()
		return
	_check(_near_spawn(player.global_position),
		"an out-of-bounds saved position falls back to the default spawn")
	_finish()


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


## Removes the world deterministically, so its own `_exit_tree()` capture runs before the next
## stage changes the save. `queue_free()` alone would run it a frame later, after the stage.
func _detach_world() -> void:
	if _world == null:
		return
	var parent: Node = _world.get_parent()
	if parent != null:
		parent.remove_child(_world)
	_world.queue_free()
	_world = null


func _player() -> Node3D:
	if _world == null:
		return null
	return _world.get_node_or_null("Player") as Node3D


func _near_expected(position: Vector3) -> bool:
	return (
		absf(position.x - _expected_position.x) <= XZ_TOLERANCE
		and absf(position.z - _expected_position.z) <= XZ_TOLERANCE
		and absf(position.y - _expected_position.y) <= Y_TOLERANCE
	)


func _near_spawn(position: Vector3) -> bool:
	return (
		absf(position.x - RESTORED_SPAWN.x) <= XZ_TOLERANCE
		and absf(position.z - RESTORED_SPAWN.z) <= XZ_TOLERANCE
		and position.y >= RESTORED_SPAWN.y - 1.0
		and position.y <= RESTORED_SPAWN.y + 2.5
	)


func _read_world_id() -> String:
	var script: Script = load(WORLD_SCRIPT) as Script
	if script == null:
		return ""
	return str((script.get_script_constant_map() as Dictionary).get("WORLD_ID", ""))


func _check(condition: bool, label: String) -> void:
	if condition:
		print("   ok   %s" % label)
		return
	_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("   FAIL %s" % label)


func _finish() -> void:
	_detach_world()
	print("")
	if _failures == 0:
		print("PROBE RESULT: PASS")
		quit(0)
		return
	print("PROBE RESULT: FAIL - %d error(s)" % _failures)
	quit(1)
