extends SceneTree
## Reports the as-built Libuacan Cold Spring reconstruction, against measured numbers.
##
##   Godot.exe --headless --path <project> --script res://scripts/tools/verify_cold_spring.gd
##
## What the reconstruction claims, and what is measured here:
##   * the basin is substantially larger than the old 4 m circular pool (target 2-2.5x the old
##     water-sheet area) and its shoreline is irregular, not a circle;
##   * the basin is deeper at the north-west source pocket than at the centre, and the centre is
##     deep enough to swim;
##   * the outflow stream is present, connected to the basin, and carries its own water sheet;
##   * concrete steps, the wooden pedestrian bridge, two picnic sets and a modest changing hut
##     are built, plus the timber shelter;
##   * the paved walk stays clear of the water and of every stone;
##   * vegetation uses MultiMesh ground cover and mature trees carry collision.
##
## Nothing here touches the marker, the route, the interaction range or the location data: the
## marker anchor is checked as an unchanged value so a future edit to this site is caught if it
## moves it. Exit code is 0 only when every check passes.

const SCENE_PATH: String = "res://scenes/gameplay/VillageWorld.tscn"
const LOCATION_ID: String = "libuacan_cold_spring"
const SITE_CENTER: Vector3 = Vector3(-11.0, 0.0, -118.0)
const MARKER_ANCHOR: Vector3 = Vector3(-4.5, 0.0, -118.0)
const OLD_WATER_AREA: float = PI * 4.0 * 4.0
const WATER_TOP: float = 0.06
const WALK_OFFSET_X: float = 5.4
const WALK_HALF_WIDTH: float = 1.0
const WALK_TILES: int = 10
const POST_HEIGHT: float = 3.0
const ROOF_SKIRT_MIN: float = 2.4
const TREE_FILES: Array[String] = ["CommonTree_1.gltf", "CommonTree_3.gltf"]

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
	for frame: int in 12:
		await process_frame
	var site: Node3D = world.get_node_or_null("ColdSpring") as Node3D
	if site == null:
		print("VERIFY: no ColdSpring node; nothing to measure.")
		quit(1)
		return
	_check_marker(world)
	_check_landform(site)
	_check_cave(site)
	_check_water(site)
	_check_volume(site)
	_check_stream(site)
	_check_supports(site)
	_check_stones_and_walk(site)
	_check_vegetation(site)
	_check_shelter(site)
	print("")
	print("COLD SPRING RECONSTRUCTION RESULT: %s (%d checks, %d failed)" % [
		"PASS" if _failed == 0 else "FAIL", _checks, _failed,
	])
	quit(0 if _failed == 0 else 1)


func _check_marker(world: Node) -> void:
	print("=== Marker and site body (unchanged) ===")
	var anchor: Variant = world.call("marker_anchor", LOCATION_ID)
	_check("marker anchor is still (-4.50, 0.00, -118.00)",
		anchor is Vector3 and (anchor as Vector3).is_equal_approx(MARKER_ANCHOR),
		str(anchor))
	_check("ColdSpringBody still present", world.get_node_or_null("ColdSpring/ColdSpringBody") != null, "")


