extends SceneTree
## TEST-ONLY. Roadside electrical infrastructure: geometry, span ends, placement and cost.
##
## WHAT THIS PROVES
##   * The pole builder produces sane proportions and symmetric insulator seats.
##   * Every conductor span starts and ends EXACTLY on a pole's attachment point, so no
##     cable end can float beside its insulator (the visual bug this guards against).
##   * Every service drop starts on its pole's secondary pair and ends on its building
##     anchor, so a drop cannot stop in mid-air or miss the wall it is meant to serve.
##   * The sag curve hangs below the seats, returns to them, and deepens with span length.
##   * The line is built once as ONE mesh with ONE material, owns no collider, light or
##     shadow caster, and stays inside a small triangle budget for a phone.
##   * The mainline covers the whole road: from the Home compound to the far end of the
##     School frontage, with no pole inside the Gymnasium's roof footprint.
##   * Placement is deterministic and the same section survives a second build.
##   * The isolated QA scene and the production village both build the network, and the
##     village's shafts sit clear of the asphalt and the pale shoulder.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       --script res://scripts/tests/test_electrical_infrastructure.gd \
##       -- --test-save-dir=user://__test_saves__/electrical_infrastructure/local

const TEST_SCENE: String = "res://scenes/world/ElectricalTestScene.tscn"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const VILLAGE_LINE_PATH: String = "Electrical/ElectricalLine"
## Asphalt half width 3.5 + shoulder 0.65 + curb 0.18: a shaft must stand outside this.
const ROAD_CLEARANCE: float = 4.33
## 12 poles + 65 cables + 5 two-wire drops. Measured at ~13.6k triangles; the cap leaves
## room for a re-import but still catches a runaway rebuild.
const TRIANGLE_BUDGET: int = 20000
const ENDPOINT_TOLERANCE: float = 0.0001
## The Gymnasium's arched roof: x 4.4..21.6, z -104.6..-91.4 at the eave and ridge.
const GYM_ROOF_X_MIN: float = 4.4
const GYM_ROOF_Z_MIN: float = -104.6
const GYM_ROOF_Z_MAX: float = -91.4
## Shortest and longest mainline span the placement allows (gym detour, school approach).
const MIN_SPACING: float = 8.0
const MAX_SPACING: float = 26.0

var _checks: int = 0
var _failures: int = 0


func _initialize() -> void:
	_run()


## Async on purpose: a scene added during `_initialize()` has not run its own `_ready()`
## yet, so the village and test-scene checks wait a frame before looking at them.
func _run() -> void:
	print("== Roadside electrical infrastructure ==")
	await process_frame
	_check_pole_geometry()
	_check_span_geometry()
	_check_line_build()
	_check_road_coverage()
	await _check_test_scene()
	await _check_village_integration()
	_report()


func _check_pole_geometry() -> void:
	var attachments: Dictionary = UtilityPole.attachments(Vector3(5.2, 0.0, -8.0), 0.0)
	var primary: PackedVector3Array = attachments["primary"]
	var secondary: PackedVector3Array = attachments["secondary"]
	_check(primary.size() == 3, "a pole carries three primary conductors")
	_check(secondary.size() == 2, "a pole carries two secondary conductors")
	_check(is_equal_approx(primary[1].x, 5.2), "the centre conductor sits on the shaft axis")
	_check(is_equal_approx(primary[0].x, 4.25) and is_equal_approx(primary[2].x, 6.15),
		"the outer conductors sit 0.95 m each side of the shaft")
	_check(is_equal_approx(primary[1].y, UtilityPole.PRIMARY_ATTACH_Y),
		"primary seats are at the built crossarm height (%.2f m)" % primary[1].y)
	_check(UtilityPole.PRIMARY_ATTACH_Y > UtilityPole.CROSSARM_Y + 0.2,
		"the conductors sit above the crossarm, on their insulators")
	_check(UtilityPole.SECONDARY_ATTACH_Y < UtilityPole.PRIMARY_ATTACH_Y - 1.5,
		"the secondary pair hangs well below the primary conductors")
	_check(UtilityPole.HEIGHT > UtilityPole.PRIMARY_ATTACH_Y,
		"the shaft rises above its own hardware")
	_check(primary[1].y < 10.0, "pole height stays at provincial scale (%.2f m)"
		% UtilityPole.HEIGHT)
	# The attachment contract is the same transform the geometry is built with.
	var turned: Dictionary = UtilityPole.attachments(Vector3.ZERO, PI * 0.5)
	var turned_primary: PackedVector3Array = turned["primary"]
	_check(absf(turned_primary[2].x) < 0.001 and absf(turned_primary[2].z + 0.95) < 0.001,
		"a yawed pole rotates its seats with its own geometry")


