extends Node
## TEST-ONLY. Solid nature collision in the production 3D village.
##
## WHAT THIS PROVES
##   * The production world builds one `NatureCollision` static body on the player's layer.
##   * Every solid tree and medium rock placed by the first scatter, the meadow-detail pass and
##     the Farm, Cold Spring and School boundary rings has exactly one linked collider.
##   * Grass, clover, flowers, ferns, bushes, plants and pebbles deliberately have none.
##   * The real player capsule cannot move through a representative tree trunk or rock: the first
##     thing `move_and_collide()` hits is `NatureCollision`, not a building or another prop.
##   * No solid nature footprint enters the painted 7 m asphalt. The one large roadside boulder
##     was moved outward by 0.44 m, and the learner can now walk its outer lane past it.
##   * Tree capsules cover at least 95% of the visible lower-trunk vertices, and every rock box
##     encloses its visible stone.
##   * The learner can still walk along the street, and every one of the eight location signposts
##     can still bring up ENTER and open its activity.
##   * This run writes only to a disposable save.
##
## WHAT THIS DOES NOT PROVE
##   A physical Android digitiser, frame rate or thermal behaviour. The movement probe is the real
##   `CharacterBody3D` capsule against the real physics server, but it is still a headless test.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_nature_collision_harness.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const ACTIVITY_SCENE: String = "res://scenes/gameplay/ActivitySession.tscn"
const HOME_ACTIVITY_SCENE: String = "res://scenes/ui/HomeActivitySelect.tscn"
const WORD_TRAIL_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const WORD_TRAIL_LOCATIONS: Array[String] = [
	"road", "church", "sari_sari_store",
	"gymnasium", "farm", "libuacan_cold_spring", "school",
]
const PROMPT_PATH: String = "HUD/HUDRoot/InteractPrompt"

## Mirrors `village_world.gd` so the test fails loudly if the road or its placement rule drifts.
const ROAD_HALF_WIDTH: float = 3.5
const ROAD_Z_SOUTH: float = 26.0
const ROAD_Z_NORTH: float = -190.0
## The outer lane the boulder used to take. Three metres from the centre leaves the player capsule
## clear of the kerb but would have run into the old collider (which began at x = 3.106).
const ROAD_EDGE_LANE_X: float = 3.0

## The journey order, from `data/locations/locations.json`.
const LOCATION_IDS: Array[String] = [
	"home",
	"road",
	"church",
	"sari_sari_store",
	"farm",
	"gymnasium",
	"libuacan_cold_spring",
	"school",
]

## The kit's solid models, identified by their imported scene file rather than by node name:
## Godot renames duplicate instances to `@Node3D@NN`, so names are not a reliable identity.
const TREE_FILES: Array[String] = [
	"CommonTree_1.gltf",
	"CommonTree_3.gltf",
	"Pine_1.gltf",
	"TwistedTree_1.gltf",
]
const ROCK_FILES: Array[String] = [
	"Rock_Medium_1.gltf",
	"Rock_Medium_2.gltf",
]
const DECORATIVE_FILES: Array[String] = [
	"Bush_Common.gltf",
	"Bush_Common_Flowers.gltf",
	"Fern_1.gltf",
	"Flower_4_Group.gltf",
	"Clover_1.gltf",
	"Grass_Common_Short.gltf",
	"Grass_Common_Tall.gltf",
	"Mushroom_Common.gltf",
	"Plant_1.gltf",
	"Pebble_Round_1.gltf",
]

## Each root that places nature props, and whether its medium rocks are solid. Cold Spring's
## medium rocks include the submerged stones and shore pebbles, which are deliberately decorative;
## its rim stones already have colliders from `_place_scaled_scatter()`.
const SOLID_ROOTS: Array[Dictionary] = [
	{"name": "Props", "rocks": true},
	{"name": "MeadowDetails", "rocks": true},
	{"name": "Farm", "rocks": false},
	{"name": "ColdSpring", "rocks": false},
	{"name": "School", "rocks": false},
]

var _world: VillageWorld
var _player: Player3D
var _prompt_panel: PanelContainer
var _overlay: ActivityOverlay3D
var _space: PhysicsDirectSpaceState3D
var _save: TestSaveGuard = null

var _checks: int = 0
var _failures: int = 0