func _check_landform(site: Node3D) -> void:
	print("")
	print("=== Sloping natural landform ===")
	var highest: float = 0.0
	var highest_at: Vector2 = Vector2.ZERO
	var total: float = 0.0
	var samples: int = 0
	for angle_index: int in 32:
		var angle: float = TAU * float(angle_index) / 32.0
		for radius: float in [9.0, 12.0, 15.0, 18.0, 20.5]:
			var local: Vector2 = Vector2(cos(angle) * radius, sin(angle) * radius)
			var relief: float = WaterVolume3D.ground_relief_local(local.x, local.y)
			total += relief
			samples += 1
			if relief > highest:
				highest = relief
				highest_at = local
	_check("the forest ground rises well above the spring", highest >= 2.0,
		"peak %.2f m at (%.1f, %.1f)" % [highest, highest_at.x, highest_at.y])
	var average_ring: float = total / maxf(float(samples), 1.0)
	_check("the terrain has a real sloping bowl, not a flat plane", average_ring >= 0.65,
		"mean relief %.2f m over the forest ring" % average_ring)
	var north_bank: float = WaterVolume3D.ground_relief_local(-1.0, -15.0)
	var west_bank: float = WaterVolume3D.ground_relief_local(-19.0, -2.0)
	var south_bank: float = WaterVolume3D.ground_relief_local(-14.0, 12.0)
	_check("north, west and south banks are visibly raised",
		north_bank >= 1.0 and west_bank >= 1.0 and south_bank >= 0.8,
		"N %.2f m, W %.2f m, S %.2f m" % [north_bank, west_bank, south_bank])
	var east_walk: float = WaterVolume3D.ground_relief_local(5.4, 0.0)
	var east_steps: float = WaterVolume3D.ground_relief_local(4.0, -3.0)
	_check("the east access walk and steps stay low and usable",
		east_walk < 0.20 and east_steps < 0.20,
		"walk %.2f m, steps %.2f m" % [east_walk, east_steps])
	var pooled: MeshInstance3D = site.get_node_or_null("SpringPool") as MeshInstance3D
	if pooled != null:
		var box: AABB = _world_aabb(pooled)
		_check("the terrain mesh itself carries the raised banks", box.end.y >= 2.0,
			"apron top y %.2f" % box.end.y)


func _check_cave(site: Node3D) -> void:
	print("")
	print("=== Submerged source cave ===")
	var cave: Node3D = site.get_node_or_null("CaveSource") as Node3D
	_check("the source cave is built as part of the spring", cave != null, "CaveSource")
	if cave == null:
		return
	var interior: MeshInstance3D = cave.get_node_or_null("CaveMouthInterior") as MeshInstance3D
	_check("a dark recessed interior sits below the waterline",
		interior != null and interior.global_position.y < WATER_TOP,
		"interior y %.2f (water %.2f)" % [
			interior.global_position.y if interior != null else 0.0, WATER_TOP,
		])
	if interior != null:
		var material: StandardMaterial3D = interior.material_override as StandardMaterial3D
		_check("the cave interior is dark, not a painted decal",
			material != null and material.albedo_color.get_luminance() < 0.06,
			"luminance %.3f" % (material.albedo_color.get_luminance() if material != null else 9.0))
	var overhang: Node3D = cave.get_node_or_null("CaveRockOverhang") as Node3D
	_check("a rock overhang partly submerges over the opening", overhang != null, "CaveRockOverhang")
	if overhang != null:
		var box: AABB = _world_aabb(overhang)
		_check("the overhang lip is below the water and its back rises above",
			box.position.y < WATER_TOP and box.end.y > WATER_TOP + 0.35,
			"overhang y %.2f .. %.2f" % [box.position.y, box.end.y])
	var rock_parts: int = 0
	for child: Node in cave.get_children():
		if str(child.name).begins_with("CaveRock"):
			rock_parts += 1
	_check("natural rock formations surround the opening", rock_parts >= 4,
		"%d cave rock pieces" % rock_parts)
	var volume: WaterVolume3D = site.get_node_or_null("WaterVolume") as WaterVolume3D
	if volume != null:
		var source: Vector3 = SITE_CENTER + Vector3(
			WaterVolume3D.SOURCE_LOCAL.x, 0.0, WaterVolume3D.SOURCE_LOCAL.y
		)
		var source_depth: float = volume.depth_at(source)
		var centre_depth: float = volume.depth_at(SITE_CENTER)
		_check("the source opening is much deeper than the main swim area",
			source_depth > centre_depth + 1.0,
			"source %.2f m vs centre %.2f m" % [source_depth, centre_depth])


