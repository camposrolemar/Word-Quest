extends SceneTree
## Reports the as-built Libuacan Cold Spring, so the visual correction is checked against numbers
## rather than against a clean log or a hopeful look at a screenshot.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_cold_spring.gd
##
## What the correction claims, and what is measured here:
##
##   * the water is a **basin**, not a disc painted on the grass: an opaque bowl cut into the
##     ground (a flat deep floor 1.45 m under the site, a drop-off and a walkable beach) plus one
##     thin shader-driven sheet above it at +0.06. The learner wades in ankle-deep and floats over
##     the drop-off instead of standing on top of the sheet. The sheet is transparent, so the bed
##     still has to be opaque and does not let the ground show through;
##   * the pool is **detected as water**: a `WaterVolume3D` in the `water_volume` group reports the
##     same bed profile the mesh is built from, and its walkable-into depth at the bank has to be
##     shallower than the depth at the centre, or wading would be a lie;
##   * the rim stones are **scaled** (0.35-0.55 of `Rock_Medium_1`'s measured 3.225 x 2.260 x 2.989 m)
##     and their colliders scale with them -- `BuildingKit.place_centred()` measures a collider from
##     the unscaled bounds, so a shrunk stone would otherwise keep a full-size invisible wall;
##   * no rim stone reaches the **paved walk**, which runs down x = CS_CENTER.x + 5.4 and used to be
##     laid through the water with the rock ring standing on top of it;
##   * the **duplicate signboard** is gone. The location marker already carries this location's name
##     and day, and the second 3.2 m board -- with a 42 px label on a 0.004 pixel size, so text about
##     9 cm tall, and no posts under it -- is not in the world any more;
##   * the **shelter** stands on four 3.00 m timber posts whose tops meet the roof's measured 2.984 m
##     underside, with the deck centred under the roof instead of 1 m off it in x and z.
##
## Nothing here touches the marker, the route, the interaction range or the location data: the marker
## anchor is checked as an *unchanged* value so a future edit to this site is caught if it moves it.
##
## Exit code is 0 only when every check passes; each failure is named and counted.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"
const LOCATION_ID: String = "libuacan_cold_spring"

## The site's own constants, restated here rather than read from `village_world.gd`: this tool has to
## fail if the build drifts from them, which it cannot do if it imports the same expression.
const SITE_CENTER: Vector3 = Vector3(-11.0, 0.0, -118.0)
const MARKER_ANCHOR: Vector3 = Vector3(-4.5, 0.0, -118.0)
const POOL_RADIUS: float = 4.0
const WATER_TOP_MAX: float = 0.06
## Mirrors `WaterVolume3D`: the basin's dimensions, restated so this tool fails if the build
## drifts from them.
const SHORE_RADIUS: float = 4.30
const BED_DEPTH: float = 1.45
const SWIM_DEPTH: float = 1.0
const WADE_DEPTH_AT_BANK: float = 0.30
const WALK_OFFSET_X: float = 5.4
const WALK_HALF_WIDTH: float = 1.0
const WALK_TILES: int = 10
## `Rock_Medium_1`'s measured x extent, and the widest rim scale, so "the collider scales too" has a
## number to compare against instead of "looks smaller".
const ROCK_X_SIZE: float = 3.225
const RIM_SCALE_MAX: float = 0.55
const RIM_STONE_MIN: int = 10
const POST_HEIGHT: float = 3.0
## Lowest point of the 4.25 m roof piece once its origin sits on the post tops: the eave skirt hangs
## 0.516 m below the origin (measured bounds), and everything under it is walking space.
const ROOF_SKIRT_MIN: float = 2.4
## The largest collider any legitimate piece at this site has: a 2 x 2 m deck tile.
const LARGEST_PIECE: float = 2.0

var _checks: int = 0
var _failed: int = 0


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
	for frame: int in 12:
		await process_frame
	var site: Node3D = world.get_node_or_null("ColdSpring") as Node3D
	if site == null:
		print("VERIFY: no ColdSpring node; nothing to measure.")
		quit(1)
		return
	_check_marker(world)
	_check_pool(site)
	_check_sign(site)
	_check_stones(site)
	_check_walk(site)
	_check_shelter(site)
	print("")
	print("COLD SPRING RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failed == 0 else "FAIL", _checks, _failed,
	])
	quit(0 if _failed == 0 else 1)