func _ready() -> void:
	# One process frame is one physics step, as in the other scene-driven tests.
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_3d_nature_collision")
	print("== solid nature collision: production 3D village ==")
	await get_tree().process_frame

	# Unlock the whole journey so every signpost can be entered. The guard sends all of these
	# writes to its own disposable file.
	GameState.reset_progress()
	GameState.set_profile("Collision Tester", "boy")
	GameState.begin_batch()
	for location_id: String in LOCATION_IDS:
		GameState.unlock_location(location_id)
	GameState.end_batch()

	await _load_world()
	if _world == null or _player == null or _prompt_panel == null or _overlay == null:
		_check(false, "the production world loaded with its player, interact prompt and overlay")
	else:
		await _run()
	_finish()


func _run() -> void:
	_test_collider_batch()
	await _test_every_solid_prop_has_a_collider()
	_test_solid_nature_clear_of_road()
	_test_nature_shape_coverage()
	await _test_player_cannot_cross("tree_trunk", "tree trunk")
	await _test_player_cannot_cross("rock", "rock")
	await _test_road_is_walkable()
	await _test_road_edge_is_walkable()
	await _test_all_locations_enterable()


func _load_world() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_check(packed != null, "VillageWorld.tscn loads")
	if packed == null:
		return
	_world = packed.instantiate() as VillageWorld
	_check(_world != null, "the scene root is a VillageWorld")
	if _world == null:
		return
	add_child(_world)
	await _frames(14)
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "the production Player exists")
	_prompt_panel = _world.get_node_or_null(PROMPT_PATH) as PanelContainer
	_check(_prompt_panel != null, "the HUD carries the interact prompt at %s" % PROMPT_PATH)
	_overlay = _world.get_node_or_null("ActivityOverlay") as ActivityOverlay3D
	_check(_overlay != null, "the activity overlay is attached")
	_space = _world.get_world_3d().direct_space_state


# --- collider batch ----------------------------------------------------------

func _test_collider_batch() -> void:
	print("")
	print("== Collider batch ==")
	var body: StaticBody3D = _world.get_node_or_null("NatureCollision") as StaticBody3D
	_check(body != null, "one NatureCollision static body is built")
	if body == null:
		return
	_check(body.collision_layer == 1, "NatureCollision is on the player's world layer 1")
	_check((_player.collision_mask & body.collision_layer) != 0,
		"the player's mask includes the nature collision layer")
	_check(body.get_child_count() > 0, "NatureCollision carries shapes (%d)" % body.get_child_count())

	var shapes: int = 0
	var trees: int = 0
	var rocks: int = 0
	var seen_sources: Dictionary = {}
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			continue
		shapes += 1
		var kind: String = str(collider.get_meta("nature_kind", ""))
		if kind == "tree_trunk":
			trees += 1
		elif kind == "rock":
			rocks += 1
		else:
			_check(false, "shape %s has no known nature kind" % collider.name)
		var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
		if kind == "tree_trunk":
			_check(capsule != null, "tree shape %s is a capsule" % collider.name)
			if capsule != null:
				_check(capsule.radius > 0.05 and capsule.height >= capsule.radius * 2.0,
					"tree capsule %s has sane dimensions (r %.2f, h %.2f)" % [
						collider.name, capsule.radius, capsule.height,
					])
		var box: BoxShape3D = collider.shape as BoxShape3D
		if kind == "rock":
			_check(box != null, "rock shape %s is a box" % collider.name)
			if box != null:
				_check(box.size.x > 0.05 and box.size.y > 0.05 and box.size.z > 0.05,
					"rock box %s has sane dimensions (%s)" % [collider.name, str(box.size)])
		var source_path: String = str(collider.get_meta("source_path", ""))
		_check(not source_path.is_empty(), "shape %s records its source instance" % collider.name)
		if not source_path.is_empty():
			_check(not seen_sources.has(source_path),
				"shape %s is the only collider for its instance" % collider.name)
			seen_sources[source_path] = true
			var source: Node3D = _world.get_node_or_null(source_path) as Node3D
			_check(source != null, "shape %s links back to a live instance" % collider.name)
			if source != null:
				_check(source.has_meta("nature_collider_path"),
					"instance %s records its collider" % source_path)
				var linked: CollisionShape3D = _world.get_node_or_null(
					source.get_meta("nature_collider_path")
				) as CollisionShape3D
				_check(linked == collider, "instance %s links back to the same shape" % source_path)
	_check(shapes == body.get_child_count(),
		"every child of NatureCollision is a CollisionShape3D (%d/%d)" % [
			shapes, body.get_child_count(),
		])
	_check(trees > 0, "the batch contains tree trunks (%d)" % trees)
	_check(rocks > 0, "the batch contains rocks (%d)" % rocks)
	print("  %d shape(s): %d tree trunk(s), %d rock(s)" % [shapes, trees, rocks])


