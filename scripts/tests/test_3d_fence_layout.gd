extends Node
## TEST-ONLY. Guards the village fence layout against a regression back to the old rings.
##
## WHAT THIS PROVES
##   * Every authored fence panel in the production VillageWorld is on its root, grounded and
##     axis-aligned. The old Cottage panels were rotated 90 degrees and the Church, Gymnasium
##     and School panels sat on circles at arbitrary angles.
##   * The four yard fences have the intended panel counts, so a loop cannot silently replace a
##     closed run with a handful of radial decoration again.
##   * Each yard gate is a real opening in the collision body: a ray crosses every gate without
##     a hit, while the same ray hits a fence panel on either side.
##
## WHAT THIS DOES NOT PROVE
##   A screenshot. This test cannot see that a fence is visually clear of a porch, roof or tree;
##   the capture tool and the human review are what show that. It also does not re-measure the
##   imported module bounds; `FENCE_MODULE_LENGTH` and the panel AABB tolerance do that.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_fence_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const FENCE_FILE_PREFIX: String = "Prop_WoodenFence"
const EXPECTED_PANELS: Dictionary = {
	# The Cottage front fence was replaced by the house's own procedural koral fence
	# (FilipinoHouse._perimeter, same posts/rails as its side and rear runs), so the
	# Cottage root carries no imported panels any more; the gate and panel rays below
	# still guard its collision (front rails are collided, gate stays open).
	"Cottage": 0,
	"Store": 4,
	# The churchyard fence and gate were removed with the Church redesign: the parish church
	# stands open to the village behind its forecourt, with no fence and no invisible collision.
	"Church": 0,
	# The Farm's imported wooden-fence run was replaced by a procedural bamboo perimeter
	# fence (PhilippineFarm) in the farm redesign, so the Farm root carries no catalogued
	# fence panels any more. The count stays asserted at zero so an imported panel cannot
	# silently return; the bamboo fence and its gate collision are covered by
	# test_philippine_farm.
	"Farm": 0,
	"Gymnasium": 27,
	# School-owned wooden fences were removed as part of the MAGLAMBING INTEGRATED SCHOOL
	# campus redesign; the school grounds are open and must not have invisible fence collision.
	"School": 0,
}

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _world: VillageWorld = null
var _space: PhysicsDirectSpaceState3D = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_3d_fence_layout")
	print("== 3D fence layout: grounded panels, closed runs and open gates ==")
	await get_tree().process_frame

	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed != null:
		_world = packed.instantiate() as VillageWorld
		_check(_world != null, "the scene root is a VillageWorld")
	if _world == null:
		_finish()
		return
	add_child(_world)
	await _frames(14)
	_space = _world.get_world_3d().direct_space_state

	_test_panels()
	_test_gates()
	_finish()


func _test_panels() -> void:
	print("")
	print("-- authored panels --")
	for root_name: String in EXPECTED_PANELS:
		var root: Node3D = _world.get_node_or_null(root_name) as Node3D
		_check(root != null, "%s root exists" % root_name)
		if root == null:
			continue
		var panels: Array[MeshInstance3D] = _fences(root)
		_check(panels.size() == int(EXPECTED_PANELS[root_name]),
			"%s carries %d panel(s), expected %d" % [
				root_name, panels.size(), int(EXPECTED_PANELS[root_name]),
			])
		var grounded: int = 0
		var aligned: int = 0
		var floored: float = INF
		var roofed: float = -INF
		for panel: MeshInstance3D in panels:
			var box: AABB = panel.global_transform * panel.get_aabb()
			floored = minf(floored, box.position.y)
			roofed = maxf(roofed, box.end.y)
			if box.position.y >= -0.04 and box.position.y <= 0.01:
				grounded += 1
			var yaw: float = wrapf(panel.global_rotation.y, -PI, PI)
			var quarter_turn: float = absf(absf(yaw) - PI * 0.5)
			if absf(yaw) <= 0.01 or quarter_turn <= 0.01 or absf(absf(yaw) - PI) <= 0.01:
				aligned += 1
		_check(grounded == panels.size(),
			"%s: every panel foot sits on the plate (%d/%d, y %.3f..%.3f)" % [
				root_name, grounded, panels.size(), floored, roofed,
			])
		_check(aligned == panels.size(),
			"%s: every panel is on a world axis (%d/%d)" % [
				root_name, aligned, panels.size(),
			])
		if not panels.is_empty():
			print("  %-10s %2d panels, feet y %.3f, tops y %.3f" % [
				root_name, panels.size(), floored, roofed,
			])


func _test_gates() -> void:
	print("")
	print("-- gate openings vs panel collision --")
	# Each pair is (label, crossing ray start, crossing ray end). The gate ray is clear; the
	# panel ray is the same crossing moved onto a solid bay.
	_expect_blocked("cottage panel", Vector3(5.8, 0.45, 11.5), Vector3(5.8, 0.45, 12.5), true)
	_expect_blocked("cottage gate", Vector3(8.0, 0.45, 11.4), Vector3(8.0, 0.45, 12.6), false)
	# Former Church fence lines must be open: the redesign removed the fence and its gate.
	_expect_blocked("church former west line", Vector3(-15.5, 0.45, -27.8), Vector3(-15.5, 0.45, -28.8), false)
	_expect_blocked("church former gate line", Vector3(-10.0, 0.45, -27.8), Vector3(-10.0, 0.45, -28.8), false)
	_expect_blocked("gymnasium panel", Vector3(6.45, 0.45, -84.9), Vector3(6.45, 0.45, -86.1), true)
	_expect_blocked("gymnasium gate", Vector3(11.8, 0.45, -84.9), Vector3(11.8, 0.45, -86.1), false)
	# Former School fence lines must be open (no invisible fence collision after campus redesign).
	# Rays are placed on former fence lines but outside the new building footprints.
	_expect_blocked("school former west line", Vector3(4.8, 0.45, -128.0), Vector3(6.0, 0.45, -128.0), false)
	_expect_blocked("school former gate line", Vector3(4.8, 0.45, -126.2), Vector3(6.0, 0.45, -126.2), false)
	_expect_blocked("school former south line", Vector3(15.0, 0.45, -123.9), Vector3(15.0, 0.45, -125.1), false)


func _fences(root: Node3D) -> Array[MeshInstance3D]:
	var panels: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var panel: MeshInstance3D = node as MeshInstance3D
		if panel == null or panel.mesh == null:
			continue
		if panel.mesh.resource_path.get_file().begins_with(FENCE_FILE_PREFIX):
			panels.append(panel)
	return panels


func _expect_blocked(label: String, from: Vector3, to: Vector3, expected: bool) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	var hit: Dictionary = _space.intersect_ray(query)
	var blocked: bool = not hit.is_empty()
	var collider_name: String = ""
	if blocked:
		var collider: Object = hit.get("collider", null)
		if collider is Node:
			collider_name = String((collider as Node).name)
	_check(blocked == expected, "%s is %s (hit=%s, collider=%s)" % [
		label, "solid" if expected else "open", str(blocked), collider_name,
	])


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	print("  FAIL  %s" % message)


func _finish() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("test_3d_fence_layout: %d check(s), %d failure(s)." % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