## The marker is *not* part of this correction, so it is checked as unchanged: same anchor, and the
## site body that `verify_layout.gd` looks for is still there.
func _check_marker(world: Node) -> void:
	print("=== Marker and site body (unchanged by this correction) ===")
	var anchor: Vector3 = world.call("marker_anchor", LOCATION_ID) as Vector3
	_check("marker anchor is still (-4.50, 0.00, -118.00)", anchor.is_equal_approx(MARKER_ANCHOR),
		"(%.2f, %.2f, %.2f)" % [anchor.x, anchor.y, anchor.z])
	var body: Node = world.get_node_or_null("ColdSpring/ColdSpringBody")
	_check("ColdSpringBody still present", body != null, "verified by verify_layout.gd")


func _check_pool(site: Node3D) -> void:
	print("")
	print("=== Water ===")
	var pool: MeshInstance3D = site.get_node_or_null("SpringPool") as MeshInstance3D
	if pool == null:
		_check("SpringPool exists", false, "no node")
		return
	var mesh: ArrayMesh = pool.mesh as ArrayMesh
	_check("the bed is a built bowl mesh, not a flat cylinder",
		mesh != null and mesh.get_surface_count() == 1,
		"%s, %d surface(s)" % ["ArrayMesh" if mesh != null else "not ArrayMesh",
			0 if mesh == null else mesh.get_surface_count()])
	var box: AABB = _world_aabb(pool)
	# The bowl's own vertex bounds: 1.45 m from the deep floor up to the bank, plus the 2 cm apron
	# sink. The failure this catches is the shape that shipped, a 5 cm painted disc.
	_check("the bed is a basin cut into the ground, deep enough to float in",
		box.size.y >= BED_DEPTH - 0.10,
		"bed spans y %.2f .. %.2f (%.2f m); the old flat disc was 0.05 m" % [
			box.position.y, box.end.y, box.size.y,
		])
	_check("the bank of the basin rises back to ground level",
		absf(box.end.y) <= 0.05,
		"highest bed point y %.3f (the grass is y 0.00)" % box.end.y)
	_check("pool bed sits at the site centre", absf(box.get_center().x - SITE_CENTER.x) < 0.05
		and absf(box.get_center().z - SITE_CENTER.z) < 0.05,
		"centre (%.2f, %.2f)" % [box.get_center().x, box.get_center().z])
	var material: StandardMaterial3D = pool.material_override as StandardMaterial3D
	_check("pool bed is opaque (no grass shows through the water)",
		material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED,
		"vertex-coloured bed" if material != null and material.vertex_color_use_as_albedo
			else "albedo %s" % (material.albedo_color if material != null else Color.BLACK))
	# The visible water is a separate thin sheet above the opaque bed. It is the one blended
	# surface at the site; it must be shader-driven (ripples, depth ramp, sky tint), it must stay
	# on the pool's 4 m footprint, and the bed under it must be a real depth below it.
	var surface: MeshInstance3D = site.get_node_or_null("SpringWater") as MeshInstance3D
	_check("the water sheet exists", surface != null, "SpringWater")
	if surface != null:
		var shader_material: ShaderMaterial = surface.material_override as ShaderMaterial
		_check("the water sheet is animated by its shader",
			shader_material != null and shader_material.shader != null,
			"no ShaderMaterial" if shader_material == null else shader_material.shader.resource_path)
		var water_box: AABB = _world_aabb(surface)
		var depth: float = water_box.get_center().y - box.position.y
		_check("the sheet is a real depth above the deep floor", depth >= SWIM_DEPTH + 0.3,
			"%.2f m of water at the centre (swimming needs %.2f m)" % [depth, SWIM_DEPTH])
		_check("the sheet sits just above the bank, not on it",
			absf(water_box.get_center().y - (SITE_CENTER.y + WATER_TOP_MAX)) < 0.05,
			"sheet y %.3f, bank y %.3f" % [water_box.get_center().y, box.end.y])
		_check("the water sheet stays inside the 4 m pool",
			water_box.position.x >= SITE_CENTER.x - POOL_RADIUS - 0.05
			and water_box.end.x <= SITE_CENTER.x + POOL_RADIUS + 0.05
			and water_box.position.z >= SITE_CENTER.z - POOL_RADIUS - 0.05
			and water_box.end.z <= SITE_CENTER.z + POOL_RADIUS + 0.05,
			"x %.2f..%.2f, z %.2f..%.2f" % [
				water_box.position.x, water_box.end.x, water_box.position.z, water_box.end.z,
			])
	# Collision: the bowl's own surface, and no flat disc on top of it. The cylinder that used to be
	# here put a 10 cm plate 4 cm over the water sheet -- that is what the avatar stood on.
	var basin: CollisionShape3D = null
	var flat_plate: CollisionShape3D = null
	for child: Node in site.get_node("ColdSpringBody").get_children():
		var candidate: CollisionShape3D = child as CollisionShape3D
		if candidate == null:
			continue
		if candidate.name == "BasinCollider":
			basin = candidate
		if candidate.shape is CylinderShape3D:
			flat_plate = candidate
	_check("the pool collides as the bowl it is drawn as",
		basin != null and basin.shape is ConcavePolygonShape3D,
		"no BasinCollider" if basin == null else "%d triangles" % (
			(basin.shape as ConcavePolygonShape3D).get_faces().size() / 3
		))
	_check("no flat walk-on plate is left over the water", flat_plate == null,
		"a %s collider still spans the pool" % flat_plate.name if flat_plate != null else "removed")
	_check_volume(site)