# --- completeness and decorative exclusions ---------------------------------

func _test_every_solid_prop_has_a_collider() -> void:
	print("")
	print("== Every solid prop, and no decorative collider ==")
	for entry: Dictionary in SOLID_ROOTS:
		var root_name: String = str(entry["name"])
		var include_rocks: bool = bool(entry["rocks"])
		var root: Node3D = _world.get_node_or_null(root_name) as Node3D
		_check(root != null, "%s exists" % root_name)
		if root == null:
			continue
		var expected_solid: int = 0
		var missing: int = 0
		var decorative: int = 0
		var decorative_with_collider: int = 0
		for child: Node in root.get_children():
			var node: Node3D = child as Node3D
			if node == null:
				continue
			var file: String = node.scene_file_path.get_file()
			var is_tree: bool = TREE_FILES.has(file)
			var is_rock: bool = include_rocks and ROCK_FILES.has(file)
			if is_tree or is_rock:
				expected_solid += 1
				if not node.has_meta("nature_collider_path"):
					missing += 1
			elif DECORATIVE_FILES.has(file):
				decorative += 1
				if node.has_meta("nature_collider_path"):
					decorative_with_collider += 1
		_check(expected_solid > 0, "%s places at least one solid tree/rock (%d)" % [
			root_name, expected_solid,
		])
		_check(missing == 0, "%s: every solid tree/rock has a collider (%d missing)" % [
			root_name, missing,
		])
		_check(decorative_with_collider == 0,
			"%s: decorative vegetation has no collider (%d with one)" % [
				root_name, decorative_with_collider,
			])
		print("  %-14s solid %2d, missing %d; decorative %2d, colliding %d" % [
			root_name, expected_solid, missing, decorative, decorative_with_collider,
		])
	var grass: Node = _world.get_node_or_null("MeadowGrass")
	var grass_collisions: int = 0
	for node: Node in _all_nodes(grass):
		if node is CollisionObject3D or node is CollisionShape3D:
			grass_collisions += 1
	_check(grass != null and grass_collisions == 0,
		"the instanced meadow grass stays collision-free (%d collision node(s))" % grass_collisions)


# --- road-edge clearance and shape coverage ---------------------------------

func _test_solid_nature_clear_of_road() -> void:
	print("")
	print("== Solid nature clears the full asphalt ==")
	var body: StaticBody3D = _world.get_node_or_null("NatureCollision") as StaticBody3D
	if body == null:
		_check(false, "NatureCollision exists for the asphalt check")
		return
	var shapes: int = 0
	var hits: int = 0
	var shifted: CollisionShape3D = null
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			continue
		shapes += 1
		var box: AABB = _shape_aabb(collider)
		if _blocks_road(box):
			hits += 1
			var hit_source: String = str(collider.get_meta("source_path", "?"))
			_check(false, "%s (from %s) still enters the asphalt (min x %.2f)" % [
				collider.name, hit_source, box.position.x,
			])
		var source: Node3D = _world.get_node_or_null(
			str(collider.get_meta("source_path", ""))
		) as Node3D
		if source != null and source.has_meta("nature_road_shift"):
			shifted = collider
	_check(shapes > 0, "there are nature shapes to measure (%d)" % shapes)
	_check(hits == 0, "no solid nature footprint enters the painted 7 m asphalt (%d hit(s))" % hits)
	_check(shifted != null, "the roadside boulder records a road-edge placement shift")
	if shifted != null:
		_check(shifted.shape is BoxShape3D,
			"the road-edge nudge moved a rock, not a tree")
		var shifted_box: AABB = _shape_aabb(shifted)
		var shift: float = float(shifted.get_meta("nature_road_shift", 0.0))
		_check(shifted_box.position.x >= ROAD_HALF_WIDTH,
			"the shifted rock starts outside the asphalt (x=%.3f)" % shifted_box.position.x)
		_check(shift >= 0.40,
			"the shift clears the measured 0.394 m intrusion (shift=%.3f m)" % shift)
		print("  shifted rock: min x %.3f, shift %.3f m" % [
			shifted_box.position.x, shift,
		])


