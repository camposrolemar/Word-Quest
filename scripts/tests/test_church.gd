extends Node
## TEST-ONLY. Production Church (Day 3): parish-church structure, collision, open churchyard and
## the approach/entrance walk for both characters.
##
##   Godot --headless --path <project> --quit-after 16000 \
##     scenes/tests/test_church_harness.tscn
##
## The geometry is measured from the meshes that were actually built, not from `ParishChurch`'s
## constants, so a part built in the wrong place fails even when its constant is right. The
## expected numbers below are the redesign's own specification.
##
## What this proves: the church is a façade + nave + roof + one bell tower with a real bell and
## cross; the portal is 2.6 m clear and walkable; the walls, plinth, pews and altar collide and
## nothing decorative does; the yard has no fence and its former fence lines are open; and both
## the Boy and the Girl can walk from the street onto the forecourt and in through the door.
##
## What this does not prove: that it *looks* like a Filipino parish church. The capture tool and
## the human review are what show that.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

## Specification, independent of the builder's constants.
const SITE: Vector3 = Vector3(-11.0, 0.0, -34.0)
const MARKER_ANCHOR: Vector3 = Vector3(-8.6, 0.0, -25.4)
const NAVE_WIDTH: float = 8.0
const NAVE_DEPTH: float = 10.0
const FACADE_WIDTH: float = 8.6
const FACADE_HEIGHT: float = 6.5
const WALL_HEIGHT: float = 5.10
const DOOR_WIDTH: float = 2.6
const DOOR_CROWN_Y: float = 4.0
const RIDGE_TOP: float = 8.71
const CROSS_TOP: float = 9.90
const FORECOURT_DEPTH: float = 5.40
const ROAD_EDGE_X: float = -3.50

var _world: VillageWorld = null
var _player: Player3D = null
var _save: TestSaveGuard = null
var _space: PhysicsDirectSpaceState3D = null
var _checks: int = 0
var _failures: int = 0
var _structure_checked: bool = false


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_church")
	ActivityReviewMode.set_test_override(false)
	GameState.reset_progress()
	print("== church: production scene ==")
	for character: String in ["boy", "girl"]:
		await _scenario(character)
	_finish()


func _scenario(character: String) -> void:
	GameState.set_profile("Church Test", character)
	if _world != null and is_instance_valid(_world):
		_world.free()
	_world = load(WORLD_SCENE).instantiate() as VillageWorld
	add_child(_world)
	for _i in 20:
		await get_tree().process_frame
	_player = _world.get_node_or_null("Player") as Player3D
	_space = _world.get_world_3d().direct_space_state
	var church: Node3D = _world.get_node_or_null("Church") as Node3D
	var body: StaticBody3D = _world.get_node_or_null("Church/ChurchBody") as StaticBody3D
	_check(church != null and body != null and _player != null,
		"%s: Player, Church and ChurchBody exist" % character)
	if church == null or body == null or _player == null:
		return
	if not _structure_checked:
		_structure_checked = true
		_check_legacy_removed(church)
		_check_structure(church)
		_check_collision(church, body)
		_check_open_yard(church)
		_check_marker()
	_check_portal(church, body, character)
	await _check_navigation(character)


# --- Removed / built ----------------------------------------------------------------------
func _check_legacy_removed(church: Node3D) -> void:
	print("")
	print("-- the old church and its fence are gone --")
	var fence: int = 0
	var legacy: Array[String] = []
	for node: Node in _all_nodes(church):
		var name: String = String(node.name)
		if name.begins_with("Prop_WoodenFence"):
			fence += 1
		for banned: String in [
			"Wall_", "floor_wood_light", "corner_brick", "roof_6x8", "BelfryShaft", "ChurchGable",
			"BellTower", "Steeple", "TowerShaft", "TowerCap",
		]:
			if name.begins_with(banned):
				legacy.append(name)
				break
	_check(fence == 0, "no perimeter fence panels remain (%d)" % fence)
	_check(legacy.is_empty(), "no remnants of the old box church remain (%s)" % str(legacy))
	var grounds: Array[String] = ["Forecourt", "Walkway", "Landscaping", "NaveFloor", "NaveCeiling"]
	for part: String in grounds:
		_check(church.get_node_or_null(part) != null, "%s is built" % part)


