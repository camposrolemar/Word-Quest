extends SceneTree
## Reports the as-built Sari-Sari Store's entrance geometry, so the threshold-course correction is
## checked against numbers rather than against a clean log or a hopeful look at a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_store.gd
##
## The Store is the one site in the village whose front faces **west** rather than south: the road
## runs along x = 0, the learner walks east to the shop, and the doorway is in the west wall. That is
## why `entrance_check.gd` grows an `entrance_axis` -- it measures a wall in its own tangent/normal
## frame, and this driver only says that the wall's normal is x, not z.
##
## What is expected of this building, and where the numbers come from:
##
##   * the front wall is the west one, 3 x 2 m cells across the building's 6 m depth, with the door in
##     the middle cell (`is_front = absf(offset_z) < 0.01` over `[-deep/2 + 1, 0, +deep/2 - 1]`), so
##     3 cells and exactly 1 doorway, cell 2;
##   * the east wall keeps its 3 `wall_straight` tiles, and the north and south walls their 2 each, as
##     the controls that catch a correction which removed too much;
##   * the plinth ring's **west** band is what the learner steps over to get in, so the gap has to be
##     cut there and not -- as it was -- in the south band, which is solid wall;
##   * `ShopSignBacking` is the board on the west wall above the door, so its bottom edge is measured
##     against the head of the opening it labels.
##
## The door's own fittings -- the frame, the leaf and the sign's face -- are reported separately and
## deliberately **not** checked: the frame and leaf are placed from `west_face`, which is an x
## coordinate used in the z slot, so they stand ~64 m away beside the Home. Correcting that is a
## separate change; this tool reports exactly where they are so the number is on the record.
##
## Exit code is 0 only when every check passes; each failure is named and counted.

const ENTRANCE_CHECK: GDScript = preload("res://scripts/tools/entrance_check.gd")
const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

## The fittings listed in the report section, matched as lowercase substrings of the node's name.
## Wide on purpose: `BuildingKit.place_centred()` names a placed node after its model, not after the
## key it was asked for, so searching for `"door_frame"` finds nothing while `"door"` finds every door
## piece in the village -- which is also the comparison that shows where the Store's two went.
const FITTINGS: Array[String] = ["door", "shopsign"]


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
		"location_id": "sari_sari_store",
		"node_name": "Store",
		"expected_cells": 3,
		"expected_north": 3,
		"expected_sides": 2,
		"sign_node_name": "ShopSignBacking",
		"entrance_axis": "x",
		"door_cells": [1],
	})
	var failed: int = probe.call("run", world)
	_report_fittings(world, probe)
	print("")
	print("STORE RESULT: %s (%d checks, %d failed)" % [
		"PASS" if failed == 0 else "FAIL", probe.get("checks"), failed,
	])
	quit(0 if failed == 0 else 1)


## Where the shop's own furniture actually stands, in world space, against the wall it belongs on.
##
## Searched world-wide by substring rather than under `Store`, because the point of this section is
## that two of these pieces are not under `Store` at all: they are placed from `west_face`, which is
## an **x** coordinate used in the **z** slot, so they stand wherever z = 10.586 happens to be.
func _report_fittings(world: Node, probe: RefCounted) -> void:
	print("")
	print("=== Store entrance fittings (reported, not checked) ===")
	var anchor: Vector3 = world.call("marker_anchor", "sari_sari_store") as Vector3
	print("  marker anchor: (%.2f, %.2f, %.2f); the west wall plane is x = 10.89" % [
		anchor.x, anchor.y, anchor.z,
	])
	for wanted: String in FITTINGS:
		var found: Array[Node] = []
		_gather(world, wanted, found)
		if found.is_empty():
			print("  %-16s (no node in the world)" % wanted)
			continue
		for node: Node in found:
			var node3d: Node3D = node as Node3D
			var box: AABB = probe.call("bounds_of", node) as AABB
			var where: String = String(world.get_path_to(node))
			if box.size == Vector3.ZERO:
				print("  %-16s %s  (no mesh: a label, so it has no bounds)" % [wanted, where])
				continue
			print("  %-16s %-38s x %8.3f..%8.3f  y %6.3f..%6.3f  z %9.3f..%9.3f  %.1f m from the marker" % [
				wanted, where, box.position.x, box.end.x, box.position.y, box.end.y,
				box.position.z, box.end.z, (box.get_center() - anchor).length(),
			])
			if node3d == null:
				continue


func _gather(root: Node, needle: String, out: Array[Node]) -> void:
	if String(root.name).to_lower().contains(needle):
		out.append(root)
	for child: Node in root.get_children():
		_gather(child, needle, out)