func _test_nature_shape_coverage() -> void:
	print("")
	print("== Collider coverage ==")
	var body: StaticBody3D = _world.get_node_or_null("NatureCollision") as StaticBody3D
	if body == null:
		_check(false, "NatureCollision exists for the coverage check")
		return
	var trees: int = 0
	var rocks: int = 0
	var min_coverage: float = 100.0
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			continue
		var source: Node3D = _world.get_node_or_null(
			str(collider.get_meta("source_path", ""))
		) as Node3D
		if source == null:
			_check(false, "%s has a live source for coverage" % collider.name)
			continue
		var kind: String = str(collider.get_meta("nature_kind", ""))
		if kind == "tree_trunk":
			var coverage: float = _trunk_vertex_coverage(source, collider)
			min_coverage = minf(min_coverage, coverage)
			trees += 1
			_check(coverage >= 95.0,
				"tree %s covers %.1f%% of its low trunk vertices (>=95%%)" % [
					collider.name, coverage,
				])
		elif kind == "rock":
			var shape_box: AABB = _shape_aabb(collider)
			var mesh_box: AABB = _bounds_of(source)
			rocks += 1
			_check(shape_box.grow(0.05).encloses(mesh_box),
				"rock %s box encloses its visible stone (%s vs %s)" % [
					collider.name, str(shape_box.size), str(mesh_box.size),
				])
	_check(trees > 0, "tree coverage was measured (%d)" % trees)
	_check(rocks > 0, "rock coverage was measured (%d)" % rocks)
	print("  tree minimum %.1f%% over %d; %d rock box(es) enclose their mesh" % [
		min_coverage, trees, rocks,
	])


# --- real player movement ----------------------------------------------------

func _test_player_cannot_cross(kind: String, label: String) -> void:
	print("")
	print("== Player vs %s ==" % label)
	var candidates: Array[CollisionShape3D] = _colliders_of_kind(kind)
	_check(not candidates.is_empty(), "a representative %s collider exists" % label)
	var attempts: int = 0
	var skipped: int = 0
	for collider: CollisionShape3D in candidates:
		attempts += 1
		var outcome: Dictionary = await _try_penetration(collider, kind)
		if not bool(outcome.get("clear", false)):
			skipped += 1
			continue
		var blocked: bool = bool(outcome.get("blocked", false))
		var hit_name: String = str(outcome.get("hit", "nothing"))
		_check(blocked, "the player capsule is stopped by the %s (first hit: %s)" % [
			label, hit_name,
		])
		if blocked:
			print("  stopped at %s after %d candidate(s), %d skipped" % [
				str(collider.global_position), attempts, skipped,
			])
		return
	_check(false, "no clear approach to a representative %s was found" % label)


## Runs the real player capsule at one collider. Returns `clear` false when the starting capsule
## already overlaps something else, so the test can try a different tree or rock instead of
## calling a building wall a nature collider.
func _try_penetration(collider: CollisionShape3D, kind: String) -> Dictionary:
	var shape_node: CollisionShape3D = _player.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape_node == null or shape_node.shape == null:
		return {"clear": false, "blocked": false, "hit": "no player shape"}
	var extent: float = 0.0
	if kind == "tree_trunk":
		var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
		if capsule == null:
			return {"clear": false, "blocked": false, "hit": "not a capsule"}
		extent = capsule.radius + 1.25
	else:
		var box: BoxShape3D = collider.shape as BoxShape3D
		if box == null:
			return {"clear": false, "blocked": false, "hit": "not a box"}
		extent = box.size.z * 0.5 + 1.25
	var centre: Vector3 = collider.global_position
	var start: Vector3 = Vector3(centre.x, 0.10, centre.z + extent)
	var original: Transform3D = _player.global_transform
	var original_control: bool = _player.control_enabled
	var original_simulate: bool = _player.simulate_physics
	_player.control_enabled = false
	_player.simulate_physics = false
	_player.velocity = Vector3.ZERO
	_player.external_direction = Vector2.ZERO
	_player.global_position = start
	await get_tree().physics_frame
	var start_clear: bool = _player_capsule_is_clear(shape_node)
	if not start_clear:
		_player.global_transform = original
		_player.control_enabled = original_control
		_player.simulate_physics = original_simulate
		await get_tree().physics_frame
		return {"clear": false, "blocked": false, "hit": "start blocked"}
	var motion: Vector3 = Vector3(0.0, 0.0, -(extent + 4.0))
	var hit: KinematicCollision3D = _player.move_and_collide(motion)
	var blocked: bool = hit != null and hit.get_collider() == _world.get_node("NatureCollision")
	var hit_name: String = "nothing"
	if hit != null:
		var hit_node: Node = hit.get_collider() as Node
		hit_name = str(hit_node.name) if hit_node != null else "unknown"
	_player.global_transform = original
	_player.velocity = Vector3.ZERO
	_player.control_enabled = original_control
	_player.simulate_physics = original_simulate
	await get_tree().physics_frame
	return {"clear": true, "blocked": blocked, "hit": hit_name}