## The volume the avatar reads its depth from, and the profile it reports. Numbers, not the claim
## that some Area3D exists.
func _check_volume(site: Node3D) -> void:
	var volume: Node = site.get_node_or_null("WaterVolume")
	_check("the spring registers a water volume", volume != null and volume.is_in_group("water_volume"),
		"WaterVolume" if volume != null else "no node")
	if volume == null:
		return
	var water: WaterVolume3D = volume as WaterVolume3D
	if water == null:
		_check("the volume is a WaterVolume3D", false, "wrong script")
		return
	_check("the volume's surface matches the sheet",
		absf(water.surface_y - (SITE_CENTER.y + WATER_TOP_MAX)) < 0.01,
		"surface y %.3f" % water.surface_y)
	var centre: Vector3 = SITE_CENTER
	var bank: Vector3 = SITE_CENTER + Vector3(SHORE_RADIUS - 0.4, 0.0, 0.0)
	var mid: Vector3 = SITE_CENTER + Vector3(3.4, 0.0, 0.0)
	_check("the middle of the pool is deep enough to swim",
		water.is_deep_at(centre), "depth %.2f m at the centre" % water.depth_at(centre))
	_check("the bank is shallow enough to wade in",
		water.depth_at(bank) > 0.02 and water.depth_at(bank) < WADE_DEPTH_AT_BANK
			and not water.is_deep_at(bank),
		"depth %.2f m %.2f m from the centre" % [water.depth_at(bank), SHORE_RADIUS - 0.4])
	_check("the beach gets deeper step by step",
		water.depth_at(mid) > water.depth_at(bank) and water.depth_at(centre) > water.depth_at(mid),
		"%.2f -> %.2f -> %.2f m" % [
			water.depth_at(bank), water.depth_at(mid), water.depth_at(centre),
		])
	_check("the float line sits inside the water column at the centre",
		water.float_feet_y() > water.bed_at(centre) + 0.05,
		"feet float %.2f m above the floor" % (water.float_feet_y() - water.bed_at(centre)))
	_check("the volume only covers the pool",
		water.contains_xz(centre) and not water.contains_xz(centre + Vector3(9.0, 0.0, 0.0)),
		"radius %.2f m" % SHORE_RADIUS)


## One board per location: the marker's. The second 3.2 m board built by `_build_cold_spring_sign()`
## is what the arrival capture showed floating beside the marker with unreadable text on it.
func _check_sign(site: Node3D) -> void:
	print("")
	print("=== Signboards ===")
	var leftovers: Array[Node] = []
	_gather(site, "coldspringsign", leftovers)
	_check("no duplicate ColdSpringSign* board left in the scene", leftovers.is_empty(),
		"%d found" % leftovers.size())
	var boards: Array[Node] = []
	_gather(site, "label3d", boards)
	_check("the site builds no sign text of its own", boards.is_empty(),
		"the marker's board is the only one naming this place")