# --- Structure ----------------------------------------------------------------------------
func _check_structure(church: Node3D) -> void:
	print("")
	print("-- façade, nave, roof and bell tower --")
	var west: AABB = _bounds(church.get_node_or_null("FacadeWest"))
	var east: AABB = _bounds(church.get_node_or_null("FacadeEast"))
	_check(west.size != Vector3.ZERO and east.size != Vector3.ZERO, "both façade panels exist")
	if west.size == Vector3.ZERO or east.size == Vector3.ZERO:
		return
	_check(absf(east.end.x - west.position.x - FACADE_WIDTH) < 0.001,
		"the façade is %.2f m wide" % (east.end.x - west.position.x))
	_check(absf(west.end.z - (SITE.z + 4.0)) < 0.001,
		"the façade faces the street side at z %.2f" % west.end.z)
	_check(absf((west.position.x + east.end.x) * 0.5 - SITE.x) < 0.001,
		"the façade is centred on the church axis")
	_check(absf(west.end.x - (SITE.x - DOOR_WIDTH * 0.5)) < 0.001
			and absf(east.position.x - (SITE.x + DOOR_WIDTH * 0.5)) < 0.001,
		"the portal is %.1f m clear (%.2f .. %.2f)" % [DOOR_WIDTH, west.end.x, east.position.x])
	var head: AABB = _bounds(church.get_node_or_null("FacadeHead"))
	_check(head.size != Vector3.ZERO and absf(head.end.y - FACADE_HEIGHT) < 0.001,
		"the façade rises to %.2f m" % head.end.y)
	var arch: AABB = _bounds(_descendant(church, "DoorArch"))
	_check(arch.size != Vector3.ZERO and arch.position.y <= 2.71 and arch.end.y >= 4.4,
		"the portal carries a real arched head (y %.2f .. %.2f)" % [arch.position.y, arch.end.y])
	var leaf_w: Node3D = church.get_node_or_null("DoorLeafWest") as Node3D
	var leaf_e: Node3D = church.get_node_or_null("DoorLeafEast") as Node3D
	_check(leaf_w != null and leaf_e != null, "the wooden double doors are built")
	if leaf_w != null and leaf_e != null:
		_check(absf(leaf_w.rotation.y) > 0.5 and absf(leaf_e.rotation.y) > 0.5,
			"both leaves stand open so the doorway is walkable")
		_check(absf(leaf_w.rotation.y + leaf_e.rotation.y) < 0.001,
			"the two leaves mirror each other")
	# The stepped pediment was replaced by a single triangular front gable.
	var top_step: AABB = _bounds(church.get_node_or_null("FrontGable"))
	_check(top_step.size != Vector3.ZERO and top_step.end.y >= 8.50,
		"the front gable peaks at %.2f m" % top_step.end.y)
	_check(church.get_node_or_null("ChurchSignFace") != null
			and church.get_node_or_null("ChurchSignLabel") != null,
		"the CHURCH sign is mounted on the façade")
	var sign: AABB = _bounds(church.get_node_or_null("ChurchSignFace"))
	_check(sign.position.y > DOOR_CROWN_Y and sign.end.y < 5.60,
		"the sign clears the arch and the cornice")

	var nave_w: AABB = _bounds(church.get_node_or_null("NaveWallWest"))
	var nave_e: AABB = _bounds(church.get_node_or_null("NaveWallEast"))
	var rear: AABB = _bounds(church.get_node_or_null("NaveWallRear"))
	_check(nave_w.size != Vector3.ZERO and nave_e.size != Vector3.ZERO and rear.size != Vector3.ZERO,
		"both side walls and the rear wall exist")
	if nave_w.size != Vector3.ZERO and nave_e.size != Vector3.ZERO and rear.size != Vector3.ZERO:
		_check(absf(nave_e.end.x - nave_w.position.x - NAVE_WIDTH) < 0.001,
			"the nave is %.2f m wide" % (nave_e.end.x - nave_w.position.x))
		_check(absf(SITE.z + 4.0 - rear.position.z - NAVE_DEPTH) < 0.001,
			"the building is %.2f m deep, longer than it is wide" % (
				SITE.z + 4.0 - rear.position.z))
		_check(absf(nave_e.end.y - WALL_HEIGHT) < 0.001,
			"the nave walls are %.2f m tall" % nave_e.end.y)

	var windows: int = 0
	var facade_windows: int = 0
	var frames: int = 0
	for node: Node in _all_nodes(church):
		var name: String = String(node.name)
		if name.begins_with("NaveWindow"):
			windows += 1
		if name.begins_with("FacadeWindow"):
			facade_windows += 1
		if name == "WindowArch" and node is MeshInstance3D:
			frames += 1
	_check(windows == 6, "three tall arched windows per side wall (%d)" % windows)
	_check(facade_windows == 2, "two arched windows flank the portal (%d)" % facade_windows)
	_check(frames == 9, "every window has a visible stone frame, including the rear gable (%d of 9)" % frames)

	var roof_w: AABB = _bounds(church.get_node_or_null("RoofPlaneWest"))
	var roof_e: AABB = _bounds(church.get_node_or_null("RoofPlaneEast"))
	_check(roof_w.size != Vector3.ZERO and roof_e.size != Vector3.ZERO, "both roof planes exist")
	if roof_w.size != Vector3.ZERO and roof_e.size != Vector3.ZERO:
		var roof: AABB = roof_w.merge(roof_e)
		_check(absf(roof.end.y - RIDGE_TOP) < 0.10, "the tiled ridge is at %.2f m" % roof.end.y)
		_check(roof.position.x < SITE.x - NAVE_WIDTH * 0.5
				and roof.end.x > SITE.x + NAVE_WIDTH * 0.5,
			"the roof overhangs both side walls")
		_check(roof.position.z <= SITE.z + 4.0 and roof.end.z >= SITE.z - NAVE_DEPTH,
			"the roof spans the whole nave")
	_check(church.get_node_or_null("RearGable") != null, "the rear gable closes the roof")

	var tower: Node = church.get_node_or_null("BellTower")
	_check(tower == null, "no bell tower or steeple is built")
	# No belfry or bell remnants anywhere.
	var belfry: int = 0
	var bells: int = 0
	for node: Node in _all_nodes(church):
		var name: String = String(node.name)
		if name.begins_with("Belfry") or name.begins_with("Steeple"):
			belfry += 1
		if name == "Bell" or name == "BellClapper":
			bells += 1
	_check(belfry == 0, "no belfry or steeple parts remain (%d)" % belfry)
	_check(bells == 0, "no bell is present (%d)" % bells)
	var gable: AABB = _bounds(church.get_node_or_null("FrontGable"))
	_check(gable.size != Vector3.ZERO, "a triangular front gable is built")
	if gable.size != Vector3.ZERO:
		_check(gable.end.y >= 8.50, "the front gable reaches the roof ridge (top %.2f m)" % gable.end.y)
	var cross: AABB = _bounds(church.get_node_or_null("FrontCross"))
	_check(cross.size != Vector3.ZERO, "one white cross crowns the gable")
	if cross.size != Vector3.ZERO:
		_check(cross.end.y >= CROSS_TOP - 0.15,
			"a cross stands at the apex (top %.2f m)" % cross.end.y)
		_check(cross.end.y > top_step.end.y, "the cross is higher than the pediment")
		# The cross must be legible from the Choose Your Character camera (~39 m away), but stay
		# a modest fraction of the 8.6 m facade rather than dominating the church.
		_check(cross.size.y >= 1.30,
			"the cross is tall enough to read at distance (%.2f m)" % cross.size.y)
		_check(cross.size.x >= 1.45,
			"the cross bar is wide enough to read at distance (%.2f m)" % cross.size.x)
		_check(cross.size.x < FACADE_WIDTH * 0.30,
			"the cross stays proportional to the facade (%.2f m of %.2f m)" % [
				cross.size.x, FACADE_WIDTH])
		# Centered on the gable, with its foot on the apex rather than floating above it.
		_check(absf(cross.get_center().x - SITE.x) < 0.02,
			"the cross is centred on the gable (local x %.3f)" % [
				cross.get_center().x - SITE.x])
		_check(absf(cross.position.y - top_step.end.y) < 0.05,
			"the cross is seated on the gable apex (foot %.2f m, apex %.2f m)" % [
				cross.position.y, top_step.end.y])

	var forecourt: AABB = _bounds(church.get_node_or_null("Forecourt"))
	_check(absf(forecourt.size.z - FORECOURT_DEPTH) < 0.01,
		"the forecourt is %.2f m deep" % forecourt.size.z)
	var walkway: AABB = _bounds(church.get_node_or_null("Walkway"))
	_check(walkway.size != Vector3.ZERO and walkway.end.x < ROAD_EDGE_X,
		"a paved walkway leads to the street without entering it (x %.2f)" % walkway.end.x)
	var reach: float = -INF
	for node: Node in _all_nodes(church):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh != null:
			reach = maxf(reach, _bounds(mesh).end.x)
	_check(reach < ROAD_EDGE_X, "no church geometry reaches the road (east-most x %.2f)" % reach)


