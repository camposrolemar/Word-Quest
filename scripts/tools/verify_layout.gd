extends SceneTree
## Measures the production village's *layout* -- the thing the journey rebuild changed -- instead of
## its geometry, so "the learner always walks forward through the eight stops" is a set of numbers
## rather than a reading of a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_layout.gd
##
## It loads the real production scene, lets it build itself, then checks:
##
##   1. the eight stops run in journey order down one axis, with no stop behind an earlier one;
##   2. the camera and the spawn both face down that axis, so "forward" and "the journey" agree;
##   3. every signpost stands outside the road and outside another location's collision;
##   4. nothing at all stands in the road, which is where the old boundary rings landed;
##   5. the ground and the road both reach the far end of the journey;
##   6. the `Backdrop` apron (the background pass) is exempt from the plate rule but is held to its
##      own three: no collision anywhere in it, the plate still exactly 90 x 236 m, and it stays
##      inside a triangle budget. The exemption is by name and nothing else may use that name.
##   7. the `RidgeBands` of Stage 2 are exempt from the same plate rule for the same reason, and are
##      held to their own five: no collision, one mesh inside a triangle budget, no higher than the
##      camera can show, no further out than the ring table says, and -- the one that matters -- an
##      inner ring that sits *inside and below* the apron's outer ring at every station, so the two
##      surfaces overlap and no sky can ever show between meadow and ridge.
##   8. the `Treeline` of Stage 3 is held to its own four: no collision, one MultiMesh inside the
##      instance and triangle budgets, every instance standing well clear of the plate (which is
##      what keeps it off the road and out of every entrance), and every crown inside the strip of
##      sky the camera can actually show.
##   9. the `MeadowGrass` batch is held to its own rules: one collision-free, shadow-free
##      MultiMesh inside its instance and triangle budgets, with every tuft on the plate and clear
##      of the road, site clearings, marker anchors and the spawn.
##  10. every solid tree trunk and medium rock has one linked collider, the colliders stand on the
##      ground, none covers a marker, the spawn or any part of the painted asphalt, the shapes
##      cover the visible wood/stone, and the soft vegetation is still collision-free.
##
## Exits non-zero when any check fails, so a green run means the checks passed rather than that
## they were never run.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"

## The journey, matching `data/locations/locations.json`.
const JOURNEY_ORDER: Array[String] = [
	"home",
	"road",
	"church",
	"sari_sari_store",
	"farm",
	"gymnasium",
	"libuacan_cold_spring",
	"school",
]

## From `village_world.gd`. Duplicated rather than read off the world so the tool fails loudly if
## the scene and the table ever disagree, instead of silently adopting the new value.
const ROAD_HALF_WIDTH: float = 3.5
const ROAD_Z_SOUTH: float = 26.0
const ROAD_Z_NORTH: float = -190.0
const GROUND_HALF_X: float = 45.0
const GROUND_Z_SOUTH: float = 40.0
const GROUND_Z_NORTH: float = -196.0
const PLAYER_SPAWN_Z: float = 17.0

