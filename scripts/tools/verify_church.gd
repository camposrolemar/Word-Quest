extends SceneTree
## Verifies the as-built Church is the new Filipino provincial parish church, and nothing of the
## old box church or its fenced yard survives.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_church.gd
##
## This replaces the old roof/gable report: that report measured the 8 x 8 Medieval-Village box's
## `roof_6x8` underside and gable infill, both of which no longer exist. What is checked now is the
## building that is actually in the scene -- façade, portal, nave, roof, bell tower, interior,
## open churchyard -- measured from the built meshes and colliders rather than from the constants
## that built them, so a part placed in the wrong place fails even when its constant is right.
##
## Exits non-zero when any check fails.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

## The specification's own numbers, independent of `ParishChurch`'s constants.
const SITE: Vector3 = Vector3(-11.0, 0.0, -34.0)
const NAVE_WIDTH: float = 8.0
const NAVE_DEPTH: float = 10.0
const FACADE_WIDTH: float = 8.6
const FACADE_FRONT_Z: float = 4.0
const FACADE_HEIGHT: float = 6.5
const WALL_HEIGHT: float = 5.10
const DOOR_WIDTH: float = 2.6
const DOOR_SPRING_Y: float = 2.70
const DOOR_CROWN_Y: float = 4.00
const ROOF_RIDGE_TOP: float = 8.71
## The gable closes the roof at its underside, 0.16 m below the tile ridge.
const ROOF_UNDERSIDE_RIDGE: float = 8.55
const CROSS_TOP: float = 9.90
const FORECOURT_DEPTH: float = 5.40
const WALKWAY_MAX_X: float = -4.20
const ROAD_EDGE_X: float = -3.50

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
	var frames: int = 0
	while frames < 14:
		await process_frame
		frames += 1
	_verify(world)
	_finish()


func _verify(world: Node) -> void:
	print("")
	print("=== Church: as-built ===")
	var church: Node = world.get_node_or_null("Church")
	_check(church != null, "the Church node exists")
	if church == null:
		return
	_check(church.global_position.is_equal_approx(SITE),
		"the Church stands at its recorded site %s (got %s)" % [SITE, church.global_position])
	var body: StaticBody3D = church.get_node_or_null("ChurchBody") as StaticBody3D
	_check(body != null, "ChurchBody exists")
	_check_legacy_removed(church)
	_check_facade(church)
	_check_nave(church)
	_check_roof(church)
	_check_front_gable(church)
	_check_grounds(church)
	_check_collision(church, body)
	_check_marker(world)
	_check_road_clearance(church)


## The old building's parts and its whole fence / gate must be gone, not merely hidden.
func _check_legacy_removed(church: Node) -> void:
	var names: Array[String] = []
	_gather_names(church, names)
	var fence: int = 0
	var legacy_walls: int = 0
	var legacy_floor: int = 0
	var legacy_roof: int = 0
	var legacy_belfry: int = 0
	var legacy_gable: int = 0
	var legacy_corner: int = 0
	var legacy_tower: int = 0
	for name: String in names:
		if name.begins_with("Prop_WoodenFence"):
			fence += 1
		if name.begins_with("Wall_"):
			legacy_walls += 1
		if name.begins_with("floor_wood_light"):
			legacy_floor += 1
		if name.begins_with("roof_6x8"):
			legacy_roof += 1
		if name.begins_with("BelfryShaft") or name == "BelfryCross":
			legacy_belfry += 1
		if name.begins_with("ChurchGable"):
			legacy_gable += 1
		if name.begins_with("corner_brick"):
			legacy_corner += 1
		if name == "BellTower" or name.begins_with("Tower") or name.begins_with("Steeple"):
			legacy_tower += 1
	_check(fence == 0, "no churchyard fence panels remain (%d)" % fence)
	_check(legacy_walls == 0, "no kit wall meshes remain (%d)" % legacy_walls)
	_check(legacy_floor == 0, "no kit floor tiles remain (%d)" % legacy_floor)
	_check(legacy_roof == 0, "no roof_6x8 mesh remains (%d)" % legacy_roof)
	_check(legacy_belfry == 0, "no old belfry parts remain (%d)" % legacy_belfry)
	_check(legacy_gable == 0, "no old gable infill remains (%d)" % legacy_gable)
	_check(legacy_corner == 0, "no corner-brick trims remain (%d)" % legacy_corner)
	_check(legacy_tower == 0, "no bell tower or steeple remains (%d)" % legacy_tower)
	_check(church.get_node_or_null("Forecourt") != null, "the forecourt is built")
	_check(church.get_node_or_null("Walkway") != null, "the street walkway is built")
	_check(church.get_node_or_null("Landscaping") != null, "ornamental planting is built")