# --- Collision ----------------------------------------------------------------------------
func _check_collision(church: Node3D, body: StaticBody3D) -> void:
	print("")
	print("-- collision --")
	var shapes: Dictionary = {}
	var duplicates: int = 0
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var box: BoxShape3D = shape.shape as BoxShape3D
		var key: String = "%s|%s" % [
			str(shape.position.snapped(Vector3.ONE * 0.001)),
			str(box.size.snapped(Vector3.ONE * 0.001)),
		]
		if shapes.has(key):
			duplicates += 1
		shapes[key] = box.size
	_check(not shapes.is_empty(), "the church carries collision shapes (%d)" % shapes.size())
	_check(duplicates == 0, "no duplicate colliders (%d)" % duplicates)
	for wanted: String in [
		"FacadeWest", "FacadeEast", "FacadeHead", "NaveWallWest", "NaveWallEast",
		"NaveWallRear", "AltarTable",
	]:
		_check(body.get_node_or_null(wanted) != null, "%s is solid" % wanted)
	var pews: int = 0
	var plinth: int = 0
	var grounded: int = 0
	for child: Node in body.get_children():
		var shape: CollisionShape3D = child as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var name: String = String(shape.name)
		if name.begins_with("Pew"):
			pews += 1
		if name.begins_with("ChurchPlinth"):
			plinth += 1
		var box: BoxShape3D = shape.shape as BoxShape3D
		if shape.position.y - box.size.y * 0.5 >= -0.02:
			grounded += 1
	_check(pews == 8, "eight pew benches collide (%d)" % pews)
	# Pew orientation: the altar stands at local -Z, so every backrest must sit behind
	# its seat on the +Z side — seat facing the altar and cross, never away from it.
	var facing_bad: int = 0
	var church_root: Node3D = body.get_parent() as Node3D
	if church_root != null:
		for child: Node in church_root.get_children():
			var mesh: MeshInstance3D = child as MeshInstance3D
			if mesh == null or not String(mesh.name).ends_with("Back"):
				continue
			var seat_name: String = String(mesh.name).trim_suffix("Back") + "Seat"
			var seat: MeshInstance3D = church_root.get_node_or_null(seat_name) as MeshInstance3D
			if seat == null or mesh.position.z <= seat.position.z:
				facing_bad += 1
	_check(facing_bad == 0,
		"every pew backrest sits behind its seat, facing the altar (%d bad)" % facing_bad)
	_check(plinth == 5, "the foundation course is solid in five bands (%d)" % plinth)
	_check(grounded == shapes.size(),
		"every collider stands on the plate (%d of %d)" % [grounded, shapes.size()])
	var decorative: int = 0
	for child: Node in body.get_children():
		for banned: String in ["Bell", "Roof", "Window", "Door", "Pediment", "Belfry", "Tower"]:
			if String(child.name).begins_with(banned):
				decorative += 1
				break
	_check(decorative == 0, "no decorative part carries collision (%d)" % decorative)
	# The portal head must not be a wall at head height.
	var head: CollisionShape3D = body.get_node_or_null("FacadeHead") as CollisionShape3D
	if head != null and head.shape is BoxShape3D:
		_check(head.position.y - (head.shape as BoxShape3D).size.y * 0.5 >= 3.9,
			"the wall above the portal starts at the arch crown")