func _check_water(site: Node3D) -> void:
	print("")
	print("=== Basin and water ===")
	var pool: MeshInstance3D = site.get_node_or_null("SpringPool") as MeshInstance3D
	if pool == null:
		_check("SpringPool exists", false, "no node")
		return
	var mesh: ArrayMesh = pool.mesh as ArrayMesh
	_check("the bed is a built mesh", mesh != null and mesh.get_surface_count() == 1,
		"1 surface" if mesh != null else "not ArrayMesh")
	var box: AABB = _world_aabb(pool)
	_check("the basin is cut into the ground deep enough to swim",
		box.size.y >= 2.0, "bed spans y %.2f .. %.2f (%.2f m)" % [
			box.position.y, box.end.y, box.size.y,
		])
	_check("the deepest point reaches the source pocket depth",
		box.position.y <= -WaterVolume3D.SOURCE_DEPTH + 0.25,
		"lowest bed y %.2f (source depth %.2f m)" % [box.position.y, WaterVolume3D.SOURCE_DEPTH])
	var material: StandardMaterial3D = pool.material_override as StandardMaterial3D
	_check("pool bed is opaque and vertex-coloured",
		material != null and material.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
			and material.vertex_color_use_as_albedo, "")

	var surface: MeshInstance3D = site.get_node_or_null("SpringWater") as MeshInstance3D
	_check("the basin water sheet exists", surface != null, "SpringWater")
	if surface != null:
		var shader_material: ShaderMaterial = surface.material_override as ShaderMaterial
		_check("the water sheet is animated by its shader",
			shader_material != null and shader_material.shader != null
				and shader_material.shader.resource_path == "res://resources/water/spring_water.gdshader",
			"production spring shader")
		_check("the shader uses the UV depth ramp for the irregular basin",
			shader_material != null and float(shader_material.get_shader_parameter("use_uv_depth")) > 0.5,
			"use_uv_depth=1")
		var water_box: AABB = _world_aabb(surface)
		_check("the water sheet sits just above the bank",
			absf(water_box.get_center().y - WATER_TOP) < 0.05,
			"sheet y %.3f" % water_box.get_center().y)
		var pool_area: float = _mesh_xz_area(surface.mesh)
		var stream: MeshInstance3D = site.get_node_or_null("SpringStreamWater") as MeshInstance3D
		var stream_area: float = _mesh_xz_area(stream.mesh) if stream != null else 0.0
		var total_ratio: float = (pool_area + stream_area) / OLD_WATER_AREA
		print("  water area: basin %.1f m2 + stream %.1f m2 = %.1f m2 (old %.1f m2, %.2fx)" % [
			pool_area, stream_area, pool_area + stream_area, OLD_WATER_AREA, total_ratio,
		])
		_check("water surface area is 2-2.5x the old circular pool",
			total_ratio >= 2.0 and total_ratio <= 2.5, "%.2fx" % total_ratio)
		_check("the basin alone is at least 2x the old water surface",
			pool_area / OLD_WATER_AREA >= 2.0, "%.2fx" % (pool_area / OLD_WATER_AREA))
		var aspect: float = water_box.size.z / maxf(water_box.size.x, 0.001)
		_check("the water sheet is elongated, not circular", aspect >= 1.15,
			"%.2f m x %.2f m (z/x %.2f)" % [water_box.size.x, water_box.size.z, aspect])

	# Shoreline radius varies strongly with angle: no perfect circle.
	var min_radius: float = INF
	var max_radius: float = 0.0
	for index: int in 32:
		var radius: float = WaterVolume3D.shore_radius_at(TAU * float(index) / 32.0)
		min_radius = minf(min_radius, radius)
		max_radius = maxf(max_radius, radius)
	_check("shoreline radius varies strongly (irregular shoreline)",
		max_radius / maxf(min_radius, 0.001) >= 1.40,
		"radius %.2f .. %.2f m (ratio %.2f)" % [min_radius, max_radius, max_radius / min_radius])

	var basin: CollisionShape3D = site.get_node("ColdSpringBody").get_node_or_null("BasinCollider") as CollisionShape3D
	_check("the basin collides as the bowl it is drawn as",
		basin != null and basin.shape is ConcavePolygonShape3D,
		"%d triangles" % (((basin.shape as ConcavePolygonShape3D).get_faces().size() / 3) if basin != null else 0))
	var safety_floor: CollisionShape3D = site.get_node("ColdSpringBody").get_node_or_null("BasinFloor") as CollisionShape3D
	var floor_top: float = -INF
	if safety_floor != null and safety_floor.shape is BoxShape3D:
		floor_top = safety_floor.position.y + (safety_floor.shape as BoxShape3D).size.y * 0.5
	_check("a safe bottom boundary sits under the deepest bed",
		floor_top < SITE_CENTER.y - WaterVolume3D.SOURCE_DEPTH,
		"floor top y %.2f" % floor_top)