## The instanced meadow-grass layer. These mirror `village_world.gd` deliberately: a re-run has to
## fail if the production batch grows past its budget or drifts toward the road, a site, a marker or
## the spawn, rather than silently accepting whatever the generator now produces.
const MEADOW_GRASS_MAX_INSTANCES: int = 500
const MEADOW_GRASS_TRIANGLE_BUDGET: int = 80000
const MEADOW_GRASS_ROAD_MARGIN: float = 4.9
const MEADOW_GRASS_MARKER_CLEAR: float = 3.8
const MEADOW_GRASS_SPAWN_CLEAR: float = 5.5
const MEADOW_GRASS_PLATE_INSET: float = 2.0
## Solid nature, identified by the imported scene file because duplicate instances are renamed to
## `@Node3D@NN`. Mirrors `village_world.gd`; Cold Spring's medium rocks are excluded because its
## submerged stones and shore pebbles are decorative and its rim stones have their own site body.
const SOLID_TREE_FILES: Array[String] = [
	"CommonTree_1.gltf",
	"CommonTree_3.gltf",
	"Pine_1.gltf",
	"TwistedTree_1.gltf",
]
const SOLID_ROCK_FILES: Array[String] = [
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
const SOLID_ROOTS: Array[Dictionary] = [
	{"name": "Props", "rocks": true},
	{"name": "MeadowDetails", "rocks": true},
	{"name": "Farm", "rocks": false},
	{"name": "ColdSpring", "rocks": false},
	{"name": "School", "rocks": false},
]
const SITE_CLEARING_POINTS: Array[Vector2] = [
	Vector2(9.0, 4.0),
	Vector2(0.0, -14.0),
	Vector2(-11.0, -34.0),
	Vector2(13.0, -54.0),
	Vector2(-13.0, -76.0),
	Vector2(13.0, -98.0),
	Vector2(-11.0, -118.0),
	Vector2(11.0, -140.0),
]
const SITE_CLEARING_RADII: Array[float] = [8.0, 0.0, 8.0, 11.0, 16.0, 13.0, 19.0, 16.0]

## How far off the street a signpost is allowed to stand and still count as "by the road".
const MAX_POST_OFFSET: float = 16.0

## From `village_world.gd`, likewise duplicated: the apron's widest ring is 70 m outside the plate
## plus a 2 cm seam gap, so anything past 76 m of reach means the ring table or the drawing code has
## drifted. The triangle budget is the Stage 1 allowance (768 drawn, rounded up with headroom).
const BACKDROP_MAX_REACH: float = 76.0
const BACKDROP_TRIANGLE_BUDGET: int = 1200

## From `village_world.gd` too, and for the same reason. Stage 2's ridge rings run from 66 m to
## 660 m off the plate rim, and the far crest is 26 m plus 8 m of wobble. The budget is the Stage 2
## allowance (1536 drawn); the reach is what stops a later edit from turning "a distant band" into
## "a second village" without failing here first.
const RIDGE_TRIANGLE_BUDGET: int = 1700
const RIDGE_MAX_REACH: float = 665.0
const RIDGE_MAX_HEIGHT: float = 35.0
## The apron's outer ring offset, the ridge's inner ring offset and the fixed drop between them, all
## from `village_world.gd` (`APRON_RING_OFFSETS[4]`, `RIDGE_OFFSETS[0]`, `RIDGE_HEIGHTS[0]`). The
## join check allows 5 cm of tolerance, which is a tenth of the drop -- tight enough to catch a
## re-table drift, loose enough not to fail on float noise from 96 trigonometry calls.
const APRON_OUTER_OFFSET: float = 70.0
const RIDGE_INNER_OFFSET: float = 66.0
const RIDGE_JOIN_DROP: float = 0.55
const RIDGE_JOIN_TOLERANCE: float = 0.05
## The apron's ring count, so the join check can find its outer ring in a flat vertex array without
## hard-coding the block arithmetic twice.
const APRON_RINGS: int = 5

## From `village_world.gd`, same convention: the Stage 3 treeline's instance ceiling (48 built and
## approved), its triangle budget (48 x 3,505 drawn, rounded up with headroom), the closest it may
## come to the plate, the furthest it may reach, the band its trunk feet must stand in, and the angle
## its tallest crown may subtend from the nearest point a learner can stand on.
##
## `CAMERA_EYE_HEIGHT` is `FollowCamera3D.offset.y` 4.6 plus `LOOK_HEIGHT` 1.15 -- the same 5.75 m
## `village_world.gd` uses to budget the ridges. `TREELINE_MAX_TOP_DEGREES` is that budget's own
## limit: the camera pitches 27.6 degrees down through a 62 degree field, so the top of the frame is
## 3.4 degrees above the horizon; 3.0 leaves the crowns clear of the screen edge with room to spare.
##
## The clearance floor is the band's own 258 m less 8 m of slack for a crown leaning in toward the
## village, and the reach is the band's outer 345 m plus the widest crown. Both are written as the
## numbers the table should produce, so a staging change fails here rather than quietly moving the
## forest into the play area.
##
## The triangle budget is `TREELINE_COUNT` times the 3,947-triangle pine plus a little headroom: it is
## there to catch a change of asset or a jump in instance count, not to squeeze the last thousand
## triangles out of the ring.
##
## Stage 4A draws the pine's 770-triangle crown surface alone, so `TREELINE_MAX_TRIANGLES_PER_INSTANCE`
## pins that decision where it can be seen: if a re-staged asset falls back to the whole mesh, the
## batch stays under the ceiling below but this check names the regression instead of letting the
## trunk quietly come back.
const TREELINE_MAX_INSTANCES: int = 48
const TREELINE_TRIANGLE_BUDGET: int = 200000
const TREELINE_MAX_TRIANGLES_PER_INSTANCE: int = 1000
const TREELINE_MIN_CLEARANCE: float = 250.0
const TREELINE_MAX_REACH: float = 360.0
const TREELINE_BASE_MIN: float = 0.5
const TREELINE_BASE_MAX: float = 5.0
const TREELINE_MAX_TOP_DEGREES: float = 3.0
const CAMERA_EYE_HEIGHT: float = 5.75

var _failures: int = 0
var _space: PhysicsDirectSpaceState3D = null


func _initialize() -> void:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		print("VERIFY: cannot load %s" % SCENE_PATH)
		quit(1)
		return
	var world: Node = packed.instantiate()
	root.add_child(world)
	# A node added here has no tree yet, so the SceneTree's own signal drives the frames the world
	# needs to build itself -- and to register its collision with the physics server, which the
	# per-post probes below read.
	var frames: int = 0
	while frames < 14:
		await process_frame
		frames += 1
	_space = root.world_3d.direct_space_state
	_report(world)
	print("")
	print("VERIFY: %d check(s) failed." % _failures)
	quit(1 if _failures > 0 else 0)


func _report(world: Node) -> void:
	var anchors: Array[Vector3] = []
	print("")
	print("=== Journey order, as built (forward is -z) ===")
	print("  %-22s %-26s %8s %9s %10s" % ["stop", "anchor (x, y, z)", "|x|", "road gap", "z"])
	for index: int in JOURNEY_ORDER.size():
		var location_id: String = JOURNEY_ORDER[index]
		var anchor: Vector3 = world.marker_anchor(location_id)
		anchors.append(anchor)
		# The gap from the post to the edge of the road surface, which is what "by the road" means.
		var gap: float = absf(anchor.x) - ROAD_HALF_WIDTH
		print("  %-22s (%7.2f, %5.2f, %8.2f) %8.2f %9.2f %10.2f" % [
			location_id, anchor.x, anchor.y, anchor.z, absf(anchor.x), gap, anchor.z,
		])

	print("")
	print("=== Checks ===")
	_check_order(anchors)
	_check_forward(world, anchors)
	_check_posts(world, anchors)
	_check_road(world, anchors)
	_check_ground(world, anchors)
	_check_within_plate(world)
	_check_backdrop(world)
	_check_ridges(world)
	_check_treeline(world)
	_check_meadow_grass(world, anchors)
	_check_solid_nature(world, anchors)
	_check_weight(world)


## 1. Monotonic progress: each stop is further along -z than the one before it, so reaching a
## destination never means walking back past an earlier one.
func _check_order(anchors: Array[Vector3]) -> void:
	var worst: float = INF
	for index: int in range(1, anchors.size()):
		var step: float = anchors[index - 1].z - anchors[index].z
		worst = minf(worst, step)
		if step <= 0.0:
			_fail("%s -> %s runs %.2f m *backwards* (z %.2f -> %.2f)" % [
				JOURNEY_ORDER[index - 1], JOURNEY_ORDER[index], step,
				anchors[index - 1].z, anchors[index].z,
			])
	print("  order        : every stop steps down -z; smallest step %.2f m" % worst)


## 2. The camera and the spawn both face down -z, which is the axis the journey runs along. This is
## the check that would have caught the original layout, where the buildings faced the learner but
## the eight stops were laid out up +z.
func _check_forward(world: Node, anchors: Array[Vector3]) -> void:
	var rig: Node3D = world.get_node_or_null("CameraRig") as Node3D
	if rig == null:
		_fail("no CameraRig node")
		return
	# The camera looks along -basis.z, so that is the learner's screen-forward.
	var forward: Vector3 = -rig.global_transform.basis.z
	print("  camera fwd   : (%.3f, %.3f, %.3f)" % [forward.x, forward.y, forward.z])
	if forward.z > -0.5:
		_fail("camera forward points %.3f along z; the journey runs down -z" % forward.z)
	if absf(forward.x) > 0.1:
		_fail("camera forward leans %.3f along x; the street is on x = 0" % forward.x)
	var to_first: Vector3 = anchors[0] - Vector3(0.0, 0.0, PLAYER_SPAWN_Z)
	print("  spawn->first : (%.2f, %.2f, %.2f)" % [to_first.x, to_first.y, to_first.z])
	if to_first.z >= 0.0:
		_fail("the first stop is %.2f m *behind* the spawn" % -to_first.z)


## 3. Every signpost stands off the road and outside any collision belonging to another location.
## A post inside a wall, or inside a fence it did not build, is unreachable however good the
## coordinates look on paper -- and that is exactly how the old cottage and church posts ended up
## on the far side of their own buildings.
func _check_posts(world: Node, anchors: Array[Vector3]) -> void:
	for index: int in JOURNEY_ORDER.size():
		var location_id: String = JOURNEY_ORDER[index]
		var anchor: Vector3 = anchors[index]
		var gap: float = absf(anchor.x) - ROAD_HALF_WIDTH
		if gap < 0.0:
			_fail("%s post stands in the road (|x| %.2f < %.2f)" % [
				location_id, absf(anchor.x), ROAD_HALF_WIDTH,
			])
		elif gap > MAX_POST_OFFSET:
			_fail("%s post is %.2f m off the road edge; too far to read as by the road" % [
				location_id, gap,
			])
		var hits: Array[String] = _bodies_at(Vector3(anchor.x, 1.0, anchor.z))
		if hits.is_empty():
			continue
		# A hit is only a fault when the geometry belongs to a *different* stop: a post may
		# legitimately stand beside its own fence.
		var foreign: Array[String] = []
		for hit: String in hits:
			if not hit.begins_with(_body_prefix(location_id)):
				foreign.append(hit)
		if not foreign.is_empty():
			_fail("%s post is inside %s" % [location_id, ", ".join(foreign)])


## 4. Nothing stands in the road. The boundary rings, crop rows and vegetation are generated on
## circles and grids that know nothing about the street, so this is the check that the corridor
## filter actually took effect.
func _check_road(world: Node, anchors: Array[Vector3]) -> void:
	var offenders: Array[String] = []
	var road_top: float = 0.0
	for node: Node in _all_nodes(world):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null:
			continue
		var name_chain: String = _name_chain(node)
		# `Backdrop` is the Stage 1 background apron: one mesh whose *node origin* sits on the
		# village centreline even though its geometry is a ring 45 m and further from the road.
		# `RidgeBands` is the Stage 2 ridge ring, same story a further step out. `Treeline` is the
		# Stage 3 forest, one MultiMesh that check 4 cannot see at all. `_check_backdrop()`,
		# `_check_ridges()` and `_check_treeline()` are what assert no one of them can touch the
		# play area. `StaticBatches` holds rendering-only merged copies of Cottage..School, whose
		# node origin is the world origin by construction while their geometry keeps the authored
		# placement. The hidden originals in those roots are still checked here.
		if name_chain.contains("Road") or name_chain.contains("Ground") \
				or name_chain.contains("Backdrop") or name_chain.contains("RidgeBands") \
				or name_chain.contains("Treeline") or name_chain.contains("StaticBatches"):
			continue
		# The learner and the two villagers stand in the street on purpose; this check is about
		# scenery that was planted there by a boundary ring.
		if name_chain.contains("Player") or name_chain.contains("NPCs"):
			continue
		var origin: Vector3 = mesh.global_position
		if absf(origin.x) >= ROAD_HALF_WIDTH:
			continue
		if origin.z > ROAD_Z_SOUTH or origin.z < ROAD_Z_NORTH:
			continue
		road_top += 1.0
		offenders.append("%s (x %.2f, z %.2f)" % [str(mesh.name), origin.x, origin.z])
	if not offenders.is_empty():
		_fail("%d mesh node(s) stand inside the road: %s" % [
			offenders.size(), ", ".join(offenders.slice(0, 8)),
		])
	print("  road clear   : %d mesh node(s) inside the %s m-wide street" % [
		int(road_top), str(ROAD_HALF_WIDTH * 2.0),
	])
	# The road surface itself has to span the journey, or a later stop sits on bare field.
	var road: Node = world.get_node_or_null("Road")
	var box: AABB = _bounds_of(road)
	print("  road span    : z %.2f .. %.2f over all %d posts" % [
		box.position.z, box.end.z, anchors.size(),
	])
	if road == null or box.size.z <= 0.0:
		_fail("no Road mesh to measure")
		return
	for index: int in anchors.size():
		if anchors[index].z > box.end.z or anchors[index].z < box.position.z:
			_fail("%s post (z %.2f) is outside the road (z %.2f .. %.2f)" % [
				JOURNEY_ORDER[index], anchors[index].z, box.position.z, box.end.z,
			])


## 5. The ground plate covers every stop. The old square stopped at z = 45 while four sites stood
## at z = 54..110, so they were built over the void.
func _check_ground(world: Node, anchors: Array[Vector3]) -> void:
	var box: AABB = _bounds_of(world.get_node_or_null("Ground"))
	if box.size == Vector3.ZERO:
		_fail("no Ground mesh to measure")
		return
	print("  ground span  : x %.1f .. %.1f, z %.1f .. %.1f" % [
		box.position.x, box.end.x, box.position.z, box.end.z,
	])
	for index: int in anchors.size():
		var a: Vector3 = anchors[index]
		if a.x < box.position.x or a.x > box.end.x or a.z < box.position.z or a.z > box.end.z:
			_fail("%s post (%.2f, %.2f) is off the ground plate" % [
				JOURNEY_ORDER[index], a.x, a.z,
			])


## 6. Nothing stands off the world. The ground is a rectangle, so anything placed past its edge is
## standing over the void -- which is what the old plate did to four of the eight sites, and what a
## scatter pass sampling the wrong bounds would do again.
##
## A mesh is a fault when its own origin is off the plate: that is the placement decision. Geometry
## that merely *reaches* past the edge is reported instead of failed, because a prop planted in the
## last half-metre of the plate is placed correctly and just has a canopy wider than the margin.
func _check_within_plate(world: Node) -> void:
	var plate: AABB = _bounds_of(world.get_node_or_null("Ground"))
	if plate.size == Vector3.ZERO:
		_fail("no Ground mesh to measure the world against")
		return
	var strands: Array[String] = []
	var overhangs: Array = []
	for node: Node in _all_nodes(world):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var chain: String = _name_chain(node)
		# `Ground` owns the plate itself; `Backdrop` owns the apron beyond it, which is *supposed*
		# to stand off the plate, `RidgeBands` owns the Stage 2 ridges beyond that, and `Treeline`
		# owns the Stage 3 forest beyond those. The exemptions are paid for in `_check_backdrop()`,
		# `_check_ridges()` and `_check_treeline()`. `StaticBatches` is a rendering-only merge of
		# already-measured authored roots, so measuring its world-origin node would be measuring
		# the merge, not the layout; the hidden originals remain subject to this check.
		if chain.contains("Ground") or chain.contains("Backdrop") \
				or chain.contains("RidgeBands") or chain.contains("Treeline") \
				or chain.contains("StaticBatches"):
			continue
		var origin: Vector3 = mesh.global_position
		if origin.x < plate.position.x or origin.x > plate.end.x \
				or origin.z < plate.position.z or origin.z > plate.end.z:
			strands.append("%s at (%.1f, %.1f)" % [chain, origin.x, origin.z])
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		var over: float = maxf(
			maxf(plate.position.x - box.position.x, box.end.x - plate.end.x),
			maxf(plate.position.z - box.position.z, box.end.z - plate.end.z)
		)
		if over > 0.0:
			overhangs.append([over, chain, box])
	if not strands.is_empty():
		_fail("%d mesh node(s) stand off the world plate: %s" % [
			strands.size(), ", ".join(strands.slice(0, 6)),
		])
	overhangs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	print("  within plate : %d mesh node(s) placed off the plate; %d overhang it, worst %+.2f m" % [
		strands.size(), overhangs.size(),
		float(overhangs[0][0]) if not overhangs.is_empty() else 0.0,
	])
	for row: Array in overhangs.slice(0, 3):
		var box: AABB = row[2]
		print("    overhang %+6.2f m  %-52s x %.1f..%.1f z %.1f..%.1f" % [
			row[0], row[1], box.position.x, box.end.x, box.position.z, box.end.z,
		])


## 7. The Stage 1 background apron. It is *allowed* to stand off the plate -- carrying land past
## the rim is its whole job -- so it is exempt from check 6, and this is what that exemption costs:
##
##   * it must build no collision at all, so it is never a walkable surface and never a blocker;
##   * the plate it hangs off must still be exactly the documented rectangle, because every marker,
##     site, ring and collider in the village was laid out against those four numbers;
##   * it must stay inside its reach and triangle budget, so "background" cannot quietly become a
##     second, unmeasured share of the world's geometry cost.
##
## The exemption is by name, here and in `_check_within_plate()` and `_check_road()`: the node chain
## has to contain `Backdrop`, and `village_world.gd` gives that name to this one subtree only. A prop
## that ever ended up under it would have to pass these checks too.
func _check_backdrop(world: Node) -> void:
	var backdrop: Node = world.get_node_or_null("Backdrop")
	if backdrop == null:
		_fail("no Backdrop subtree (the Stage 1 apron is part of the production world)")
		return
	var collisions: Array[String] = []
	var meshes: int = 0
	var triangles: int = 0
	for node: Node in _all_nodes(backdrop):
		if node is CollisionObject3D or node is CollisionShape3D:
			collisions.append("%s (%s)" % [String(node.name), node.get_class()])
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		meshes += 1
		for surface: int in mesh_instance.mesh.get_surface_count():
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface)
			if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
				triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var box: AABB = _bounds_of(backdrop)
	if box.size == Vector3.ZERO:
		_fail("Backdrop has no mesh to measure")
		return
	print("  backdrop     : x %.1f .. %.1f, z %.1f .. %.1f, y %.2f .. %.2f" % [
		box.position.x, box.end.x, box.position.z, box.end.z, box.position.y, box.end.y,
	])
	print("                 %d mesh(es), %d triangles, %d collision node(s)" % [
		meshes, triangles, collisions.size(),
	])
	if not collisions.is_empty():
		_fail("Backdrop builds collision (%s); the apron must never be walkable or block" % \
				", ".join(collisions))
	if meshes != 1:
		_fail("Backdrop is %d meshes; the apron is meant to be one surface in one draw call" % meshes)
	if triangles > BACKDROP_TRIANGLE_BUDGET:
		_fail("Backdrop is %d triangles, over its %d budget" % [triangles, BACKDROP_TRIANGLE_BUDGET])
	# The plate is what the village was laid out against: same width, same length, still on y = 0.
	var plate: AABB = _bounds_of(world.get_node_or_null("Ground"))
	var tolerance: float = 0.01
	if absf(plate.position.x + GROUND_HALF_X) > tolerance \
			or absf(plate.end.x - GROUND_HALF_X) > tolerance \
			or absf(plate.position.z - GROUND_Z_NORTH) > tolerance \
			or absf(plate.end.z - GROUND_Z_SOUTH) > tolerance:
		_fail("the ground plate changed: x %.2f .. %.2f, z %.2f .. %.2f; the apron must not move it" % [
			plate.position.x, plate.end.x, plate.position.z, plate.end.z,
		])
	else:
		print("  plate intact : x %.1f .. %.1f, z %.1f .. %.1f, unchanged by the apron" % [
			plate.position.x, plate.end.x, plate.position.z, plate.end.z,
		])
	# Reach: the apron has to cover the rim in every direction, and not sprawl past its rings.
	if not box.encloses(plate):
		_fail("the apron does not enclose the plate; a rim edge is left open")
	if box.position.x < -GROUND_HALF_X - BACKDROP_MAX_REACH \
			or box.end.x > GROUND_HALF_X + BACKDROP_MAX_REACH \
			or box.position.z < GROUND_Z_NORTH - BACKDROP_MAX_REACH \
			or box.end.z > GROUND_Z_SOUTH + BACKDROP_MAX_REACH:
		_fail("the apron reaches past %.0f m from the rim" % BACKDROP_MAX_REACH)