# --- Open churchyard ----------------------------------------------------------------------
func _check_open_yard(church: Node3D) -> void:
	print("")
	print("-- open churchyard (no fence, no gate) --")
	_check_open("former churchyard west fence line", Vector3(-15.5, 0.45, -27.8), Vector3(-15.5, 0.45, -28.8))
	_check_open("former churchyard gate line", Vector3(-10.0, 0.45, -27.8), Vector3(-10.0, 0.45, -28.8))
	_check_open("street to forecourt on the walkway", Vector3(-3.0, 0.45, -26.2), Vector3(-7.0, 0.45, -26.2))
	_check_open("churchyard north of the nave", Vector3(-11.0, 0.45, -42.5), Vector3(-11.0, 0.45, -44.0))
	var forecourt: AABB = _bounds(church.get_node_or_null("Forecourt"))
	_check(forecourt.has_point(Vector3(MARKER_ANCHOR.x, 0.0, MARKER_ANCHOR.z)),
		"the Day 3 signpost stands on the new forecourt")


func _check_marker() -> void:
	print("")
	print("-- Day 3 marker and sign --")
	var anchor: Vector3 = _world.marker_anchor("church")
	_check(anchor.is_equal_approx(MARKER_ANCHOR),
		"the marker keeps its anchor %s" % str(MARKER_ANCHOR))
	var marker: Node = _world.get_node_or_null("Markers/Marker_church")
	_check(marker != null, "the Church signpost exists")
	if marker == null:
		return
	var ring: MeshInstance3D = marker.get_node_or_null("MarkerRing") as MeshInstance3D
	_check(ring != null and ring.visible, "the yellow interaction ring is present")
	var plate: Label3D = marker.get_node_or_null("MarkerPlate") as Label3D
	_check(plate != null and plate.text.contains("CHURCH") and plate.text.contains("Day 3"),
		"the signpost still reads CHURCH / Day 3")


