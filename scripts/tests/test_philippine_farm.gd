extends Node
## TEST-ONLY. Guards the Philippine diversified farm redesign of the Farm location.
##
## WHAT THIS PROVES
##   * The five agricultural zones and their ground/fence layers exist under the
##     Farm root, and each carries real crop/property geometry.
##   * The old generic flower plantation is gone: no flower-group rows remain as
##     direct Farm children and no imported wooden-fence panels survive (the
##     perimeter is now procedural bamboo).
##   * The bamboo fence blocks the player on its solid runs and leaves the east
##     gate (on the marker path) open, so the road approach still enters.
##   * Orchard and traditional trees carry trunk colliders on the Farm body, and
##     none stands inside the marker's camera corridor or the interaction ring.
##   * The Farm signpost still activates: the learner can stand at the unchanged
##     marker anchor and bring up the Farm stop.
##
## WHAT THIS DOES NOT PROVE
##   A screenshot. Zone readability, crop silhouettes and fruit placement are
##   reviewed through capture_location.gd farm detail views.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/tests/test_philippine_farm_harness.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const ZONES: Array[String] = [
	"GroundAndPaths", "PerimeterFence", "VegetableGarden",
	"RootCropPlantation", "FruitOrchard", "TraditionalFarm", "FarmInfrastructure",
]
const ZONE_MIN_MESHES: Dictionary = {
	"GroundAndPaths": 12,
	"PerimeterFence": 120,
	"VegetableGarden": 150,
	"RootCropPlantation": 40,
	"FruitOrchard": 60,
	"TraditionalFarm": 80,
	"FarmInfrastructure": 40,
}
const CAMERA_CLEARANCE_RADIUS: float = 4.5
const CAMERA_DEFAULT_OFFSET_Z: float = 6.6

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _world: VillageWorld = null
var _player: Player3D = null
var _space: PhysicsDirectSpaceState3D = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_philippine_farm")
	print("== Philippine farm: zones, bamboo fence, orchard colliders, marker ==")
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
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "the production Player exists")

	_test_zones()
	_test_no_flower_plantation()
	_test_fence()
	_test_tree_colliders()
	await _test_wildlife()
	_test_crop_metadata()
	await _test_marker_still_activates()
	_finish()


func _test_zones() -> void:
	print("")
	print("-- agricultural zones --")
	var farm: Node3D = _world.get_node_or_null("Farm") as Node3D
	_check(farm != null, "Farm root exists")
	if farm == null:
		return
	for zone_name: String in ZONES:
		var zone: Node3D = farm.get_node_or_null(zone_name) as Node3D
		_check(zone != null, "zone %s exists" % zone_name)
		if zone == null:
			continue
		var meshes: int = zone.find_children("*", "MeshInstance3D", true, false).size()
		# Safety-filtered MultiMesh groups (fence pickets, stems, bed boxes) carry real
		# geometry as instances, not MeshInstance3D nodes; count what they carry.
		for mmi_node: Node in zone.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi: MultiMeshInstance3D = mmi_node as MultiMeshInstance3D
			if mmi != null and mmi.multimesh != null:
				meshes += mmi.multimesh.instance_count
		var minimum: int = int(ZONE_MIN_MESHES.get(zone_name, 0))
		_check(meshes >= minimum,
			"%s carries %d mesh(es), expected at least %d" % [zone_name, meshes, minimum])
		print("  %-22s %d meshes" % [zone_name, meshes])


func _test_no_flower_plantation() -> void:
	print("")
	print("-- old flower plantation gone --")
	var farm: Node3D = _world.get_node_or_null("Farm") as Node3D
	if farm == null:
		_check(false, "Farm root exists for the plantation check")
		return
	var flower_rows: int = 0
	var fence_panels: int = 0
	for child: Node in farm.get_children():
		var node3d: Node3D = child as Node3D
		if node3d != null and node3d.scene_file_path.get_file() == "Flower_4_Group.gltf":
			flower_rows += 1
	for mesh_node: Node in farm.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = mesh_node as MeshInstance3D
		if mi != null and mi.mesh != null \
				and mi.mesh.resource_path.get_file().begins_with("Prop_WoodenFence"):
			fence_panels += 1
	_check(flower_rows == 0,
		"no flower-group crop rows remain as Farm children (%d)" % flower_rows)
	_check(fence_panels == 0,
		"no imported wooden fence panels remain under the Farm (%d)" % fence_panels)


func _test_fence() -> void:
	print("")
	print("-- bamboo perimeter fence --")
	# The gate sits on the marker row in the east run (x = -6.5): the ray crosses
	# the fence line at the marker's own z and must pass. A second ray onto the
	# north run must be stopped by its collider.
	_expect_blocked("east gate opening",
		Vector3(-4.5, 0.55, -72.4), Vector3(-9.0, 0.55, -72.4), false)
	_expect_blocked("north fence run",
		Vector3(-20.0, 0.55, -91.5), Vector3(-20.0, 0.55, -86.5), true)
	_expect_blocked("west fence run",
		Vector3(-40.5, 0.55, -80.0), Vector3(-35.5, 0.55, -80.0), true)
	_expect_blocked("south fence run",
		Vector3(-20.0, 0.55, -55.0), Vector3(-20.0, 0.55, -60.0), true)