## 8. Stage 2's ridge bands. They are exempt from check 6 for the apron's reason -- carrying the
## land out to the horizon is the job -- and this is what the exemption costs.
##
## The join is the check that matters. Both meshes are built from the same seam loop at the same
## `APRON_STATIONS`, so ridge station `s` and apron station `s` lie on the same outward normal; that
## makes the overlap measurable rather than arguable. Ridge ring 0 must sit *inside* the apron's
## outer ring (70 m off the rim) and *below* it, which is exactly the condition under which no camera
## can find a slot of sky between meadow and ridge.
func _check_ridges(world: Node) -> void:
	var bands: Node = world.get_node_or_null("RidgeBands")
	if bands == null:
		_fail("no RidgeBands subtree (the Stage 2 ridges are part of the production world)")
		return
	var collisions: Array[String] = []
	var meshes: int = 0
	var triangles: int = 0
	var ridge_vertices: PackedVector3Array = PackedVector3Array()
	for node: Node in _all_nodes(bands):
		if node is CollisionObject3D or node is CollisionShape3D:
			collisions.append("%s (%s)" % [String(node.name), node.get_class()])
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		meshes += 1
		ridge_vertices = _vertices_of(mesh_instance)
		for surface: int in mesh_instance.mesh.get_surface_count():
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface)
			if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
				triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	var box: AABB = _bounds_of(bands)
	if box.size == Vector3.ZERO:
		_fail("RidgeBands has no mesh to measure")
		return
	print("  ridges       : x %.1f .. %.1f, z %.1f .. %.1f, y %.2f .. %.2f" % [
		box.position.x, box.end.x, box.position.z, box.end.z, box.position.y, box.end.y,
	])
	print("                 %d mesh(es), %d triangles, %d collision node(s)" % [
		meshes, triangles, collisions.size(),
	])
	if not collisions.is_empty():
		_fail("RidgeBands builds collision (%s); the ridges must never be walkable or block" % \
				", ".join(collisions))
	if meshes != 1:
		_fail("RidgeBands is %d meshes; the bands are meant to be one surface in one draw call" % \
				meshes)
	if triangles > RIDGE_TRIANGLE_BUDGET:
		_fail("RidgeBands is %d triangles, over its %d budget" % [triangles, RIDGE_TRIANGLE_BUDGET])
	if box.end.y > RIDGE_MAX_HEIGHT:
		_fail("the ridges reach y %.2f, past their %.1f m ceiling (the camera would cut them off)" % [
			box.end.y, RIDGE_MAX_HEIGHT,
		])
	if box.position.y < -0.5:
		_fail("the ridges dip to y %.2f, below the world plate" % box.position.y)
	if box.position.x < -GROUND_HALF_X - RIDGE_MAX_REACH \
			or box.end.x > GROUND_HALF_X + RIDGE_MAX_REACH \
			or box.position.z < GROUND_Z_NORTH - RIDGE_MAX_REACH \
			or box.end.z > GROUND_Z_SOUTH + RIDGE_MAX_REACH:
		_fail("the ridges reach past %.0f m from the rim" % RIDGE_MAX_REACH)
	# The join. Vertices are stored ring-major, so the apron's outer ring is its last block of
	# stations and the ridge's inner ring is its first: same station, same normal, nothing to guess.
	var apron: MeshInstance3D = world.get_node_or_null("Backdrop/Apron") as MeshInstance3D
	if apron == null:
		_fail("no Backdrop/Apron to measure the ridge join against")
		return
	var apron_vertices: PackedVector3Array = _vertices_of(apron)
	if apron_vertices.size() == 0 or ridge_vertices.size() == 0:
		_fail("cannot read the apron or ridge vertices to check the join")
		return
	if apron_vertices.size() % APRON_RINGS != 0:
		_fail("apron vertex count %d is not a whole number of %d-ring stations" % [
			apron_vertices.size(), APRON_RINGS,
		])
		return
	var stations: int = apron_vertices.size() / APRON_RINGS
	if ridge_vertices.size() % stations != 0:
		_fail("ridge vertex count %d is not a whole number of %d stations" % [
			ridge_vertices.size(), stations,
		])
		return
	var outer_start: int = stations * (APRON_RINGS - 1)
	var worst_gap: float = 0.0
	var worst_drop: float = 0.0
	var worst_station: int = 0
	var inside: int = 0
	for station: int in stations:
		var outer: Vector3 = apron_vertices[outer_start + station]
		var inner: Vector3 = ridge_vertices[station]
		var gap: float = Vector2(outer.x - inner.x, outer.z - inner.z).length()
		var drop_error: float = absf(outer.y - inner.y - RIDGE_JOIN_DROP)
		if gap > worst_gap:
			worst_gap = gap
		if drop_error > worst_drop:
			worst_drop = drop_error
			worst_station = station
		if gap > 0.0:
			inside += 1
	if inside != stations:
		_fail("%d of %d ridge stations stand at or outside their apron station" % [
			stations - inside, stations,
		])
	if absf(worst_gap - (APRON_OUTER_OFFSET - RIDGE_INNER_OFFSET)) > RIDGE_JOIN_TOLERANCE:
		_fail("ridge ring 0 is %.2f m inside the apron rim, not %.2f m" % [
			worst_gap, APRON_OUTER_OFFSET - RIDGE_INNER_OFFSET,
		])
	if worst_drop > RIDGE_JOIN_TOLERANCE:
		_fail("ridge ring 0 is not %.2f m below the apron rim everywhere (worst station %d)" % [
			RIDGE_JOIN_DROP, worst_station,
		])
	else:
		print("  ridge join   : ring 0 is %.2f m inside and %.2f m below the apron rim at all %d stations" % [
			worst_gap, RIDGE_JOIN_DROP, stations,
		])