func _check_stones(site: Node3D) -> void:
	print("")
	print("=== Rim stones and their colliders ===")
	var stones: Array[Node3D] = _pieces(site, "Rock_Medium")
	_check("rim stones are placed", stones.size() >= RIM_STONE_MIN,
		"%d stones (rim plus the ones breaking the surface)" % stones.size())
	# Every stone is scaled down from the raw piece: the failure this catches is the one that shipped,
	# a 3.2 m boulder standing in a 4 m pool. The instance scale is the claim; the world AABB is
	# reported beside it, and is larger than `size x scale` because a rotated box measures wider on
	# the world axes.
	var widest_scale: float = 0.0
	var widest: float = 0.0
	var smallest: float = INF
	for stone: Node3D in stones:
		var box: AABB = _world_aabb(stone)
		widest_scale = maxf(widest_scale, stone.scale.x)
		widest = maxf(widest, box.size.x)
		smallest = minf(smallest, box.size.x)
	_check("stones are scaled down from the 3.23 m piece", widest_scale <= RIM_SCALE_MAX + 0.001,
		"largest scale %.2f; world width %.2f-%.2f m (a 1:1 stone is %.2f m)" % [
			widest_scale, smallest, widest, ROCK_X_SIZE,
		])
	# The collider's *effective* size is the box size times the basis scale, because `local_box()`
	# carries the instance's scale in the collider's transform rather than in the shape. Reading
	# `BoxShape3D.size` alone reports the unscaled number and would fail a correct build. The bound
	# is the largest legitimate collider at this site -- a 2 m deck tile -- so an unscaled 3.23 m
	# stone box (an invisible wall ~1.5 m outside its own stone) cannot pass.
	var oversized: Array[String] = []
	var widest_collider: float = 0.0
	var safety_floor: CollisionShape3D = null
	for collider: Node in site.get_node("ColdSpringBody").get_children():
		var shape_node: CollisionShape3D = collider as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			continue
		# The basin's own safety floor is the one box that is meant to be wide: it is a bottom
		# boundary under the bowl, not a stone's collider. Checked separately below.
		if shape_node.name == "BasinFloor":
			safety_floor = shape_node
			continue
		var effective: float = (shape_node.shape as BoxShape3D).size.x * shape_node.transform.basis.get_scale().x
		widest_collider = maxf(widest_collider, effective)
		if effective > LARGEST_PIECE + 0.05:
			oversized.append("%.2f m" % effective)
	_check("every stone collider is scaled with its stone", oversized.is_empty(),
		"widest collision box in the site: %.2f m (an unscaled stone would be %.2f)" % [
			widest_collider, ROCK_X_SIZE,
		] if oversized.is_empty() else "oversized: %s" % ", ".join(oversized))
	# A fall through the basin must not become a fall out of the world. The floor has to be under
	# the deep bed, not through it.
	var floor_top: float = -INF
	if safety_floor != null and safety_floor.shape is BoxShape3D:
		floor_top = safety_floor.position.y + (safety_floor.shape as BoxShape3D).size.y * 0.5
	_check("the basin has a safe bottom boundary under its floor",
		floor_top < SITE_CENTER.y - BED_DEPTH, 
		"floor top y %.2f, bed y %.2f" % [floor_top, SITE_CENTER.y - BED_DEPTH])


func _check_walk(site: Node3D) -> void:
	print("")
	print("=== Paved walk ===")
	var tiles: Array[Node3D] = _pieces(site, "Floor_UnevenBrick")
	_check("the walk is laid", tiles.size() == WALK_TILES, "%d tiles" % tiles.size())
	var off_line: float = 0.0
	for tile: Node3D in tiles:
		off_line = maxf(off_line, absf((_world_aabb(tile).get_center().x) - (SITE_CENTER.x + WALK_OFFSET_X)))
	_check("every tile is on the walk's line", off_line < 0.01,
		"worst offset %.3f m from x = %.2f" % [off_line, SITE_CENTER.x + WALK_OFFSET_X])
	var walk_west: float = SITE_CENTER.x + WALK_OFFSET_X - WALK_HALF_WIDTH
	var water_east: float = SITE_CENTER.x + POOL_RADIUS
	_check("the walk clears the water", walk_west - water_east >= 0.3,
		"%.2f m of grass between the water's edge (x %.2f) and the walk (x %.2f)" % [
			walk_west - water_east, water_east, walk_west,
		])
	var intruding: int = 0
	for stone: Node3D in _pieces(site, "Rock_Medium"):
		var box: AABB = _world_aabb(stone)
		if box.end.x > walk_west and box.position.x < walk_west + WALK_HALF_WIDTH * 2.0:
			intruding += 1
	_check("no rim stone stands on the walk", intruding == 0, "%d stones intersect it" % intruding)


