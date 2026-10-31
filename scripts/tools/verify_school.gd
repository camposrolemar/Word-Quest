extends SceneTree
## Reports the as-built School's entrance geometry, so its duplicated-front-wall correction is checked
## against numbers rather than against a clean log or a hopeful look at a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_school.gd
##
## The School carried the same defect as the Gymnasium and is measured by the same code:
## `entrance_check.gd` holds the measurements and the reasoning behind each of them, and this file
## only says what *this* building should read.
##
## What is expected of this building, and where the numbers come from:
##
##   * the front wall is the south one at `BUILDING_CENTER + (0, 0, +3)`, 4 x 2 m cells spanning the
##     building's 8 m width, the middle two of them doorways (`is_door = (i == 1 or i == 2)` in the
##     loop) -- so 4 cells and exactly 2 doorways;
##   * the north wall keeps its 4 `wall_window` tiles and the two side walls their 3 each, as the
##     controls that catch a correction which removed too much;
##   * the plinth ring's south band is what the learner steps over to get in (the doors are on the
##     south wall, which is the band `plinth_ring` splits); the gap is measured against both doorways
##     rather than assumed from the pitch of the number passed in;
##   * `SchoolSignBacking` is reported with its position. It is *not* checked against the doorway head:
##     it stands in the playground 4.5 m in front of the wall rather than on it, and the shared code
##     says so instead of comparing a free-standing board to a door it does not cover.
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
		"location_id": "school",
		"node_name": "School",
		"expected_cells": 4,
		"expected_north": 4,
		"expected_sides": 3,
		"sign_node_name": "SchoolSignBacking",
	})
	var failed: int = probe.call("run", world)
	print("")
	print("SCHOOL RESULT: %s (%d checks, %d failed)" % [
		"PASS" if failed == 0 else "FAIL", probe.get("checks"), failed,
	])
	quit(0 if failed == 0 else 1)