## 9. Stage 3's distant treeline. It is a `MultiMeshInstance3D`, so it has no per-tree node for check
## 6 to measure and no `MeshInstance3D` for check 4 to find: this is where its cost and its placement
## are actually verified. Four things are asserted.
##
##   * no collision anywhere in the subtree -- the treeline is scenery, never a surface or a blocker;
##   * one batch, no more than `TREELINE_MAX_INSTANCES` instances, inside a triangle budget, so the
##     forest cannot quietly grow into a second village's worth of geometry;
##   * every instance stands at least `TREELINE_MIN_CLEARANCE` metres from the plate. That single
##     number is what keeps the road, all eight entrances, every signpost and the whole playable
##     route clear -- the nearest tree is 258 m from the closest plate edge, so no check on the road
##     or on a site's clearing could ever be reached by one;
##   * every crown stays inside the strip of sky the camera can show. A tree that tops out above the
##     top of the frame is cut off by the screen edge, which reads as a modelling error rather than
##     as distance, so the angle is measured from the *nearest* point a learner can stand on -- the
##     worst case, not the village centre -- and capped.
func _check_treeline(world: Node) -> void:
	var line: Node = world.get_node_or_null("Treeline")
	if line == null:
		_fail("no Treeline subtree (the Stage 3 distant treeline is part of the production world)")
		return
	var collisions: Array[String] = []
	var batches: Array[MultiMeshInstance3D] = []
	for node: Node in _all_nodes(line):
		if node is CollisionObject3D or node is CollisionShape3D:
			collisions.append("%s (%s)" % [String(node.name), node.get_class()])
		var batch: MultiMeshInstance3D = node as MultiMeshInstance3D
		if batch != null and batch.multimesh != null:
			batches.append(batch)
	if not collisions.is_empty():
		_fail("Treeline builds collision (%s); the forest must never be walkable or block" % \
				", ".join(collisions))
	if batches.size() != 1:
		_fail("Treeline is %d batches; the forest is meant to be one MultiMesh batch" % \
				batches.size())
		return
	var multimesh: MultiMesh = batches[0].multimesh
	var mesh: Mesh = multimesh.mesh
	if mesh == null:
		_fail("the treeline batch has no mesh")
		return
	if batches[0].cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("the treeline casts shadows; background trees stand 180 m past the plate, so the "
				+ "sun's shadow pass must not be spent on them")
	var instances: int = multimesh.instance_count
	var triangles: int = 0
	var surfaces: int = mesh.get_surface_count()
	for surface: int in surfaces:
		var arrays: Array = mesh.surface_get_arrays(surface)
		if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		else:
			triangles += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	triangles *= instances
	var plate: AABB = _bounds_of(world.get_node_or_null("Ground"))
	var tree_box: AABB = mesh.get_aabb()
	# A MultiMesh's instance buffer lives in the rendering server, and the headless driver keeps none
	# of it, so the transforms come from the world's own build table. The batch's `custom_aabb` is
	# readable here and is derived from those same transforms, so the two are cross-checked below.
	var placed: Array = world.call("treeline_instances")
	if placed.size() != instances:
		_fail("the treeline table holds %d transform(s) but the batch draws %d instance(s)" % [
			placed.size(), instances,
		])
		return
	var union: AABB = AABB()
	var lowest: float = INF
	var highest: float = -INF
	var nearest: float = INF
	var worst_angle: float = 0.0
	var malformed: int = 0
	var too_close: int = 0
	var outside: int = 0
	for index: int in instances:
		var xform: Transform3D = placed[index]
		if not _is_finite_transform(xform) or absf(xform.basis.determinant()) < 0.0001:
			malformed += 1
			continue
		var box: AABB = xform * tree_box
		union = box if index == 0 else union.merge(box)
		lowest = minf(lowest, box.position.y)
		highest = maxf(highest, box.end.y)
		var distance: float = _plan_distance(box.get_center().x, box.get_center().z, plate)
		nearest = minf(nearest, distance)
		if distance < TREELINE_MIN_CLEARANCE:
			too_close += 1
		var angle: float = rad_to_deg(atan2(
			maxf(box.end.y - CAMERA_EYE_HEIGHT, 0.0), maxf(distance, 0.001)
		))
		worst_angle = maxf(worst_angle, angle)
		# The trunk foot has to stand in the plain's own band of heights. A base at y = 0 would be a
		# tree sunk into the meadow; a base above the plain's table would be one floating over it.
		if box.position.y < TREELINE_BASE_MIN or box.position.y > TREELINE_BASE_MAX:
			outside += 1
	# The box the batch is actually culled by, against the union of the table it was built from. They
	# are the same numbers, so this is the check that the published table still describes the batch.
	var culling: AABB = batches[0].custom_aabb
	if not culling.grow(0.02).encloses(union) or not union.grow(0.02).encloses(culling):
		_fail("the treeline's culling box and its instance table disagree")
	print("  treeline     : x %.1f .. %.1f, z %.1f .. %.1f, y %.2f .. %.2f" % [
		union.position.x, union.end.x, union.position.z, union.end.z,
		union.position.y, union.end.y,
	])
	print("                 %d instance(s) of one %d-triangle mesh (%d surface(s)) = %d triangles, "
			% [instances, triangles / maxi(instances, 1), surfaces, triangles]
			+ "%d batch node(s)" % batches.size())
	if instances > TREELINE_MAX_INSTANCES:
		_fail("Treeline has %d instances, over its %d budget" % [
			instances, TREELINE_MAX_INSTANCES,
		])
	if triangles > TREELINE_TRIANGLE_BUDGET:
		_fail("Treeline is %d triangles, over its %d budget" % [
			triangles, TREELINE_TRIANGLE_BUDGET,
		])
	var per_tree: int = triangles / maxi(instances, 1)
	if per_tree > TREELINE_MAX_TRIANGLES_PER_INSTANCE:
		_fail("the treeline tree is %d triangles, over its %d limit; Stage 4A draws the pine's "
				% [per_tree, TREELINE_MAX_TRIANGLES_PER_INSTANCE]
				+ "crown surface alone, so a re-staged asset has fallen back to the whole mesh")
	if union.position.x < -GROUND_HALF_X - TREELINE_MAX_REACH \
			or union.end.x > GROUND_HALF_X + TREELINE_MAX_REACH \
			or union.position.z < GROUND_Z_NORTH - TREELINE_MAX_REACH \
			or union.end.z > GROUND_Z_SOUTH + TREELINE_MAX_REACH:
		_fail("the treeline reaches past %.0f m from the rim" % TREELINE_MAX_REACH)
	if malformed > 0:
		_fail("%d treeline instance(s) have a non-finite or degenerate transform" % malformed)
	if too_close > 0:
		_fail("%d treeline instance(s) stand within %.0f m of the plate (worst %.1f m)" % [
			too_close, TREELINE_MIN_CLEARANCE, nearest,
		])
	if outside > 0:
		_fail("%d treeline instance(s) have a trunk foot outside y %.1f .. %.1f" % [
			outside, TREELINE_BASE_MIN, TREELINE_BASE_MAX,
		])
	if worst_angle > TREELINE_MAX_TOP_DEGREES:
		_fail("a treeline crown tops out %.2f degrees above the horizon; the frame gives it 3.4" % \
				worst_angle)
	print("                 %.1f m clear of the plate at the nearest; trunk feet y %.2f .. %.2f; "
			% [nearest, lowest, highest]
			+ "tallest crown %.2f degrees above the horizon (limit %.1f)" % [
				worst_angle, TREELINE_MAX_TOP_DEGREES,
			])