func _check_facade(church: Node) -> void:
	var west: AABB = _bounds(church.get_node_or_null("FacadeWest"))
	var east: AABB = _bounds(church.get_node_or_null("FacadeEast"))
	_check(west.size != Vector3.ZERO and east.size != Vector3.ZERO,
		"both façade side panels exist")
	if west.size == Vector3.ZERO or east.size == Vector3.ZERO:
		return
	var width: float = east.end.x - west.position.x
	_check(absf(width - FACADE_WIDTH) < 0.001,
		"façade is %.3f m wide (want %.1f)" % [width, FACADE_WIDTH])
	_check(absf(west.end.x - (SITE.x - DOOR_WIDTH * 0.5)) < 0.001
			and absf(east.position.x - (SITE.x + DOOR_WIDTH * 0.5)) < 0.001,
		"the portal is %.1f m clear and centred on the church axis (%.3f .. %.3f)" % [
			DOOR_WIDTH, west.end.x, east.position.x,
		])
	_check(absf((west.end.x + east.position.x) * 0.5 - SITE.x) < 0.001,
		"the portal is symmetrical about x = %.2f" % SITE.x)
	_check(absf(west.end.y - (FACADE_HEIGHT + 0.0)) < 0.001 or west.end.y >= FACADE_HEIGHT,
		"the façade rises to %.2f m" % west.end.y)
	_check(absf(west.end.z - (SITE.z + FACADE_FRONT_Z)) < 0.001,
		"the façade's front plane is at z = %.2f" % (SITE.z + FACADE_FRONT_Z))
	var head: AABB = _bounds(church.get_node_or_null("FacadeHead"))
	_check(head.size != Vector3.ZERO and absf(head.position.y - DOOR_CROWN_Y) < 0.001,
		"wall above the portal starts at the arch crown (y %.3f)" % head.position.y)
	var arch: AABB = _bounds(_descendant(church, "DoorArch"))
	_check(arch.size != Vector3.ZERO
			and arch.position.y <= DOOR_SPRING_Y + 0.001
			and arch.end.y >= DOOR_CROWN_Y + 0.40,
		"the stone arch spans y %.2f .. %.2f" % [arch.position.y, arch.end.y])
	var leaf_west: Node3D = church.get_node_or_null("DoorLeafWest") as Node3D
	var leaf_east: Node3D = church.get_node_or_null("DoorLeafEast") as Node3D
	_check(leaf_west != null and leaf_east != null, "both door leaves exist")
	if leaf_west != null and leaf_east != null:
		_check(absf(leaf_west.rotation.y) > 0.5 and absf(leaf_east.rotation.y) > 0.5,
			"both leaves stand open (%.2f / %.2f rad)" % [leaf_west.rotation.y, leaf_east.rotation.y])
		var leaf_box: AABB = _bounds(leaf_west)
		_check(absf(leaf_box.size.y - 2.60) < 0.02,
			"the door leaf is %.2f m tall" % leaf_box.size.y)
	var gable: AABB = _bounds(church.get_node_or_null("FrontGable"))
	_check(gable.size != Vector3.ZERO, "a triangular front gable is built")
	if gable.size != Vector3.ZERO:
		_check(gable.end.y >= 8.50, "the front gable reaches the roof ridge (top %.2f m)" % gable.end.y)
	_check(church.get_node_or_null("ChurchSignFace") != null
			and church.get_node_or_null("ChurchSignLabel") != null,
		"the CHURCH sign is mounted on the façade")
	var sign: AABB = _bounds(church.get_node_or_null("ChurchSignFace"))
	_check(sign.position.y > DOOR_CROWN_Y and sign.end.y < 5.60,
		"the sign sits above the arch and below the cornice (y %.2f .. %.2f)" % [
			sign.position.y, sign.end.y,
		])
	var facade_windows: int = 0
	for name: String in _names(church):
		if name.begins_with("FacadeWindow"):
			facade_windows += 1
	_check(facade_windows == 2, "two arched windows flank the portal (%d)" % facade_windows)


