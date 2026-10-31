extends SceneTree
## Reports the as-built Gymnasium's entrance geometry, so the duplicated-front-wall correction is
## checked against numbers rather than against a clean log or a hopeful look at a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_gymnasium.gd
##
## It loads the real production scene, waits for it to build itself, and hands the Gymnasium to
## `entrance_check.gd` -- the shared measurement that `verify_school.gd` uses for the identical defect
## on the School's front wall. That file is where the four things being measured, and why each of
## them is the right measurement, are written down.
##
## What is expected of this building, and where the numbers come from:
##
##   * the front wall is the south one, 8 x 2 m cells, the middle two of them doorways
##     (`is_door = (i == 3 or i == 4)` in the loop) -- so 8 cells and exactly 2 doorways;
##   * the north wall keeps its 8 `wall_straight` tiles and the two side walls their 6
##     `wall_window` tiles each, as the controls that catch a correction which removed too much;
##   * the plinth ring's south band is what the learner steps over to get in, and its gap is
##     measured against both doorways rather than trusted;
##   * `GymSignBacking` is the board on the front wall, so its bottom edge is measured against the
##     head of the doorways it labels.
##
## Exit code is 0 only when every check passes; each failure is named and counted.

const ENTRANCE_CHECK: GDScript = preload("res://scripts/tools/entrance_check.gd")
const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	# A node added here has no tree yet, so the SceneTree's own signal is what has to drive the
	# frames the world needs to build itself.
	var frames: int = 0
	while frames < 12:
		await process_frame
		frames += 1
	var probe: RefCounted = ENTRANCE_CHECK.new({
		"location_id": "gymnasium",
		"node_name": "Gymnasium",
		"expected_cells": 8,
		"expected_north": 8,
		"expected_sides": 6,
		"sign_node_name": "GymSignBacking",
	})
	var failed: int = probe.call("run", world)
	print("")
	print("GYMNASIUM RESULT: %s (%d checks, %d failed)" % [
		"PASS" if failed == 0 else "FAIL", probe.get("checks"), failed,
	])
	quit(0 if failed == 0 else 1)