## Horizontal gap between a point and a rectangle, in metres. Zero inside it. The treeline check uses
## this rather than the distance to the plate's centre, because what matters is how close a tree can
## come to the learner's own ground, not to the middle of the map.
func _plan_distance(x: float, z: float, plate: AABB) -> float:
	var dx: float = maxf(maxf(plate.position.x - x, x - plate.end.x), 0.0)
	var dz: float = maxf(maxf(plate.position.z - z, z - plate.end.z), 0.0)
	return sqrt(dx * dx + dz * dz)


func _is_finite_transform(xform: Transform3D) -> bool:
	return xform.origin.is_finite() and xform.basis.x.is_finite() \
		and xform.basis.y.is_finite() and xform.basis.z.is_finite()


## One mesh instance's first-surface vertices, in the node's own space. The backdrop meshes are all
## built at the world origin, so local and world coordinates are the same here.
func _vertices_of(mesh_instance: MeshInstance3D) -> PackedVector3Array:
	if mesh_instance == null or mesh_instance.mesh == null:
		return PackedVector3Array()
	if mesh_instance.mesh.get_surface_count() == 0:
		return PackedVector3Array()
	var arrays: Array = mesh_instance.mesh.surface_get_arrays(0)
	if arrays.size() <= Mesh.ARRAY_VERTEX or arrays[Mesh.ARRAY_VERTEX] == null:
		return PackedVector3Array()
	return arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array