func _check_nave(church: Node) -> void:
	var west: AABB = _bounds(church.get_node_or_null("NaveWallWest"))
	var east: AABB = _bounds(church.get_node_or_null("NaveWallEast"))
	var rear: AABB = _bounds(church.get_node_or_null("NaveWallRear"))
	_check(west.size != Vector3.ZERO and east.size != Vector3.ZERO and rear.size != Vector3.ZERO,
		"both side walls and the rear wall exist")
	if west.size == Vector3.ZERO or east.size == Vector3.ZERO or rear.size == Vector3.ZERO:
		return
	_check(absf((east.end.x - west.position.x) - NAVE_WIDTH) < 0.001,
		"nave is %.3f m wide (want %.1f)" % [east.end.x - west.position.x, NAVE_WIDTH])
	_check(absf((SITE.z + FACADE_FRONT_Z - rear.position.z) - NAVE_DEPTH) < 0.001,
		"the building is %.3f m deep from the façade to the rear wall (want %.1f)" % [
			SITE.z + FACADE_FRONT_Z - rear.position.z, NAVE_DEPTH,
		])
	_check(absf(east.end.y - WALL_HEIGHT) < 0.001, "the nave walls are %.2f m tall" % east.end.y)
	var gable: AABB = _bounds(church.get_node_or_null("RearGable"))
	_check(gable.size != Vector3.ZERO and absf(gable.end.y - ROOF_UNDERSIDE_RIDGE) < 0.02,
		"the rear gable closes the roof at %.2f m" % gable.end.y)
	var bays: int = 0
	for name: String in _names(church):
		if name.begins_with("NaveWindow"):
			bays += 1
	_check(bays == 6, "three arched windows per side wall (%d)" % bays)
	var framed: int = 0
	for node: Node in _all_nodes(church):
		if String(node.name) == "WindowArch":
			framed += 1
	_check(framed == 9, "every window carries a stone arch frame (%d of 9)" % framed)
	var ceiling: AABB = _bounds(church.get_node_or_null("NaveCeiling"))
	_check(ceiling.size != Vector3.ZERO and ceiling.end.y <= WALL_HEIGHT + 0.001,
		"an interior ceiling is built under the roof (top %.3f m)" % ceiling.end.y)


func _check_roof(church: Node) -> void:
	var a: AABB = _bounds(church.get_node_or_null("RoofPlaneWest"))
	var b: AABB = _bounds(church.get_node_or_null("RoofPlaneEast"))
	_check(a.size != Vector3.ZERO and b.size != Vector3.ZERO, "both roof planes exist")
	if a.size == Vector3.ZERO or b.size == Vector3.ZERO:
		return
	var roof: AABB = a.merge(b)
	_check(absf(roof.end.y - ROOF_RIDGE_TOP) < 0.10,
		"the roof ridge is at %.2f m (want about %.2f)" % [roof.end.y, ROOF_RIDGE_TOP])
	_check(absf((roof.position.x + roof.end.x) * 0.5 - SITE.x) < 0.01,
		"the ridge is on the nave's centreline (x %.2f)" % ((roof.position.x + roof.end.x) * 0.5))
	_check(roof.position.z <= SITE.z + FACADE_FRONT_Z
			and roof.end.z >= SITE.z - NAVE_DEPTH,
		"the roof covers the whole nave (z %.2f .. %.2f)" % [roof.position.z, roof.end.z])
	_check(roof.position.x < SITE.x - NAVE_WIDTH * 0.5
			and roof.end.x > SITE.x + NAVE_WIDTH * 0.5,
		"the roof overhangs both walls (x %.2f .. %.2f)" % [roof.position.x, roof.end.x])
	_check(church.get_node_or_null("RoofRidge") != null, "a ridge cap closes the two planes")