func _check_volume(site: Node3D) -> void:
	print("")
	print("=== Water volume and depth profile ===")
	var volume: Node = site.get_node_or_null("WaterVolume")
	_check("the spring registers a water volume",
		volume != null and volume.is_in_group("water_volume"), "WaterVolume")
	if volume == null:
		return
	var water: WaterVolume3D = volume as WaterVolume3D
	if water == null:
		_check("the volume is a WaterVolume3D", false, "wrong script")
		return
	_check("the volume's surface matches the sheet",
		absf(water.surface_y - WATER_TOP) < 0.01, "surface y %.3f" % water.surface_y)
	var centre: Vector3 = SITE_CENTER
	var source: Vector3 = SITE_CENTER + Vector3(
		WaterVolume3D.SOURCE_LOCAL.x, 0.0, WaterVolume3D.SOURCE_LOCAL.y
	)
	var centre_depth: float = water.depth_at(centre)
	var source_depth: float = water.depth_at(source)
	_check("the middle of the basin is deep enough to swim",
		water.is_deep_at(centre) and centre_depth > WaterVolume3D.SWIM_DEPTH + 0.3,
		"depth %.2f m at the centre" % centre_depth)
	_check("the north-west source pocket is distinctly deeper than the centre",
		source_depth > centre_depth + 0.4,
		"source %.2f m vs centre %.2f m" % [source_depth, centre_depth])
	var bank: Vector3 = SITE_CENTER + Vector3(4.0, 0.0, 0.0)
	_check("the east bank is shallow enough to wade in",
		water.depth_at(bank) > 0.02 and water.depth_at(bank) < 0.6
			and not water.is_deep_at(bank),
		"depth %.2f m at 4.0 m east" % water.depth_at(bank))
	_check("the float line sits inside the water column at the centre",
		water.float_feet_y() > water.bed_at(centre) + 0.05,
		"feet float %.2f m above the floor" % (water.float_feet_y() - water.bed_at(centre)))


func _check_stream(site: Node3D) -> void:
	print("")
	print("=== Outflow stream and wooden bridge ===")
	var stream_surface: MeshInstance3D = site.get_node_or_null("SpringStreamWater") as MeshInstance3D
	_check("the stream has its own water sheet", stream_surface != null, "SpringStreamWater")
	if stream_surface != null:
		_check("the stream sheet shares the production spring shader",
			stream_surface.material_override is ShaderMaterial
				and stream_surface.material_override == site.get_node("SpringWater").material_override,
			"")
	var volume: WaterVolume3D = site.get_node_or_null("WaterVolume") as WaterVolume3D
	if volume != null:
		var mouth: Vector3 = SITE_CENTER + Vector3(-6.8, 0.0, 0.4)
		var mid: Vector3 = SITE_CENTER + Vector3(-10.8, 0.0, 1.12)
		var far: Vector3 = SITE_CENTER + Vector3(-14.8, 0.0, 2.6)
		_check("the stream is joined to the basin at its mouth",
			volume.contains_xz(mouth) and volume.depth_at(mouth) > 0.05,
			"depth %.2f m" % volume.depth_at(mouth))
		_check("the stream carries water across the bridge",
			volume.contains_xz(mid) and volume.depth_at(mid) > 0.05,
			"depth %.2f m at local (-10.8, 1.12)" % volume.depth_at(mid))
		_check("the stream runs out to the west bank",
			volume.contains_xz(far) and volume.depth_at(far) > 0.01,
			"depth %.2f m at local (-14.8, 2.6)" % volume.depth_at(far))
	# Bridge meshes.
	var bridge_nodes: int = 0
	var planks: int = 0
	for child: Node in site.get_children():
		var name: String = str(child.name)
		if name.begins_with("SpringBridge"):
			bridge_nodes += 1
			if name.begins_with("SpringBridgePlank"):
				planks += 1
	_check("the wooden pedestrian bridge is built with planks and rails",
		bridge_nodes >= 14 and planks == 7, "%d bridge pieces, %d planks" % [bridge_nodes, planks])