## 10. The instanced meadow grass. It is one `MultiMeshInstance3D`, so checks 4 and 6 cannot see its
## 500 instances: this is where the batch's own cost and every instance's placement are measured.
## The rules mirror `_meadow_grass_allowed()` in `village_world.gd`: inside the plate, clear of the
## asphalt/shoulder/curb, site clearings, marker anchors and the spawn, with no collision and no
## shadow casting. The transform table comes from the world because the headless driver keeps no
## MultiMesh instance buffer.
func _check_meadow_grass(world: Node, anchors: Array[Vector3]) -> void:
	var root: Node = world.get_node_or_null("MeadowGrass")
	if root == null:
		_fail("no MeadowGrass subtree (the instanced meadow layer is part of the production world)")
		return
	var collisions: Array[String] = []
	var batches: Array[MultiMeshInstance3D] = []
	for node: Node in _all_nodes(root):
		if node is CollisionObject3D or node is CollisionShape3D:
			collisions.append("%s (%s)" % [String(node.name), node.get_class()])
		var batch: MultiMeshInstance3D = node as MultiMeshInstance3D
		if batch != null and batch.multimesh != null:
			batches.append(batch)
	if not collisions.is_empty():
		_fail("MeadowGrass builds collision (%s); every tuft must be decorative" % \
				", ".join(collisions))
	if batches.size() != 1:
		_fail("MeadowGrass is %d batches; the meadow is meant to be one MultiMesh batch" % \
				batches.size())
		return
	var batch: MultiMeshInstance3D = batches[0]
	if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		_fail("the meadow grass casts shadows; real-time shadows must stay disabled")
	var multimesh: MultiMesh = batch.multimesh
	var mesh: Mesh = multimesh.mesh
	if mesh == null:
		_fail("the meadow-grass batch has no mesh")
		return
	var per_instance: int = 0
	for surface: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface)
		if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
			per_instance += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		elif arrays.size() > 0 and arrays[Mesh.ARRAY_VERTEX] != null:
			per_instance += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var instances: int = multimesh.instance_count
	var triangles: int = per_instance * instances
	var placed_value: Variant = world.call("meadow_grass_instances")
	if not placed_value is Array:
		_fail("the world does not expose its meadow-grass transform table")
		return
	var placed: Array = placed_value as Array
	if placed.size() != instances:
		_fail("the meadow-grass table holds %d transform(s) but the batch draws %d instance(s)" % [
			placed.size(), instances,
		])
		return
	var union: AABB = AABB()
	var lowest: float = INF
	var highest: float = -INF
	var malformed: int = 0
	var floating: int = 0
	var off_plate: int = 0
	var on_road: int = 0
	var in_site: int = 0
	var at_marker: int = 0
	var at_spawn: int = 0
	for index: int in instances:
		var xform: Transform3D = placed[index] as Transform3D
		if not _is_finite_transform(xform) or absf(xform.basis.determinant()) < 0.0001:
			malformed += 1
			continue
		var box: AABB = xform * mesh.get_aabb()
		union = box if index == 0 else union.merge(box)
		lowest = minf(lowest, box.position.y)
		highest = maxf(highest, box.end.y)
		if box.position.y > 0.05:
			floating += 1
		var origin: Vector3 = xform.origin
		if origin.x < -GROUND_HALF_X + MEADOW_GRASS_PLATE_INSET \
				or origin.x > GROUND_HALF_X - MEADOW_GRASS_PLATE_INSET \
				or origin.z < GROUND_Z_NORTH + MEADOW_GRASS_PLATE_INSET \
				or origin.z > GROUND_Z_SOUTH - MEADOW_GRASS_PLATE_INSET:
			off_plate += 1
		if origin.z > ROAD_Z_NORTH - 1.0 and origin.z < ROAD_Z_SOUTH + 1.0 \
				and absf(origin.x) < MEADOW_GRASS_ROAD_MARGIN:
			on_road += 1
		var flat: Vector2 = Vector2(origin.x, origin.z)
		for site: int in SITE_CLEARING_POINTS.size():
			if SITE_CLEARING_RADII[site] > 0.0 \
					and flat.distance_to(SITE_CLEARING_POINTS[site]) < SITE_CLEARING_RADII[site]:
				in_site += 1
		for anchor: Vector3 in anchors:
			if flat.distance_to(Vector2(anchor.x, anchor.z)) < MEADOW_GRASS_MARKER_CLEAR:
				at_marker += 1
		if flat.distance_to(Vector2(0.0, PLAYER_SPAWN_Z)) < MEADOW_GRASS_SPAWN_CLEAR:
			at_spawn += 1
	if instances > 0:
		var culling: AABB = batch.custom_aabb
		if not culling.grow(0.02).encloses(union) or not union.grow(0.02).encloses(culling):
			_fail("the meadow-grass culling box and its instance table disagree")
		print("  meadow grass : %d instance(s) of one %d-triangle mesh = %d triangles, 1 batch" % [
			instances, per_instance, triangles,
		])
		print("                 x %.1f .. %.1f, z %.1f .. %.1f, y %.2f .. %.2f, %d collision node(s)" % [
			union.position.x, union.end.x, union.position.z, union.end.z,
			lowest, highest, collisions.size(),
		])
	else:
		_fail("the meadow-grass batch draws no instances")
	if instances > MEADOW_GRASS_MAX_INSTANCES:
		_fail("the meadow grass has %d instances, over its %d budget" % [
			instances, MEADOW_GRASS_MAX_INSTANCES,
		])
	if triangles > MEADOW_GRASS_TRIANGLE_BUDGET:
		_fail("the meadow grass is %d triangles, over its %d budget" % [
			triangles, MEADOW_GRASS_TRIANGLE_BUDGET,
		])
	if malformed > 0:
		_fail("%d meadow-grass instance(s) have a non-finite or degenerate transform" % malformed)
	if floating > 0:
		_fail("%d meadow-grass instance(s) float above the plate" % floating)
	if off_plate > 0:
		_fail("%d meadow-grass instance(s) stand off the ground plate" % off_plate)
	if on_road > 0:
		_fail("%d meadow-grass instance(s) stand in the road or its shoulders" % on_road)
	if in_site > 0:
		_fail("%d meadow-grass instance(s) stand inside a site clearing" % in_site)
	if at_marker > 0:
		_fail("%d meadow-grass instance(s) stand on a marker ring or post" % at_marker)
	if at_spawn > 0:
		_fail("%d meadow-grass instance(s) stand on the player spawn" % at_spawn)