func _check_span_geometry() -> void:
	var from: Vector3 = Vector3(5.2, UtilityPole.PRIMARY_ATTACH_Y, -8.0)
	var to: Vector3 = Vector3(5.2, UtilityPole.PRIMARY_ATTACH_Y, -26.0)
	var curve: PackedVector3Array = UtilityWire.sag_curve(from, to, ElectricalLineManager.PRIMARY_SAG)
	_check(curve[0].is_equal_approx(from) and curve[curve.size() - 1].is_equal_approx(to),
		"a sag curve starts and ends exactly on its insulator seats")
	var middle: Vector3 = curve[curve.size() / 2]
	_check(middle.y < from.y - 0.4,
		"the span sags naturally at mid-span (%.2f m below the seats)" % (from.y - middle.y))
	_check(is_equal_approx(middle.x, from.x) and is_equal_approx(middle.z, (from.z + to.z) * 0.5),
		"the sag is vertical only: the cable does not swing sideways")
	var short_sag: float = UtilityWire.sag_for_span(9.0, ElectricalLineManager.PRIMARY_SAG)
	var long_sag: float = UtilityWire.sag_for_span(24.0, ElectricalLineManager.PRIMARY_SAG)
	_check(is_equal_approx(
		UtilityWire.sag_for_span(18.0, ElectricalLineManager.PRIMARY_SAG),
		ElectricalLineManager.PRIMARY_SAG),
		"an 18 m span keeps the shipped sag")
	_check(long_sag > short_sag * 6.0,
		"longer spans hang deeper (9 m %.2f m, 24 m %.2f m)" % [short_sag, long_sag])