func _check_supports(site: Node3D) -> void:
	print("")
	print("=== Concrete steps, picnic sets and changing hut ===")
	var steps: int = 0
	var kerbs: int = 0
	for child: Node in site.get_children():
		var name: String = str(child.name)
		if name.begins_with("SpringStepKerb"):
			kerbs += 1
		elif name.begins_with("SpringStep"):
			steps += 1
	_check("concrete steps lead down into the water", steps >= 4, "%d treads" % steps)
	_check("the steps have side kerbs", kerbs >= 2, "%d kerbs" % kerbs)
	var tops: int = 0
	var benches: int = 0
	for child: Node in site.get_children():
		var name: String = str(child.name)
		if not name.begins_with("Picnic"):
			continue
		if name.ends_with("Top"):
			tops += 1
		elif name.contains("Bench") and not name.contains("BenchLeg"):
			benches += 1
	_check("two picnic tables are placed", tops == 2, "%d tables" % tops)
	_check("the picnic tables carry benches", benches >= 4, "%d benches" % benches)
	var walls: int = 0
	for child: Node in site.get_children():
		if str(child.name).begins_with("ChangingWall"):
			walls += 1
	_check("the modest changing hut is built", walls >= 3, "%d metal wall panels" % walls)


func _check_stones_and_walk(site: Node3D) -> void:
	print("")
	print("=== Stones, colliders and paved walk ===")
	var stones: Array[Node3D] = _pieces(site, "Rock_Medium")
	_check("natural rim stones and bank boulders are placed", stones.size() >= 14,
		"%d rock instances" % stones.size())
	var widest_scale: float = 0.0
	for stone: Node3D in stones:
		widest_scale = maxf(widest_scale, maxf(stone.scale.x, maxf(stone.scale.y, stone.scale.z)))
	_check("stones are scaled down natural pieces",
		widest_scale <= 0.72, "largest scale %.2f" % widest_scale)
	var oversized: int = 0
	for child: Node in site.get_node("ColdSpringBody").get_children():
		var shape_node: CollisionShape3D = child as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			continue
		if shape_node.name == "BasinFloor":
			continue
		var effective: float = (shape_node.shape as BoxShape3D).size.x * shape_node.transform.basis.get_scale().x
		if effective > 2.6:
			oversized += 1
	_check("every site collider is proportionate", oversized == 0, "%d oversized" % oversized)

	var tiles: Array[Node3D] = _pieces(site, "Floor_UnevenBrick")
	_check("the paved walk is laid", tiles.size() == WALK_TILES, "%d tiles" % tiles.size())
	var off_line: float = 0.0
	for tile: Node3D in tiles:
		off_line = maxf(off_line, absf(_world_aabb(tile).get_center().x - (SITE_CENTER.x + WALK_OFFSET_X)))
	_check("every tile is on the walk's line", off_line < 0.01, "worst offset %.3f m" % off_line)
	var walk_west: float = SITE_CENTER.x + WALK_OFFSET_X - WALK_HALF_WIDTH
	var surface: MeshInstance3D = site.get_node_or_null("SpringWater") as MeshInstance3D
	if surface != null:
		var box: AABB = _world_aabb(surface)
		_check("the walk clears the water",
			walk_west - box.end.x >= 0.2,
			"%.2f m between water's east edge (x %.2f) and the walk (x %.2f)" % [
				walk_west - box.end.x, box.end.x, walk_west,
			])
	var intruding: int = 0
	for stone: Node3D in stones:
		var box: AABB = _world_aabb(stone)
		if box.end.x > walk_west - 0.1 and box.position.x < walk_west + WALK_HALF_WIDTH * 2.0:
			intruding += 1
	_check("no stone stands on or overhangs the walk", intruding == 0,
		"%d stones intersect it" % intruding)


func _check_vegetation(site: Node3D) -> void:
	print("")
	print("=== Vegetation ===")
	var multimesh_nodes: int = 0
	var instances: int = 0
	for child: Node in site.get_children():
		var batch: MultiMeshInstance3D = child as MultiMeshInstance3D
		if batch != null and batch.multimesh != null:
			multimesh_nodes += 1
			instances += batch.multimesh.instance_count
	_check("bank ground cover uses MultiMesh instances", multimesh_nodes >= 3,
		"%d batches, %d instances" % [multimesh_nodes, instances])
	var trees: int = 0
	for child: Node3D in site.get_children():
		var instance: Node3D = child as Node3D
		if instance == null:
			continue
		var file: String = instance.scene_file_path.get_file()
		if TREE_FILES.has(file) and instance.has_meta("nature_collider_path"):
			trees += 1
	_check("mature trees are planted and carry trunk collision", trees >= 4,
		"%d colliding trees" % trees)