## 10. Solid nature collision. The kit's trees and rocks are mesh-only scenes, so the scatter and the
## three boundary rings have to add a collider themselves. This check holds that batch to the things
## that matter for play: one linked shape per solid instance, no shape on decorative vegetation, no
## trunk or rock floating, nothing covering a signpost, the spawn or any painted centimetre of the
## 7 m road, and a measured shape that encloses the visible stone or the lower trunk vertices.
func _check_solid_nature(world: Node, anchors: Array[Vector3]) -> void:
	var body: StaticBody3D = world.get_node_or_null("NatureCollision") as StaticBody3D
	if body == null:
		_fail("no NatureCollision body (solid trees and rocks would be walk-through)")
		return
	if body.collision_layer != 1:
		_fail("NatureCollision is on layer %d, not the player's world layer 1" % body.collision_layer)
	var player: CharacterBody3D = world.get_node_or_null("Player") as CharacterBody3D
	if player != null and (player.collision_mask & body.collision_layer) == 0:
		_fail("the player's collision mask does not include the nature body")
	var shapes: int = 0
	var trees: int = 0
	var rocks: int = 0
	var road_hits: int = 0
	var road_nudges: int = 0
	var min_tree_coverage: float = 100.0
	var measured_trees: int = 0
	var seen_sources: Dictionary = {}
	for child: Node in body.get_children():
		var collider: CollisionShape3D = child as CollisionShape3D
		if collider == null:
			_fail("NatureCollision child '%s' is not a CollisionShape3D" % child.name)
			continue
		shapes += 1
		var kind: String = str(collider.get_meta("nature_kind", ""))
		if kind == "tree_trunk":
			trees += 1
			var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
			if capsule == null:
				_fail("%s is a tree trunk but not a capsule" % collider.name)
			elif capsule.radius > 1.80 or capsule.height > 5.0 or capsule.height < capsule.radius * 2.0:
				_fail("%s has a crown-sized or degenerate capsule (r %.2f, h %.2f)" % [
					collider.name, capsule.radius, capsule.height,
				])
		elif kind == "rock":
			rocks += 1
			var box: BoxShape3D = collider.shape as BoxShape3D
			if box == null:
				_fail("%s is a rock but not a box" % collider.name)
			elif box.size.x > 7.0 or box.size.y > 7.0 or box.size.z > 7.0:
				_fail("%s has a building-sized rock box (%s)" % [collider.name, str(box.size)])
		else:
			_fail("%s has unknown nature kind '%s'" % [collider.name, kind])
		var source_path: String = str(collider.get_meta("source_path", ""))
		if source_path.is_empty():
			_fail("%s does not name its source instance" % collider.name)
			continue
		if seen_sources.has(source_path):
			_fail("%s is a second collider for %s" % [collider.name, source_path])
		seen_sources[source_path] = true
		var source: Node3D = world.get_node_or_null(source_path) as Node3D
		if source == null:
			_fail("%s points at a missing source %s" % [collider.name, source_path])
			continue
		var linked_path: Variant = source.get_meta("nature_collider_path", null)
		var linked: CollisionShape3D = null
		if linked_path is NodePath:
			linked = world.get_node_or_null(linked_path) as CollisionShape3D
		if linked != collider:
			_fail("%s and its source %s do not link back to each other" % [collider.name, source_path])
		var world_box: AABB = _shape_aabb(collider)
		if world_box.position.y > 0.10:
			_fail("%s floats %.2f m above the plate" % [collider.name, world_box.position.y])
		if world_box.end.y < 0.40:
			_fail("%s is only %.2f m tall and would not stop the avatar" % [
				collider.name, world_box.end.y - world_box.position.y,
			])
		if kind == "rock":
			var mesh_box: AABB = _bounds_of(source)
			if mesh_box.size == Vector3.ZERO:
				_fail("%s has no measurable visible rock" % collider.name)
			elif not world_box.grow(0.05).encloses(mesh_box):
				_fail("%s does not cover the visible rock (%s vs %s)" % [
					collider.name, str(world_box), str(mesh_box),
				])
		elif kind == "tree_trunk":
			var coverage: float = _trunk_vertex_coverage(source, collider)
			if coverage < 0.0:
				_fail("%s has no measurable low trunk vertices" % collider.name)
			else:
				min_tree_coverage = minf(min_tree_coverage, coverage)
				measured_trees += 1
				if coverage < 95.0:
					_fail("%s covers only %.1f%% of the low trunk vertices (minimum 95%%)" % [
						collider.name, coverage,
					])
		if _blocks_road(world_box):
			road_hits += 1
			_fail("%s (from %s) enters the painted asphalt" % [collider.name, source_path])
		if source.has_meta("nature_road_shift") or collider.has_meta("nature_road_shift"):
			road_nudges += 1
			if not source.has_meta("nature_road_shift") or not collider.has_meta("nature_road_shift"):
				_fail("%s and its source do not record the same road-edge shift" % collider.name)
			elif float(source.get_meta("nature_road_shift")) <= 0.0:
				_fail("%s records a non-positive road-edge shift" % collider.name)
		for index: int in anchors.size():
			var anchor: Vector3 = anchors[index]
			if world_box.has_point(Vector3(anchor.x, 0.90, anchor.z)):
				_fail("%s covers the %s signpost" % [collider.name, JOURNEY_ORDER[index]])
		if world_box.has_point(Vector3(0.0, 0.90, PLAYER_SPAWN_Z)):
			_fail("%s covers the player spawn" % collider.name)
	if shapes != body.get_child_count():
		_fail("NatureCollision has %d non-shape children" % (body.get_child_count() - shapes))
	if trees == 0:
		_fail("NatureCollision has no tree trunk shapes")
	if rocks == 0:
		_fail("NatureCollision has no rock shapes")
	if shapes != seen_sources.size():
		_fail("%d shape(s) but only %d unique source instance(s)" % [shapes, seen_sources.size()])
	if road_nudges != 1:
		_fail("expected exactly one road-edge placement nudge, found %d" % road_nudges)
	if measured_trees != trees:
		_fail("%d tree shape(s) but only %d had measurable trunk vertices" % [
			trees, measured_trees,
		])

	var missing: int = 0
	var decorative_colliders: int = 0
	var expected_total: int = 0
	for entry: Dictionary in SOLID_ROOTS:
		var root_name: String = str(entry["name"])
		var include_rocks: bool = bool(entry["rocks"])
		var root: Node3D = world.get_node_or_null(root_name) as Node3D
		if root == null:
			_fail("solid-nature root %s is missing" % root_name)
			continue
		var expected: int = 0
		for child: Node in root.get_children():
			var node: Node3D = child as Node3D
			if node == null:
				continue
			var file: String = node.scene_file_path.get_file()
			var is_tree: bool = SOLID_TREE_FILES.has(file)
			var is_rock: bool = include_rocks and SOLID_ROCK_FILES.has(file)
			if is_tree or is_rock:
				expected += 1
				if not node.has_meta("nature_collider_path"):
					missing += 1
					_fail("%s child %s (%s) has no collider" % [root_name, node.name, file])
			elif DECORATIVE_FILES.has(file):
				if node.has_meta("nature_collider_path"):
					decorative_colliders += 1
					_fail("%s child %s (%s) is decorative but has a collider" % [
						root_name, node.name, file,
					])
		expected_total += expected
		print("  nature %-13s: %2d solid instance(s)" % [root_name, expected])
	if expected_total != shapes:
		_fail("%d solid instances but %d collider shape(s)" % [expected_total, shapes])
	if missing > 0:
		_fail("%d solid tree/rock instance(s) have no collider" % missing)
	if decorative_colliders > 0:
		_fail("%d decorative nature instance(s) have a collider" % decorative_colliders)
	print("  nature collision: %d shape(s) = %d tree(s) + %d rock(s), %d decorative collider(s), %d asphalt hit(s), %d road nudge(s), min trunk coverage %.1f%%" % [
		shapes, trees, rocks, decorative_colliders, road_hits, road_nudges, min_tree_coverage,
	])