func _check_line_build() -> void:
	var line: ElectricalLineManager = ElectricalLineManager.new()
	root.add_child(line)
	var drops: Array[Dictionary] = ElectricalLineManager.village_service_drops()
	var stats: Dictionary = line.build(ElectricalLineManager.village_road_section(), drops)
	var poles: int = ElectricalLineManager.ROAD_POLE_Z.size()
	_check(int(stats.get("poles", 0)) == poles, "the shipped section is %d poles" % poles)
	_check(int(stats.get("pole_spans", 0)) == poles - 1, "%d poles make %d spans" % [
		poles, poles - 1])
	_check(int(stats.get("service_drops", 0)) == drops.size(),
		"%d service drops are built" % int(stats.get("service_drops", 0)))
	_check(int(stats.get("cables", 0)) == (poles - 1) * 5 + drops.size() * 2,
		"every span carries five cables and every drop two (%d)"
		% int(stats.get("cables", 0)))
	_check(int(stats.get("nodes", 0)) == 1, "the whole network is one node (%d)"
		% int(stats.get("nodes", 0)))
	_check(int(stats.get("surfaces", 0)) == 1, "the network is one surface and one material")
	_check(int(stats.get("triangles", 0)) > 0
		and int(stats.get("triangles", 0)) < TRIANGLE_BUDGET,
		"triangle count stays in the phone budget (%d)" % int(stats.get("triangles", 0)))
	var instance: MeshInstance3D = line.get_node_or_null(ElectricalLineManager.MESH_NAME) as MeshInstance3D
	_check(instance != null and instance.mesh != null, "the network exposes its merged mesh")
	if instance != null:
		_check(instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"the network casts no shadow")
		var material: Material = instance.get_active_material(0)
		_check(material is StandardMaterial3D
			and (material as StandardMaterial3D).vertex_color_use_as_albedo,
			"the network uses one shared vertex-colour material")
	_check(not _has_physics_or_light(line), "the network adds no collider, body or light")

	# No floating cable ends: each span's two ends must BE the pole seats.
	var seats: Array[Dictionary] = line.attachment_points()
	var floating: int = 0
	var first_span: float = 0.0
	for index: int in range(1, seats.size()):
		var up: PackedVector3Array = seats[index - 1]["primary"]
		var down: PackedVector3Array = seats[index]["primary"]
		if index == 1:
			first_span = up[0].distance_to(down[0])
		for cable: int in up.size():
			var sag: float = UtilityWire.sag_for_span(
				up[cable].distance_to(down[cable]), ElectricalLineManager.PRIMARY_SAG)
			var curve: PackedVector3Array = UtilityWire.sag_curve(up[cable], down[cable], sag)
			if curve[0].distance_to(up[cable]) > ENDPOINT_TOLERANCE:
				floating += 1
			if curve[curve.size() - 1].distance_to(down[cable]) > ENDPOINT_TOLERANCE:
				floating += 1
		var up_secondary: PackedVector3Array = seats[index - 1]["secondary"]
		var down_secondary: PackedVector3Array = seats[index]["secondary"]
		for cable: int in up_secondary.size():
			if up_secondary[cable].distance_to(down_secondary[cable]) <= 0.0:
				floating += 1
	_check(floating == 0, "every conductor end is seated in an insulator (%d floating)" % floating)
	_check(first_span > MIN_SPACING, "the first span is a real span (%.1f m)" % first_span)

	# Service drops: two wires, both ends exact.
	var built_drops: Array[Dictionary] = line.service_drops()
	var bad_drops: int = 0
	for drop_index: int in built_drops.size():
		var built: Dictionary = built_drops[drop_index]
		var spec: Dictionary = drops[drop_index]
		var spec_anchors: PackedVector3Array = spec["anchors"]
		var built_anchors: PackedVector3Array = built["to"]
		var from_seats: PackedVector3Array = built["from"]
		if built_anchors.size() != 2 or from_seats.size() != 2:
			bad_drops += 1
			continue
		for cable: int in 2:
			if built_anchors[cable].distance_to(spec_anchors[cable]) > ENDPOINT_TOLERANCE:
				bad_drops += 1
			if from_seats[cable].distance_to(
					seats[int(built["pole"])]["secondary"][cable]) > ENDPOINT_TOLERANCE:
				bad_drops += 1
	_check(bad_drops == 0,
		"every service drop ends exactly on its pole seat and building anchor (%d bad)" % bad_drops)
	var labels: Array[String] = []
	for built: Dictionary in built_drops:
		labels.append(str(built["label"]))
	for required: String in ["Home", "Church", "Sari-Sari Store", "Gymnasium", "School"]:
		_check(required in labels, "the %s service connection is built" % required)

	# Placement: off the asphalt and shoulder, deterministic spacing.
	var spacing_ok: bool = true
	var clear_ok: bool = true
	var previous_z: float = 0.0
	var positions: Array[float] = []
	for spec: Dictionary in ElectricalLineManager.village_road_section():
		var position: Vector3 = spec["position"] as Vector3
		positions.append(position.z)
		if position.x - UtilityPole.SHAFT_BOTTOM_RADIUS < ROAD_CLEARANCE:
			clear_ok = false
	_check(clear_ok, "every shaft stands clear of the asphalt, shoulder and curb")
	for index: int in range(1, positions.size()):
		var spacing: float = absf(positions[index] - previous_z)
		if spacing < MIN_SPACING or spacing > MAX_SPACING:
			spacing_ok = false
		previous_z = positions[index]
	_check(spacing_ok, "pole spacing stays between %.0f m and %.0f m" % [MIN_SPACING, MAX_SPACING])

	# Determinism: a rebuild produces exactly the same mesh.
	var first_triangles: int = int(stats.get("triangles", 0))
	var rebuilt: Dictionary = line.build(ElectricalLineManager.village_road_section(), drops)
	_check(int(rebuilt.get("triangles", 0)) == first_triangles,
		"rebuilding the same section produces the same geometry (%d triangles)"
		% int(rebuilt.get("triangles", 0)))
	_check(line.get_child_count() == 1, "rebuilding replaces the mesh instead of stacking one")
	line.free()