func _check_shelter(site: Node3D) -> void:
	print("")
	print("=== Timber shelter ===")
	var posts: Array[Node3D] = _pieces(site, "Corner_Exterior_Wood")
	_check("four timber posts", posts.size() == 4, "%d found" % posts.size())
	var ground_offset: float = WaterVolume3D.ground_relief_local(0.5, 11.8)
	var worst_top: float = 0.0
	for post: Node3D in posts:
		worst_top = maxf(
			worst_top, absf(_world_aabb(post).end.y - (ground_offset + POST_HEIGHT))
		)
	_check("posts reach the eave line", worst_top < 0.03,
		"top off by %.3f m (terrace y %.2f)" % [worst_top, ground_offset])
	var roofs: Array[Node3D] = _pieces(site, "Roof_RoundTiles_4x4")
	_check("the shelter has its 4 x 4 roof", roofs.size() == 1, "%d found" % roofs.size())
	var deck: Array[Node3D] = _pieces(site, "Floor_WoodLight")
	_check("the deck is four tiles", deck.size() == 4, "%d found" % deck.size())
	if not roofs.is_empty() and not deck.is_empty():
		var roof_box: AABB = _world_aabb(roofs[0])
		var deck_box: AABB = _world_aabb(deck[0])
		for tile: Node3D in deck:
			deck_box = deck_box.merge(_world_aabb(tile))
		_check("the deck is centred under the roof",
			absf(deck_box.get_center().x - roof_box.get_center().x) < 0.05
				and absf(deck_box.get_center().z - roof_box.get_center().z) < 0.05,
			"off by (%.3f, %.3f) m" % [
				deck_box.get_center().x - roof_box.get_center().x,
				deck_box.get_center().z - roof_box.get_center().z,
			])
		_check("the roof's eave line is above head height and below the ridge",
			roof_box.position.y >= ground_offset + ROOF_SKIRT_MIN - 0.02
				and roof_box.end.y > ground_offset + POST_HEIGHT + 1.0,
			"roof y %.2f .. %.2f" % [roof_box.position.y, roof_box.end.y])


func _check(name: String, ok: bool, detail: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %-58s %s" % ["PASS" if ok else "FAIL", name, detail])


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


func _mesh_xz_area(mesh: Mesh) -> float:
	if mesh == null:
		return 0.0
	var total: float = 0.0
	for surface_index: int in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		if arrays.is_empty():
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array \
			if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if indices.is_empty():
			for index: int in vertices.size() / 3:
				total += _tri_area_xz(vertices[index * 3], vertices[index * 3 + 1], vertices[index * 3 + 2])
		else:
			for index: int in indices.size() / 3:
				total += _tri_area_xz(
					vertices[indices[index * 3]], vertices[indices[index * 3 + 1]],
					vertices[indices[index * 3 + 2]]
				)
	return total


func _tri_area_xz(a: Vector3, b: Vector3, c: Vector3) -> float:
	return 0.5 * absf((b.x - a.x) * (c.z - a.z) - (c.x - a.x) * (b.z - a.z))


## Direct children of the site that belong to the named model file stem, or every Node3D child
## when the stem is empty.
func _pieces(site: Node3D, stem: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in site.get_children():
		var instance: Node3D = child as Node3D
		if instance == null or instance is MultiMeshInstance3D:
			continue
		# The cave group holds its own rock cluster; it is checked by `_check_cave`, not as a
		# single scatter stone (its container scale is 1.0).
		if str(instance.name) == "CaveSource":
			continue
		if stem.is_empty():
			if not instance.scene_file_path.is_empty():
				out.append(instance)
			continue
		for visual: Node in ModelLibrary.collect_nodes_of_class(instance, "MeshInstance3D"):
			var mesh: Mesh = (visual as MeshInstance3D).mesh
			if mesh != null and mesh.resource_path.contains(stem):
				out.append(instance)
				break
	return out