## World-space AABB of a collision shape. The shapes used by the nature batch are capsules and
## boxes; the other primitives are covered so a later change of shape does not silently skip a check.
func _shape_aabb(collider: CollisionShape3D) -> AABB:
	var local: AABB = AABB()
	if collider.shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = collider.shape as CapsuleShape3D
		var radius: float = capsule.radius
		local = AABB(
			Vector3(-radius, -capsule.height * 0.5, -radius),
			Vector3(radius * 2.0, capsule.height, radius * 2.0)
		)
	elif collider.shape is BoxShape3D:
		var box: BoxShape3D = collider.shape as BoxShape3D
		local = AABB(-box.size * 0.5, box.size)
	elif collider.shape is CylinderShape3D:
		var cylinder: CylinderShape3D = collider.shape as CylinderShape3D
		local = AABB(
			Vector3(-cylinder.radius, -cylinder.height * 0.5, -cylinder.radius),
			Vector3(cylinder.radius * 2.0, cylinder.height, cylinder.radius * 2.0)
		)
	elif collider.shape is SphereShape3D:
		var sphere: SphereShape3D = collider.shape as SphereShape3D
		local = AABB(
			Vector3.ONE * -sphere.radius, Vector3.ONE * sphere.radius * 2.0
		)
	return collider.global_transform * local


func _blocks_road(box: AABB) -> bool:
	if box.end.y < 0.10 or box.position.y > 1.80:
		return false
	if box.end.z < ROAD_Z_NORTH or box.position.z > ROAD_Z_SOUTH:
		return false
	return box.position.x < ROAD_HALF_WIDTH and box.end.x > -ROAD_HALF_WIDTH


## A cheap complexity reading for the low-end Android target: node and triangle counts for the
## whole world, so a layout pass that quietly tripled the scenery would show up here.
##
## `MultiMeshInstance3D` is not a `MeshInstance3D` -- it derives from `GeometryInstance3D` -- so the
## cast below misses Stage 3's forest entirely. Its cost is counted separately, once per instance,
## which is what makes the treeline's share of the world total visible in this one line.
func _check_weight(world: Node) -> void:
	var nodes: int = 0
	var meshes: int = 0
	var triangles: int = 0
	for node: Node in _all_nodes(world):
		nodes += 1
		var batch: MultiMeshInstance3D = node as MultiMeshInstance3D
		if batch != null and batch.multimesh != null and batch.multimesh.mesh != null:
			meshes += 1
			var per_instance: int = 0
			var batch_mesh: Mesh = batch.multimesh.mesh
			for surface: int in batch_mesh.get_surface_count():
				var arrays: Array = batch_mesh.surface_get_arrays(surface)
				if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
					per_instance += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				elif arrays.size() > 0 and arrays[Mesh.ARRAY_VERTEX] != null:
					per_instance += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			triangles += per_instance * batch.multimesh.instance_count
			continue
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		meshes += 1
		for surface: int in mesh_instance.mesh.get_surface_count():
			var arrays: Array = mesh_instance.mesh.surface_get_arrays(surface)
			if arrays.size() > 0 and arrays[Mesh.ARRAY_INDEX] != null:
				triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			elif arrays.size() > 0 and arrays[Mesh.ARRAY_VERTEX] != null:
				triangles += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	print("  weight       : %d nodes, %d meshes, %d triangles" % [nodes, meshes, triangles])


## Which StaticBody3D owns a location's geometry, so a probe hit can be attributed. The bodies are
## named `<Site>Body` in `village_world.gd`; the Road stop builds none of its own.
func _body_prefix(location_id: String) -> String:
	match location_id:
		"home": return "CottageBody"
		"church": return "ChurchBody"
		"sari_sari_store": return "StoreBody"
		"farm": return "FarmBody"
		"gymnasium": return "GymnasiumBody"
		"libuacan_cold_spring": return "ColdSpringBody"
		"school": return "SchoolBody"
	return "no site builds a body for this stop"


func _bodies_at(point: Vector3) -> Array[String]:
	var out: Array[String] = []
	if _space == null:
		return out
	var params: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	params.position = point
	params.collide_with_areas = false
	params.collide_with_bodies = true
	params.collision_mask = 0xFFFFFFFF
	for hit: Dictionary in _space.intersect_point(params, 16):
		var node: Node = hit.get("collider") as Node
		out.append(str(node.name) if node != null else "?")
	return out


func _fail(message: String) -> void:
	_failures += 1
	print("  FAIL         : %s" % message)


func _all_nodes(node: Node) -> Array[Node]:
	var out: Array[Node] = [node]
	for child: Node in node.get_children():
		out.append_array(_all_nodes(child))
	return out


## The node's own name plus every ancestor's, so a mesh can be excluded by the container it lives
## under ("Ground" owns "GroundMesh") rather than by its own name alone.
func _name_chain(node: Node) -> String:
	var parts: Array[String] = []
	var current: Node = node
	while current != null:
		parts.append(String(current.name))
		current = current.get_parent()
	return "/".join(parts)


func _bounds_of(node: Node) -> AABB:
	if node == null:
		return AABB()
	var union: AABB = AABB()
	var first: bool = true
	for candidate: Node in _all_nodes(node):
		var mesh_instance: MeshInstance3D = candidate as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
		if first:
			union = box
			first = false
		else:
			union = union.merge(box)
	return union


## The first mesh in a nature instance. The imported kit scenes have one; the helper exists so the
## coverage check uses the same surface the renderer does rather than trusting the collider alone.
func _first_mesh(node: Node) -> MeshInstance3D:
	for candidate: Node in _all_nodes(node):
		var mesh: MeshInstance3D = candidate as MeshInstance3D
		if mesh != null and mesh.mesh != null:
			return mesh
	return null


## Percentage of a tree's visible vertices between y = 0.35 and 1.8 m that fall inside its trunk
## capsule. That band is the part of the tree a standing Grade 3 learner can actually walk into;
## the crown above it is deliberately not covered. Returns -1 when there is nothing to measure.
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