func _check_front_gable(church: Node) -> void:
	var tower: Node = church.get_node_or_null("BellTower")
	_check(tower == null, "no bell tower or steeple is built")
	# No belfry or bell remnants anywhere.
	var belfry: int = 0
	var bells: int = 0
	for name: String in _names(church):
		if name.begins_with("Belfry") or name.begins_with("Steeple"):
			belfry += 1
		if name == "Bell" or name == "BellClapper":
			bells += 1
	_check(belfry == 0, "no belfry or steeple parts remain (%d)" % belfry)
	_check(bells == 0, "no bell is present (%d)" % bells)
	var gable: AABB = _bounds(church.get_node_or_null("FrontGable"))
	_check(gable.size != Vector3.ZERO, "a triangular front gable is built")
	var cross: AABB = _bounds(church.get_node_or_null("FrontCross"))
	_check(cross.size != Vector3.ZERO, "one white cross crowns the gable")
	if cross.size != Vector3.ZERO:
		_check(cross.end.y >= CROSS_TOP - 0.15,
			"the cross stands at the apex (top %.2f m)" % cross.end.y)
		_check(cross.end.y > _bounds(church.get_node_or_null("RoofPlaneEast")).end.y,
			"the cross is the highest point of the church (%.2f m)" % cross.end.y)


func _check_grounds(church: Node) -> void:
	var forecourt: AABB = _bounds(church.get_node_or_null("Forecourt"))
	_check(forecourt.size != Vector3.ZERO
			and absf(forecourt.position.z - (SITE.z + FACADE_FRONT_Z)) < 0.01
			and absf(forecourt.size.z - FORECOURT_DEPTH) < 0.01,
		"the forecourt is %.2f m deep in front of the façade" % forecourt.size.z)
	var walkway: AABB = _bounds(church.get_node_or_null("Walkway"))
	_check(walkway.size != Vector3.ZERO and walkway.end.x <= WALKWAY_MAX_X + 0.01,
		"the walkway stops at the street shoulder (x %.2f)" % walkway.end.x)
	var planting: Node3D = church.get_node_or_null("Landscaping") as Node3D
	_check(planting != null and planting.get_child_count() >= 8,
		"the churchyard carries ornamental planting (%d)" % (
			planting.get_child_count() if planting != null else 0))
	var fence: int = 0
	for name: String in _names(church):
		if name.begins_with("Prop_WoodenFence"):
			fence += 1
	_check(fence == 0, "the churchyard is open: no fence panels (%d)" % fence)


func _check_collision(church: Node, body: StaticBody3D) -> void:
	if body == null:
		_check(false, "ChurchBody exists")
		return
	var shapes: Dictionary = {}
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null:
			continue
		var box: BoxShape3D = shape.shape as BoxShape3D
		if box == null:
			continue
		shapes[String(shape.name)] = box.size
	for wanted: String in [
		"FacadeWest", "FacadeEast", "FacadeHead", "NaveWallWest", "NaveWallEast",
		"NaveWallRear", "AltarTable",
	]:
		_check(shapes.has(wanted), "%s carries collision" % wanted)
	var pews: int = 0
	for key: String in shapes:
		if key.begins_with("Pew"):
			pews += 1
	_check(pews == 8, "eight pew benches carry collision (%d)" % pews)
	var plinth: int = 0
	for key: String in shapes:
		if key.begins_with("ChurchPlinth"):
			plinth += 1
	_check(plinth == 5, "the foundation course is solid in five bands (%d)" % plinth)
	_check(shapes.has("ChurchPlinthSouthWest") and shapes.has("ChurchPlinthSouthEast"),
		"the course is split around the portal")
	_check(not shapes.has("FacadeHead") or float(shapes["FacadeHead"].y) > 2.0,
		"the portal head is not blocked below head height")
	var forbidden: int = 0
	for key: String in shapes:
		if key.begins_with("Bell") or key.begins_with("Roof") or key.begins_with("Window") \
				or key.begins_with("Door") or key.begins_with("Pediment") \
				or key.begins_with("Belfry") or key.begins_with("Tower"):
			forbidden += 1
	_check(forbidden == 0, "no decorative part carries collision (%d)" % forbidden)
	# Every collider must stand on the plate rather than hover or sink.
	var grounded: int = 0
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var box: BoxShape3D = shape.shape as BoxShape3D
		if shape.position.y - box.size.y * 0.5 >= -0.02:
			grounded += 1
	_check(grounded == shapes.size(),
		"every Church collider is grounded (%d of %d)" % [grounded, shapes.size()])