func _player_capsule_is_clear(shape_node: CollisionShape3D) -> bool:
	if _space == null:
		return false
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape_node.shape
	query.transform = _player.global_transform * shape_node.transform
	query.collision_mask = _player.collision_mask
	query.exclude = [_player.get_rid()]
	return _space.intersect_shape(query, 8).is_empty()


func _colliders_of_kind(kind: String) -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	var body: StaticBody3D = _world.get_node_or_null("NatureCollision") as StaticBody3D
	if body == null:
		return out
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider != null and str(collider.get_meta("nature_kind", "")) == kind:
			out.append(collider)
	return out


# --- road and destinations ---------------------------------------------------

func _test_road_is_walkable() -> void:
	print("")
	print("== Road remains walkable ==")
	await _place_player(Vector3(0.0, 0.20, 20.0), 10)
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	# 150 frames at 1.6 m/s is the same ~4 m the old 5.0 m/s walk covered in 60.
	await _frames(150)
	Input.action_release("move_up")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	_check(start.z - finish.z > 3.0,
		"the learner walked along the street (%.2f m)" % (start.z - finish.z))
	_check(absf(finish.x) < 1.0,
		"the learner stayed on the street while walking (x=%.2f)" % finish.x)
	_check(finish.y > -0.5, "the learner stayed on the road surface (y=%.2f)" % finish.y)


## The boulder used to start at x = 3.106, so a learner walking the outer lane at x = 3.0 was
## stopped around z = -72.3. After the placement shift its collider starts at x = 3.55 and the
## same lane is clear all the way past z = -77.2. This uses the real player and physics server.
func _test_road_edge_is_walkable() -> void:
	print("")
	print("== Outer lane past the roadside boulder ==")
	await _place_player(Vector3(ROAD_EDGE_LANE_X, 0.20, -68.0), 10)
	var start: Vector3 = _player.global_position
	Input.action_press("move_up")
	# 480 frames at 1.6 m/s is the same ~12.7 m the old 5.0 m/s walk covered in 180, which
	# still carries the learner past the boulder's old blocking z (-72.3) to about -80.6.
	await _frames(480)
	Input.action_release("move_up")
	await _frames(10)
	var finish: Vector3 = _player.global_position
	_check(start.z - finish.z > 9.0,
		"the learner walked the outer lane past the boulder (%.2f m)" % (start.z - finish.z))
	_check(finish.z < -78.0,
		"the learner passed the boulder's old blocking z (-72.3), finishing at z=%.2f" % finish.z)
	_check(finish.x > 2.5 and finish.x < 3.5,
		"the learner stayed in the outer lane rather than being pushed off it (x=%.2f)" % finish.x)
	_check(finish.y > -0.5, "the learner stayed on the road surface (y=%.2f)" % finish.y)