func _test_tree_colliders() -> void:
	print("")
	print("-- orchard/traditional trunk colliders --")
	var body: StaticBody3D = _world.get_node_or_null("Farm/FarmBody") as StaticBody3D
	_check(body != null, "FarmBody exists")
	if body == null:
		return
	_check(body.get_child_count() >= 24,
		"FarmBody carries fence, trunk, shelter, cart and drum colliders (%d shapes)"
		% body.get_child_count())
	# A mango trunk (orchard, centre + (4.8, -10.2)) stops a downward ray.
	_expect_blocked("mango trunk",
		Vector3(-8.2, 2.5, -86.2), Vector3(-8.2, 0.1, -86.2), true)
	# A coconut trunk (north row) stops a horizontal ray at chest height.
	_expect_blocked("coconut trunk",
		Vector3(-36.0, 1.10, -85.4), Vector3(-36.0, 1.10, -90.5), true)
	# Nothing solid may stand in the marker's camera corridor or interaction ring.
	var anchor: Vector3 = _world.marker_anchor("farm")
	var corridor_centre: Vector2 = Vector2(anchor.x, anchor.z + CAMERA_DEFAULT_OFFSET_Z)
	var intruders: int = 0
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or not (shape.shape is CapsuleShape3D):
			continue
		var flat: Vector2 = Vector2(shape.global_position.x, shape.global_position.z)
		if flat.distance_to(corridor_centre) < CAMERA_CLEARANCE_RADIUS:
			intruders += 1
		if flat.distance_to(Vector2(anchor.x, anchor.z)) < 1.6:
			intruders += 1
	_check(intruders == 0,
		"no trunk capsule stands in the camera corridor or marker ring (%d)" % intruders)


func _test_wildlife() -> void:
	print("")
	print("-- ambient wildlife --")
	var wildlife: Node = _world.get_node_or_null("FarmWildlife")
	_check(wildlife != null, "FarmWildlife node exists beside the Farm root")
	if wildlife == null:
		return
	var collisions: int = wildlife.find_children("*", "CollisionObject3D", true, false).size()
	_check(collisions == 0,
		"wildlife carries no collision and cannot obstruct the player (%d)" % collisions)
	var meshes: int = wildlife.find_children("*", "MeshInstance3D", true, false).size()
	_check(meshes >= 60, "wildlife builds its menagerie (%d meshes)" % meshes)
	var critters: Array = wildlife.get("_critters") as Array
	_check(critters.size() == 13,
		"13 critters registered (4 butterflies, 4 birds, 3 chickens, 2 ducks), got %d"
		% critters.size())
	# The circling bird must actually travel between frames.
	var flyer: Node3D = null
	for entry: Dictionary in critters:
		if str(entry.get("kind", "")) == "flying_bird":
			flyer = entry.get("root", null) as Node3D
	_check(flyer != null, "a flying bird is registered")
	if flyer != null:
		var before: Vector3 = flyer.global_position
		await _frames(30)
		var travelled: float = before.distance_to(flyer.global_position)
		_check(travelled > 0.05,
			"the orchard bird travels between frames (%.2f m in 30 frames)" % travelled)


func _test_crop_metadata() -> void:
	print("")
	print("-- crop metadata --")
	var ids: Array[String] = [
		"eggplant", "tomato", "chili", "okra", "pechay", "bitter_gourd",
		"string_beans", "squash", "sweet_potato", "cassava", "gabi", "corn",
		"pineapple", "banana", "coconut", "mango", "papaya", "calamansi",
		"rambutan", "lanzones", "jackfruit",
	]
	for crop_id: String in ids:
		var info: Dictionary = PhilippineFarm.crop_info(crop_id)
		_check(
			str(info.get("filipino", "")) != "" and str(info.get("english", "")) != ""
			and str(info.get("category", "")) != "" and str(info.get("edible", "")) != "",
			"%s carries Filipino/English/category/edible metadata" % crop_id)
	_check(str(PhilippineFarm.crop_info("eggplant").get("filipino", "")) == "talong",
		"eggplant's Filipino name is talong")
	_check(str(PhilippineFarm.crop_info("cassava").get("filipino", "")) == "balinghoy",
		"cassava uses the Caraga name balinghoy")
	_check(str(PhilippineFarm.crop_info("jackfruit").get("english", "")) == "Jackfruit",
		"jackfruit's English name is recorded")
	var farm: Node3D = _world.get_node_or_null("Farm") as Node3D
	if farm == null:
		_check(false, "Farm root exists for the tag walk")
		return
	var seen: Dictionary = {}
	var tagged: int = _count_tagged(farm, seen)
	_check(tagged >= 100,
		"crop pivots are tagged across the zones (%d tagged nodes)" % tagged)
	var missing: Array[String] = []
	for crop_id: String in ids:
		if not seen.has(crop_id):
			missing.append(crop_id)
	_check(missing.is_empty(),
		"every crop id has at least one tagged instance in the world (missing %s)"
		% str(missing))


func _count_tagged(node: Node, seen: Dictionary) -> int:
	var total: int = 0
	if node.has_meta("crop_id"):
		total += 1
		seen[str(node.get_meta("crop_id"))] = true
	for child: Node in node.get_children():
		total += _count_tagged(child, seen)
	return total


func _test_marker_still_activates() -> void:
	print("")
	print("-- farm marker --")
	var anchor: Vector3 = _world.marker_anchor("farm")
	_check(anchor == Vector3(-11.6, 0.0, -72.4),
		"farm marker anchor unchanged (%s)" % str(anchor))
	if _player == null:
		_check(false, "player exists for the marker check")
		return
	_player.external_direction = Vector2.ZERO
	_player.global_position = anchor + Vector3(0.0, 0.20, 0.0)
	await _frames(10)
	_check(_world.active_marker_id() == "farm",
		"standing at the farm signpost activates the Farm stop (active='%s')"
		% _world.active_marker_id())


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
	for _frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	print("  FAIL  %s" % message)


func _finish() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
		_world = null
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("test_philippine_farm: %d check(s), %d failure(s)." % [_checks, _failures])
	get_tree().quit(0 if _failures == 0 else 1)