func _check_marker(world: Node) -> void:
	var anchor: Vector3 = world.call("marker_anchor", "church") as Vector3
	_check(anchor.is_equal_approx(Vector3(SITE.x + 2.4, 0.0, SITE.z + 8.6)),
		"the Day 3 marker keeps its anchor %s (got %s)" % [
			Vector3(SITE.x + 2.4, 0.0, SITE.z + 8.6), anchor,
		])
	var marker: Node = world.get_node_or_null("Markers/Marker_church")
	_check(marker != null, "the Church signpost exists")
	if marker == null:
		return
	var ring: MeshInstance3D = marker.get_node_or_null("MarkerRing") as MeshInstance3D
	_check(ring != null and ring.visible, "the yellow interaction ring is present and visible")
	var board: MeshInstance3D = marker.get_node_or_null("MarkerFace") as MeshInstance3D
	var plate: Label3D = marker.get_node_or_null("MarkerPlate") as Label3D
	_check(board != null and plate != null and plate.text.contains("CHURCH"),
		"the signpost still reads CHURCH / Day 3")


## Nothing the Church builds may reach the road, and the whole site must stay off the road.
func _check_road_clearance(church: Node) -> void:
	var reach: float = -INF
	var offenders: Array[String] = []
	for node: Node in _all_nodes(church):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null:
			continue
		var box: AABB = _bounds(mesh)
		if box.end.x > ROAD_EDGE_X - 0.30:
			offenders.append("%s (%.2f)" % [String(mesh.name), box.end.x])
		reach = maxf(reach, box.end.x)
	_check(reach < ROAD_EDGE_X,
		"no church geometry reaches the road (east-most x %.2f, road edge %.2f)%s" % [
			reach, ROAD_EDGE_X, "" if offenders.is_empty() else ": " + ", ".join(offenders),
		])
	print("  church reach : east-most geometry x %.2f" % reach)


# --- Helpers ------------------------------------------------------------------------------
func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	print("  FAIL  %s" % message)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("VERIFY: PASS (%d checks)" % _checks)
		quit(0)
		return
	print("VERIFY: FAIL (%d of %d checks failed)" % [_failures, _checks])
	quit(1)


func _bounds(node: Node) -> AABB:
	if node == null:
		return AABB()
	var union: AABB = AABB()
	var first: bool = true
	for candidate: Node in _all_nodes(node):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		if first:
			union = box
			first = false
		else:
			union = union.merge(box)
	return union


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node == null:
		return out
	out.append(node)
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


## Depth-first lookup, for parts that live under a generated holder node.
func _descendant(root: Node, wanted: String) -> Node:
	if root == null:
		return null
	if String(root.name) == wanted:
		return root
	for child: Node in root.get_children():
		var found: Node = _descendant(child, wanted)
		if found != null:
			return found
	return null


func _names(root: Node) -> Array[String]:
	var out: Array[String] = []
	_gather_names(root, out)
	return out


func _gather_names(root: Node, out: Array[String]) -> void:
	out.append(String(root.name))
	for child: Node in root.get_children():
		_gather_names(child, out)