func _test_all_locations_enterable() -> void:
	print("")
	print("== All eight signposts still open their locations ==")
	for location_id: String in LOCATION_IDS:
		var anchor: Vector3 = _world.marker_anchor(location_id)
		_check(anchor != Vector3.ZERO, "%s publishes a marker anchor" % location_id)
		if anchor == Vector3.ZERO:
			continue
		await _place_player(anchor + Vector3(0.0, 0.20, 0.0), 8)
		_check(_world.active_marker_id() == location_id,
			"%s signpost is in range (active='%s')" % [
				location_id, _world.active_marker_id(),
			])
		_check(_prompt_panel.visible, "%s shows the interact prompt" % location_id)
		await _tap(_prompt_panel, 4)
		await _frames(8)
		_check(_overlay.is_open(), "%s opens the activity overlay" % location_id)
		var expected_screen: String = ACTIVITY_SCENE
		if location_id == "home":
			expected_screen = HOME_ACTIVITY_SCENE
		elif WORD_TRAIL_LOCATIONS.has(location_id):
			expected_screen = WORD_TRAIL_SCENE
		_check(_overlay.hosted_screen() == expected_screen,
			"%s hosts its shipped activity screen (expected '%s', got '%s')" % [
				location_id, expected_screen, _overlay.hosted_screen(),
			])
		_overlay.close()
		await _frames(8)
		_check(not _overlay.is_open(), "%s closes back to the village" % location_id)
		_check(_player.control_enabled and _player.simulate_physics,
			"%s restores the learner's controls" % location_id)


# --- helpers -----------------------------------------------------------------

func _place_player(position: Vector3, settle: int) -> void:
	if _player == null:
		return
	_player.external_direction = Vector2.ZERO
	_player.external_jump = false
	_player.velocity = Vector3.ZERO
	_player.global_position = position
	await _frames(settle)


func _tap(control: Control, index: int) -> void:
	var press: InputEventScreenTouch = InputEventScreenTouch.new()
	press.index = index
	press.position = control.get_global_rect().get_center()
	press.pressed = true
	get_viewport().push_input(press, true)
	await _frames(1)
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.index = index
	release.position = control.get_global_rect().get_center()
	release.pressed = false
	get_viewport().push_input(release, true)


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = []
	if node == null:
		return out
	out.append(node)
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


func _first_mesh(node: Node) -> MeshInstance3D:
	for candidate: Node in _all_nodes(node):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		if mesh != null and mesh.mesh != null:
			return mesh
	return null


func _bounds_of(node: Node) -> AABB:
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


func _shape_aabb(collider: CollisionShape3D) -> AABB:
	var local: AABB = AABB()
	if collider.shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
		local = AABB(
			Vector3(-capsule.radius, -capsule.height * 0.5, -capsule.radius),
			Vector3(capsule.radius * 2.0, capsule.height, capsule.radius * 2.0)
		)
	elif collider.shape is BoxShape3D:
		var box: BoxShape3D = collider.shape as BoxShape3D
		local = AABB(-box.size * 0.5, box.size)
	return collider.global_transform * local


func _blocks_road(box: AABB) -> bool:
	if box.end.y < 0.10 or box.position.y > 1.80:
		return false
	if box.end.z < ROAD_Z_NORTH or box.position.z > ROAD_Z_SOUTH:
		return false
	return box.position.x < ROAD_HALF_WIDTH and box.end.x > -ROAD_HALF_WIDTH


## Percentage of a tree's visible vertices between y = 0.35 and 1.8 m inside its capsule. The same
## band `village_world.gd` used to choose the capsule measurements; -1 means unmeasurable.
func _trunk_vertex_coverage(source: Node, collider: CollisionShape3D) -> float:
	var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
	if capsule == null:
		return -1.0
	var mesh: MeshInstance3D = _first_mesh(source)
	if mesh == null:
		return -1.0
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	if arrays.is_empty():
		return -1.0
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var centre: Vector3 = collider.global_position
	var high_y: float = minf(1.80, centre.y + capsule.height * 0.5)
	var total: int = 0
	var inside: int = 0
	for vertex: Vector3 in vertices:
		var world_vertex: Vector3 = mesh.global_transform * vertex
		if world_vertex.y < 0.35 or world_vertex.y > high_y:
			continue
		total += 1
		var distance: float = Vector2(
			world_vertex.x - centre.x, world_vertex.z - centre.z
		).length()
		if distance <= capsule.radius + 0.05:
			inside += 1
	if total == 0:
		return -1.0
	return 100.0 * float(inside) / float(total)


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _finish() -> void:
	if _world != null and is_instance_valid(_world):
		_world.free()
		_world = null
	if _save != null:
		if not _save.finish():
			_failures += 1
	print("== solid nature collision: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1 if _failures > 0 else 0)