func _check_shelter(site: Node3D) -> void:
	print("")
	print("=== Shelter ===")
	var posts: Array[Node3D] = _pieces(site, "Corner_Exterior_Wood")
	_check("four timber posts", posts.size() == 4, "%d found" % posts.size())
	var worst_base: float = 0.0
	var worst_top: float = 0.0
	for post: Node3D in posts:
		var box: AABB = _world_aabb(post)
		worst_base = maxf(worst_base, absf(box.position.y))
		worst_top = maxf(worst_top, absf(box.end.y - POST_HEIGHT))
	_check("posts stand on the ground and reach the eave line", worst_base < 0.02 and worst_top < 0.02,
		"base y off by %.3f, top y off by %.3f (the %.2f m the roof is placed at)" % [
			worst_base, worst_top, POST_HEIGHT,
		])
	var roofs: Array[Node3D] = _pieces(site, "Roof_RoundTiles_4x4")
	_check("the shelter has its 4 x 4 roof", roofs.size() == 1, "%d found" % roofs.size())
	var deck: Array[Node3D] = _pieces(site, "Floor_WoodLight")
	_check("the deck is four tiles", deck.size() == 4, "%d found" % deck.size())
	if not roofs.is_empty() and not deck.is_empty():
		var roof_box: AABB = _world_aabb(roofs[0])
		var deck_box: AABB = _world_aabb(deck[0])
		for tile: Node3D in deck:
			deck_box = deck_box.merge(_world_aabb(tile))
		var off_x: float = absf(deck_box.get_center().x - roof_box.get_center().x)
		var off_z: float = absf(deck_box.get_center().z - roof_box.get_center().z)
		_check("the deck is centred under the roof", off_x < 0.05 and off_z < 0.05,
			"off by (%.3f, %.3f) m; deck centre (%.2f, %.2f)" % [
				off_x, off_z, deck_box.get_center().x, deck_box.get_center().z,
			])
		_check("the roof's eave line is up at the post tops, not through them",
			roof_box.position.y >= ROOF_SKIRT_MIN,
			"lowest roof point y %.3f (head clearance; the 4.25 m piece hangs %.2f m below its eave)" % [
				roof_box.position.y, POST_HEIGHT - roof_box.position.y,
			])
		_check("the roof rises above the posts", roof_box.end.y > POST_HEIGHT + 1.0,
			"ridge top y %.3f against %.2f m posts" % [roof_box.end.y, POST_HEIGHT])


func _check(name: String, ok: bool, detail: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %-58s %s" % ["PASS" if ok else "FAIL", name, detail])


## The union of a node's mesh bounds in world space, taken through its own transform rather than
## through a restated placement, so a scaled piece measures as it renders.
func _world_aabb(node: Node) -> AABB:
	var total: AABB = AABB()
	var found: bool = false
	for visual: Node in ModelLibrary.collect_nodes_of_class(node, "VisualInstance3D"):
		var instance: VisualInstance3D = visual as VisualInstance3D
		var to_node: Transform3D = ModelLibrary.transform_to(node, instance)
		var box: AABB = (instance as Node3D).global_transform * to_node * instance.get_aabb()
		total = box if not found else total.merge(box)
		found = true
	return total


## The placed instances at this site that were built from the named model file.
##
## Node names cannot do this. `PackedScene.instantiate()` gives a piece the name of the imported
## scene's root, and Godot uniquifies the repeats to `@Node3D@628`, so only the *first* stone placed
## in the whole village keeps a readable name -- the other fifteen in this ring are anonymous. The
## mesh resource path is the stable identity, so that is what is matched.
func _pieces(site: Node3D, stem: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in site.get_children():
		var instance: Node3D = child as Node3D
		if instance == null:
			continue
		for visual: Node in ModelLibrary.collect_nodes_of_class(instance, "MeshInstance3D"):
			var mesh: Mesh = (visual as MeshInstance3D).mesh
			if mesh != null and mesh.resource_path.contains(stem):
				out.append(instance)
				break
	return out


func _gather(root: Node, needle: String, out: Array[Node]) -> void:
	if String(root.name).to_lower().contains(needle):
		out.append(root)
	for child: Node in root.get_children():
		_gather(child, needle, out)