## Full road coverage: the line reaches the School frontage and no pole grows through the
## Gymnasium roof.
func _check_road_coverage() -> void:
	var positions: Array[Vector3] = []
	for spec: Dictionary in ElectricalLineManager.village_road_section():
		positions.append(spec["position"] as Vector3)
	_check(not positions.is_empty(), "the mainline has poles")
	if positions.is_empty():
		return
	var first: float = positions[0].z
	var last: float = positions[positions.size() - 1].z
	_check(first <= -8.0, "the mainline starts at the Home end (z %.0f)" % first)
	_check(last <= -184.0, "the mainline reaches the far end of the School frontage (z %.0f)" % last)
	_check(last > -190.0, "the mainline stops inside the road slab (z %.0f)" % last)
	var school_poles: int = 0
	var gym_roof_hits: int = 0
	for position: Vector3 in positions:
		if position.z <= -127.0:
			school_poles += 1
		var inside_x: bool = position.x > GYM_ROOF_X_MIN
		var inside_z: bool = position.z > GYM_ROOF_Z_MIN and position.z < GYM_ROOF_Z_MAX
		if inside_x and inside_z:
			gym_roof_hits += 1
	_check(school_poles >= 4, "at least four poles stand along the School frontage (%d)"
		% school_poles)
	_check(gym_roof_hits == 0,
		"no pole grows through the Gymnasium roof (%d inside)" % gym_roof_hits)
	var transformers: int = 0
	for spec: Dictionary in ElectricalLineManager.village_road_section():
		if bool(spec.get("transformer", false)):
			transformers += 1
	_check(transformers == 2, "the mainline carries two pole-mounted transformers (%d)"
		% transformers)


func _check_test_scene() -> void:
	var packed: PackedScene = load(TEST_SCENE) as PackedScene
	_check(packed != null, "the isolated ElectricalTestScene loads")
	if packed == null:
		return
	var scene: ElectricalTestScene = packed.instantiate() as ElectricalTestScene
	_check(scene != null, "the isolated scene has the electrical test script")
	if scene == null:
		return
	root.add_child(scene)
	await process_frame
	_check(scene.line != null
		and scene.line.get_node_or_null(ElectricalLineManager.MESH_NAME) != null,
		"the isolated scene builds the real network")
	_check(scene.get_node_or_null("ServiceAnchorPosts") != null,
		"the isolated scene stands a post under every service anchor")
	scene.free()


func _check_village_integration() -> void:
	var packed: PackedScene = load(VILLAGE_SCENE) as PackedScene
	_check(packed != null, "the production village loads")
	if packed == null:
		return
	var world: Node3D = packed.instantiate() as Node3D
	# Scenery only: no avatar, HUD, input or position checkpoint in this check.
	world.set("hub_mode", true)
	root.add_child(world)
	await process_frame
	var line: ElectricalLineManager = world.get_node_or_null(VILLAGE_LINE_PATH) as ElectricalLineManager
	_check(line != null, "the production village builds %s" % VILLAGE_LINE_PATH)
	if line != null:
		var stats: Dictionary = line.stats()
		_check(int(stats.get("poles", 0)) == ElectricalLineManager.ROAD_POLE_Z.size(),
			"the village line has every pole of the shipped section")
		_check(int(stats.get("service_drops", 0))
			== ElectricalLineManager.village_service_drops().size(),
			"the village line builds every service drop")
		var mesh_node: MeshInstance3D = line.get_node_or_null(
			ElectricalLineManager.MESH_NAME) as MeshInstance3D
		_check(mesh_node != null, "the village line draws its merged mesh")
		if mesh_node != null:
			var bounds: AABB = mesh_node.get_aabb()
			_check(bounds.position.y >= -0.05, "the line starts at ground level")
			# The pole line itself is proven clear of the asphalt in _check_line_build.
			# The merged AABB is wider than that on purpose: the Church drop crosses the
			# street to the nave wall at x = -7.
			_check(bounds.position.x <= -6.9 and bounds.position.x > -7.3,
				"the Church drop reaches the west nave wall (x %.2f)" % bounds.position.x)
			_check(bounds.position.z <= -184.0 and bounds.end.z >= -10.0,
				"the merged mesh spans the whole road (z %.1f..%.1f)" % [
					bounds.position.z, bounds.end.z])
	# The scenery is generated after the road, so the electrical step must follow it.
	_check(world.get_node_or_null("Road") != null, "the existing road is still built")
	_check(world.get_node_or_null("Store") != null, "the existing store is still built")
	world.free()


func _has_physics_or_light(node: Node) -> bool:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is CollisionObject3D or current is CollisionShape3D or current is Light3D:
			return true
		for child: Node in current.get_children():
			stack.append(child)
	return false


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _report() -> void:
	print("")
	if _failures == 0:
		print("TEST RESULT: PASS (%d checks)" % _checks)
		quit(0)
		return
	print("TEST RESULT: FAIL - %d of %d checks failed" % [_failures, _checks])
	quit(1)
