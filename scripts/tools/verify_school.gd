extends SceneTree
## Verifies the production MAGLAMBING INTEGRATED SCHOOL campus structure.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_school.gd
##
## Checks the master-plan invariants: exactly four separate buildings, correct storey split,
## required room counts/signage/doors, and no old School-owned fence panels. This is a structural
## guard, not visual sign-off.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

var _checks: int = 0
var _failures: int = 0

func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	for _i: int in 12:
		await process_frame
	var campus: Node3D = world.get_node_or_null("SchoolCampus") as Node3D
	_check(campus != null, "SchoolCampus exists")
	if campus == null:
		_finish()
		return
	var buildings: Array[Node3D] = []
	for c in campus.get_children():
		if c is Node3D and String(c.name).ends_with("_Building"):
			buildings.append(c as Node3D)
	_check(buildings.size() == 4, "exactly 4 separate buildings (got %d)" % buildings.size())

	var by_name: Dictionary = {}
	for b in buildings:
		by_name[String(b.name)] = b
	for key in ["A_Building", "B_Building", "C_Building", "D_Building"]:
		_check(by_name.has(key), "%s present" % key)

	_check_building(by_name.get("A_Building", null), "A_Building", 2, 6, 12, 4, ["GRADE 1", "GRADE 2", "GRADE 3"])
	_check_building(by_name.get("B_Building", null), "B_Building", 1, 4, 8, 4, ["CLASSROOM 1", "CLASSROOM 2", "CLASSROOM 3", "CLASSROOM 4"])
	_check_building(by_name.get("C_Building", null), "C_Building", 1, 4, 8, 4, ["LIBRARY", "COMPUTER LAB", "SCIENCE ROOM", "READING ROOM"])
	_check_building(by_name.get("D_Building", null), "D_Building", 1, 5, 10, 5, ["PRINCIPAL", "FACULTY ROOM", "CLINIC", "GUIDANCE / RECORDS", "CANTEEN"])

	# Both end stair bays must be complete two-flight switchbacks.
	for pfx: String in ["Stair", "Stair2"]:
		var steps: int = 0
		var ramps: int = 0
		var landings: int = 0
		for n in _all(campus):
			var nn := String(n.name)
			if nn.begins_with(pfx + "_F1_Step_") or nn.begins_with(pfx + "_F2_Step_"):
				steps += 1
			if nn == pfx + "_F1_Ramp" or nn == pfx + "_F2_Ramp":
				ramps += 1
			if nn == pfx + "_MidLanding" or nn == pfx + "_TopLanding":
				landings += 1
		_check(steps == 24, "%s has 24 visible treads (got %d)" % [pfx, steps])
		_check(ramps == 2, "%s has 2 walkable ramps (got %d)" % [pfx, ramps])
		_check(landings == 2, "%s has mid + top landings (got %d)" % [pfx, landings])

	var school: Node3D = world.get_node_or_null("School") as Node3D
	var school_fences: int = 0
	if school != null:
		for n in _all(school):
			if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
				if String((n as MeshInstance3D).mesh.resource_path).get_file().begins_with("Prop_WoodenFence"):
					school_fences += 1
	_check(school_fences == 0, "School node has 0 wooden fence panels (got %d)" % school_fences)

	_finish()

func _check_building(node: Variant, label: String, floors: int, boards: int, doors: int, min_signs: int, required_labels: Array) -> void:
	if not (node is Node3D):
		_check(false, "%s is a Node3D" % label)
		return
	var b: Node3D = node as Node3D
	var found_boards := 0
	var found_doors := 0
	var found_slabs := 0
	var labels: Array[String] = []
	for n in _all(b):
		var nn := String(n.name)
		if nn.contains("_Board"):
			found_boards += 1
		if nn.contains("_Door_") and n is MeshInstance3D:
			found_doors += 1
		if nn.contains("UpperSlab") and n is MeshInstance3D:
			found_slabs += 1
		if n is Label3D:
			labels.append(String((n as Label3D).text))
	var got_floors := 2 if found_slabs > 0 else 1
	_check(got_floors == floors, "%s has %d floor(s) (got %d)" % [label, floors, got_floors])
	_check(found_boards == boards, "%s has %d boards (got %d)" % [label, boards, found_boards])
	_check(found_doors == doors, "%s has %d doors (got %d)" % [label, doors, found_doors])
	_check(labels.size() >= min_signs, "%s has >=%d signs (got %d)" % [label, min_signs, labels.size()])
	for req in required_labels:
		var ok := false
		for l in labels:
			if req in l:
				ok = true
				break
		_check(ok, "%s has sign containing '%s'" % [label, req])

func _all(n: Node) -> Array:
	var out := [n]
	for c in n.get_children():
		out.append_array(_all(c))
	return out

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
	else:
		_failures += 1
		print("  FAIL  %s" % message)

func _finish() -> void:
	print("")
	print("SCHOOL RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures,
	])
	quit(0 if _failures == 0 else 1)