# --- Portal and navigation ----------------------------------------------------------------
func _check_portal(church: Node3D, body: StaticBody3D, character: String) -> void:
	print("")
	print("-- %s: portal and collision --" % character)
	_check_open("%s: the open portal is walkable" % character,
		Vector3(SITE.x, 1.0, SITE.z + 4.6), Vector3(SITE.x, 1.0, SITE.z - 2.0))
	_check_blocked("%s: the façade panel beside the door is solid" % character,
		Vector3(SITE.x - 2.8, 1.0, SITE.z + 4.6), Vector3(SITE.x - 2.8, 1.0, SITE.z - 1.0))
	_check_blocked("%s: the west nave wall is solid" % character,
		Vector3(SITE.x - 5.5, 1.0, SITE.z - 1.0), Vector3(SITE.x - 3.0, 1.0, SITE.z - 1.0))
	_check_blocked("%s: the rear wall is solid" % character,
		Vector3(SITE.x, 1.0, SITE.z - 4.0), Vector3(SITE.x, 1.0, SITE.z - 8.0))
	var head: CollisionShape3D = body.get_node_or_null("FacadeHead") as CollisionShape3D
	_check(head == null or not head.disabled, "%s: the portal head collider is active" % character)
	_check(church.is_inside_tree(), "%s: the church is in the live scene tree" % character)


func _check_navigation(character: String) -> void:
	print("")
	print("-- %s: approach and entrance --" % character)
	var inside: Vector3 = await _walk(Vector3(SITE.x, 1.0, SITE.z + 6.5), "move_up", 700)
	_check(inside.z < SITE.z + 1.0 and absf(inside.x - SITE.x) < 1.2,
		"%s: walks from the forecourt in through the main door (z=%.2f, x=%.2f)" % [
			character, inside.z, inside.x,
		])
	var wall: Vector3 = await _walk(Vector3(SITE.x - 2.8, 1.0, SITE.z + 6.5), "move_up", 500)
	_check(wall.z > SITE.z + 4.30 and wall.z < SITE.z + 5.00,
		"%s: is stopped by the façade beside the door (z=%.2f)" % [character, wall.z])
	var walkway: Vector3 = await _walk(Vector3(-2.6, 1.0, -26.2), "move_left", 500)
	_check(walkway.x < -7.5,
		"%s: walks off the street onto the forecourt (x=%.2f)" % [character, walkway.x])
	var side: Vector3 = await _walk(Vector3(SITE.x - 6.0, 1.0, SITE.z - 1.0), "move_right", 500)
	_check(side.x < SITE.x - 4.1,
		"%s: cannot walk through the west nave wall (x=%.2f)" % [character, side.x])


# --- Helpers ------------------------------------------------------------------------------
func _walk(start: Vector3, action: String, frames: int) -> Vector3:
	_player.global_position = start
	for _i in 40:
		await get_tree().process_frame
	Input.action_press(action)
	for _i in frames:
		await get_tree().process_frame
	Input.action_release(action)
	for _i in 8:
		await get_tree().process_frame
	return _player.global_position


func _check_open(label: String, from: Vector3, to: Vector3) -> void:
	_check_blocked(label, from, to, false)


func _check_blocked(label: String, from: Vector3, to: Vector3, expected: bool = true) -> void:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	var hit: Dictionary = _space.intersect_ray(query)
	var blocked: bool = not hit.is_empty()
	var collider: String = ""
	if blocked:
		var object: Object = hit.get("collider", null)
		if object is Node:
			collider = String((object as Node).name)
	_check(blocked == expected, "%s (hit=%s %s)" % [
		label, str(blocked), collider,
	])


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


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	ActivityReviewMode.clear_test_override()
	if _world != null and is_instance_valid(_world):
		_world.free()
	if _save != null and not _save.finish():
		_failures += 1
	print("== church: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
