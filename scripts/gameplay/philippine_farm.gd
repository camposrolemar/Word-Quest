class_name PhilippineFarm
extends RefCounted
## The Philippine provincial diversified farm at `SITE_FARM`, west of the street.
##
## Replaces the old generic flower plantation (rows of `plant` / `flower_group` /
## `clover` / `grass_tall` on dark wood tiles) with a Caraga-region diversified farm
## organised into coherent agricultural zones, following the crops of PSA Caraga /
## DA-SAAD Surigao del Sur profiles and PNS/BAFS 238:2018 coconut intercropping:
##
##   * Vegetable garden (SW): raised eggplant, tomato, chili and okra/pechay beds,
##     a bamboo trellis of bitter gourd + string beans, and a squash patch.
##   * Root crops (NW-west): sweet potato ground cover, cassava, and gabi/taro on a
##     wet patch fed by an irrigation channel, on soil ridges.
##   * Fruit orchard (NE, around the barn): mango, papaya, calamansi, rambutan,
##     lanzones and jackfruit, each with its own silhouette and fruit placement.
##   * Traditional farm (NW core): a coconut row, banana clusters, a corn block,
##     pineapple rows and an open nipa shelter -- the coconut-intercropping layout.
##   * Infrastructure: bamboo perimeter fence with a road-side gate, dirt paths,
##     irrigation channels, water drums, a wooden cart, harvest baskets, tools
##     and a compost corner.
##
## The barn, its door colliders, the farm apron, the marker, the camera and the
## player controller are untouched and are built by `VillageWorld._setup_farm()`
## before this builder runs. Everything here is procedural low-poly primitives on
## shared meshes and shared flat materials, so the world's `StaticMeshBatcher`
## merges the whole farm into a handful of draw calls exactly as it does the kit
## buildings. Only tree trunks, the fence, the shelter, the cart and the drums
## carry collision (on the farm body); crops are walk-through decoration, the
## same rule the old flower rows followed.
##
## Plot, in offsets from the farm centre (-13, 0, -76): the fence rectangle spans
## x[-25.0, +6.5] by z[-13.0, +18.5]. The east-west dirt path follows the marker
## row (z = centre.z + 3.6) from the road gate to the west fence; the north-south
## path at x = centre.x - 6.5 joins every zone. All positions below are derived
## from those offsets, so the farm follows `SITE_FARM` if it ever moves.
##
## One pre-existing scatter prop stands inside the new garden: the seeded `Props`
## plant at centre + (-18.62, +16.31). The okra/pechay bed leaves a one-plant gap
## for it and the squash patch grows around it, so no crop geometry intersects it.
##
## Every crop instance is tagged with educational metadata (`crop_id`,
## `filipino_name`, `english_name`, `crop_category`, `edible_part`) drawn from
## `CROP_DATA` below, so a future phase can make crops tappable without touching
## the builders. No gameplay reads the tags yet.

const FENCE_X0: float = -25.0
const FENCE_X1: float = 6.5
const FENCE_Z0: float = -13.0
const FENCE_Z1: float = 18.5
const PATH_EW_Z: float = 3.6
const PATH_NS_X: float = -6.5
const GATE_HALF: float = 1.5
const FARM_SEED: int = 20261024

## Educational crop metadata, keyed by the id every builder tags its pivot with.
## Filipino names follow the Caraga/Mindanao forms (balinghoy, lansones, langka).
const CROP_DATA: Dictionary = {
	"eggplant": {"filipino": "talong", "english": "Eggplant", "category": "Vegetable", "edible": "Fruit"},
	"tomato": {"filipino": "kamatis", "english": "Tomato", "category": "Vegetable", "edible": "Fruit"},
	"chili": {"filipino": "sili", "english": "Chili", "category": "Vegetable", "edible": "Fruit"},
	"okra": {"filipino": "okra", "english": "Okra", "category": "Vegetable", "edible": "Fruit (immature pod)"},
	"pechay": {"filipino": "pechay", "english": "Pechay", "category": "Vegetable", "edible": "Leaves and stems"},
	"bitter_gourd": {"filipino": "ampalaya", "english": "Bitter Gourd", "category": "Vegetable", "edible": "Fruit"},
	"string_beans": {"filipino": "sitaw", "english": "String Beans", "category": "Vegetable", "edible": "Pod"},
	"squash": {"filipino": "kalabasa", "english": "Squash", "category": "Vegetable", "edible": "Fruit"},
	"sweet_potato": {"filipino": "kamote", "english": "Sweet Potato", "category": "Root Crop", "edible": "Tuberous roots"},
	"cassava": {"filipino": "balinghoy", "english": "Cassava", "category": "Root Crop", "edible": "Roots"},
	"gabi": {"filipino": "gabi", "english": "Taro", "category": "Root Crop", "edible": "Corms"},
	"corn": {"filipino": "mais", "english": "Corn", "category": "Field Crop", "edible": "Kernels"},
	"pineapple": {"filipino": "pinya", "english": "Pineapple", "category": "Fruit", "edible": "Fruit"},
	"banana": {"filipino": "saging", "english": "Banana", "category": "Fruit", "edible": "Fruit"},
	"coconut": {"filipino": "niyog", "english": "Coconut", "category": "Fruit", "edible": "Fruit (flesh and water)"},
	"mango": {"filipino": "mangga", "english": "Mango", "category": "Fruit", "edible": "Fruit"},
	"papaya": {"filipino": "papaya", "english": "Papaya", "category": "Fruit", "edible": "Fruit"},
	"calamansi": {"filipino": "kalamansi", "english": "Calamansi", "category": "Fruit", "edible": "Fruit"},
	"rambutan": {"filipino": "rambutan", "english": "Rambutan", "category": "Fruit", "edible": "Fruit (aril)"},
	"lanzones": {"filipino": "lansones", "english": "Lanzones", "category": "Fruit", "edible": "Fruit"},
	"jackfruit": {"filipino": "langka", "english": "Jackfruit", "category": "Fruit", "edible": "Fruit"},
}

static var _box_mesh: BoxMesh = null
static var _sphere_mesh: SphereMesh = null
static var _cyl_mesh: CylinderMesh = null
static var _cyl_taper_mesh: CylinderMesh = null
static var _cone_mesh: CylinderMesh = null
## Shared mango leaf blade (Phase 2.9B): one lanceolate ArrayMesh instanced
## into per-material clumps by _mango_leaf_clumps.
static var _mango_leaf_mesh: ArrayMesh = null
## Vertex-colour-fixed material duplicates, keyed by source material id.
static var _vcol_mat_cache: Dictionary = {}


static func build(root: Node3D, body: StaticBody3D, centre: Vector3) -> void:
	_ensure_meshes()
	var p: Dictionary = _palette()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = FARM_SEED
	_build_ground_and_paths(_zone(root, "GroundAndPaths"), centre, p, rng)
	var fence: Node3D = _zone(root, "PerimeterFence")
	_fence_run_x(fence, body, centre, FENCE_X0, FENCE_X1, FENCE_Z0, p)
	_fence_run_x(fence, body, centre, FENCE_X0, FENCE_X1, FENCE_Z1, p)
	_fence_run_z(fence, body, centre, FENCE_Z0, FENCE_Z1, FENCE_X0, p)
	_fence_run_z(fence, body, centre, FENCE_Z0, FENCE_Z1, FENCE_X1, p,
		Vector2(PATH_EW_Z - GATE_HALF, PATH_EW_Z + GATE_HALF))
	_build_gate_posts(fence, centre, p)
	_build_vegetable_garden(_zone(root, "VegetableGarden"), centre, p, rng)
	_build_root_crops(_zone(root, "RootCropPlantation"), body, centre, p, rng)
	_build_orchard(_zone(root, "FruitOrchard"), body, centre, p, rng)
	_build_traditional(_zone(root, "TraditionalFarm"), body, centre, p, rng)
	_build_infrastructure(_zone(root, "FarmInfrastructure"), body, centre, p, rng)
	_multimesh_primitives(root)
	# Ambient animals live beside the Farm root, never inside it: they animate
	# every frame and must stay out of the static batch (see FarmWildlife).
	var world_parent: Node = root.get_parent()
	if world_parent != null:
		var wildlife: FarmWildlife = FarmWildlife.new()
		wildlife.name = "FarmWildlife"
		world_parent.add_child(wildlife)
		wildlife.build(centre)


## Replaces repeated unit-primitive farm visuals (fence pickets/posts, crop stems,
## bed/path boxes) with grouped MultiMeshInstance3D nodes: same shared meshes, same
## palette materials, same world transforms -- one instance node per (zone, mesh,
## material) group instead of thousands of MeshInstance3D leaves. Crop pivots and
## their metadata stay exactly where they are (the pivots simply no longer own
## visual children); every collider lives on FarmBody and is untouched.
##
## SAFETY FILTER (measured Phase 3.3, GL Compatibility): MultiMesh instances shade
## identically to MeshInstances ONLY when the instance matrix preserves normal
## directions under both the direct and inverse-transpose transforms. Controlled
## A/B captures: axis-aligned, cardinal-yaw, uniform-scale and sx=sz-cylinder
## instances are pixel-identical (0.000%); arbitrary rotation x non-uniform scale
## diverges (4.9% of pixels). So converted instances must satisfy, per instance:
##   * cylinders with basis x/z scale lengths equal (pickets, posts, stems, rods);
##   * box/sphere instances with uniform scale (any rotation);
##   * box instances with a cardinal basis (columns axis-aligned; beds and paths).
## Everything else -- leaf segments, fruits, imported models, merged clumps,
## scripted/invisible/visibility-ranged instances -- stays an authored node.
static func _multimesh_primitives(root: Node3D, budget_ms: float = 0.0) -> void:
	# budget_ms > 0 (VillageWorld's sliced farm step): yield frames when the
	# slice budget is spent during the walk/group loops below, so cold entry
	# never stalls on this one call. 0.0 (the build() path and every other
	# caller) keeps the original synchronous behavior; data produced is
	# identical either way -- yields only move frame boundaries.
	var slice_start_us: int = Time.get_ticks_usec()
	var visited: int = 0
	var box_mesh: Mesh = _box_mesh
	var sphere_mesh: Mesh = _sphere_mesh
	var cylinder_meshes: Array[Mesh] = [_cyl_mesh, _cyl_taper_mesh, _cone_mesh]
	var groups: Dictionary = {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		visited += 1
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() == 1 \
					and mi.get_script() == null and mi.visible \
					and mi.material_override != null \
					and mi.visibility_range_begin <= 0.0 and mi.visibility_range_end <= 0.0 \
					and _multimesh_safe(mi, box_mesh, sphere_mesh, cylinder_meshes):
				var zone: Node = node
				while zone.get_parent() != null and zone.get_parent() != root:
					zone = zone.get_parent()
				if zone == node:
					zone = root
				var key: String = "%s|%d|%d" % [
					zone.name, mi.mesh.get_instance_id(), mi.material_override.get_instance_id()]
				if not groups.has(key):
					groups[key] = {
						"zone": zone,
						"mesh": mi.mesh,
						"material": mi.material_override,
						"transforms": [],
						"nodes": [],
						"aabb": AABB(),
						"first": true,
					}
				var group: Dictionary = groups[key]
				var xf: Transform3D = (zone as Node3D).global_transform.affine_inverse() \
					* mi.global_transform
				(group["transforms"] as Array).append(xf)
				(group["nodes"] as Array).append(mi)
				var world_box: AABB = xf * mi.mesh.get_aabb()
				if bool(group["first"]):
					group["aabb"] = world_box
					group["first"] = false
				else:
					group["aabb"] = (group["aabb"] as AABB).merge(world_box)
		for child: Node in node.get_children():
			stack.append(child)
		if budget_ms > 0.0 and is_instance_valid(root) and root.is_inside_tree() \
				and visited % 512 == 0 \
				and Time.get_ticks_usec() - slice_start_us >= int(budget_ms * 1000.0):
			await root.get_tree().process_frame
			slice_start_us = Time.get_ticks_usec()
	var made: int = 0
	for key: String in groups:
		if budget_ms > 0.0 and is_instance_valid(root) and root.is_inside_tree() \
				and Time.get_ticks_usec() - slice_start_us >= int(budget_ms * 1000.0):
			await root.get_tree().process_frame
			slice_start_us = Time.get_ticks_usec()
		var group: Dictionary = groups[key]
		var transforms: Array = group["transforms"] as Array
		if transforms.size() < 8:
			continue
		var mesh: Mesh = group["mesh"] as Mesh
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = transforms.size()
		for i: int in transforms.size():
			mm.set_instance_transform(i, transforms[i] as Transform3D)
			if budget_ms > 0.0 and is_instance_valid(root) and root.is_inside_tree() \
					and i % 256 == 255 \
					and Time.get_ticks_usec() - slice_start_us >= int(budget_ms * 1000.0):
				await root.get_tree().process_frame
				slice_start_us = Time.get_ticks_usec()
		var union_box: AABB = group["aabb"] as AABB
		mm.custom_aabb = union_box
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.name = "PrimitiveMultiMesh_%d" % made
		made += 1
		mmi.multimesh = mm
		mmi.material_override = group["material"] as Material
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.custom_aabb = union_box
		(group["zone"] as Node).add_child(mmi)
		for instance_node: Node in group["nodes"] as Array:
			instance_node.free()
	print("PhilippineFarm: MultiMesh converted %d groups" % made)


## True when this instance's global basis preserves normal directions under both the
## direct and inverse-transpose transforms (see `_multimesh_primitives`).
static func _multimesh_safe(mi: MeshInstance3D, box_mesh: Mesh, sphere_mesh: Mesh,
		cylinder_meshes: Array[Mesh]) -> bool:
	var basis: Basis = mi.global_transform.basis
	var len_x: float = basis.x.length()
	var len_y: float = basis.y.length()
	var len_z: float = basis.z.length()
	if len_x <= 0.0001 or len_y <= 0.0001 or len_z <= 0.0001:
		return false
	var uniform: bool = maxf(len_x, maxf(len_y, len_z)) <= minf(len_x, minf(len_y, len_z)) * 1.02
	if cylinder_meshes.has(mi.mesh):
		return absf(len_x - len_z) <= maxf(len_x, len_z) * 0.02
	if mi.mesh == sphere_mesh:
		return uniform
	if mi.mesh == box_mesh:
		if uniform:
			return true
		for col: Vector3 in [basis.x, basis.y, basis.z]:
			var n: Vector3 = col.normalized()
			if maxf(absf(n.x), maxf(absf(n.y), absf(n.z))) < 0.999:
				return false
		return true
	return false


# --- shared resources ----------------------------------------------------------

static func _ensure_meshes() -> void:
	if _box_mesh != null:
		return
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_sphere_mesh = SphereMesh.new()
	_sphere_mesh.radius = 0.5
	_sphere_mesh.height = 1.0
	_sphere_mesh.radial_segments = 10
	_sphere_mesh.rings = 6
	_cyl_mesh = CylinderMesh.new()
	_cyl_mesh.top_radius = 0.5
	_cyl_mesh.bottom_radius = 0.5
	_cyl_mesh.height = 1.0
	_cyl_mesh.radial_segments = 8
	_cyl_mesh.rings = 1
	_cyl_taper_mesh = CylinderMesh.new()
	_cyl_taper_mesh.top_radius = 0.28
	_cyl_taper_mesh.bottom_radius = 0.5
	_cyl_taper_mesh.height = 1.0
	_cyl_taper_mesh.radial_segments = 8
	_cyl_taper_mesh.rings = 1
	_cone_mesh = CylinderMesh.new()
	_cone_mesh.top_radius = 0.02
	_cone_mesh.bottom_radius = 0.5
	_cone_mesh.height = 1.0
	_cone_mesh.radial_segments = 8
	_cone_mesh.rings = 1
	_mango_leaf_mesh = _build_mango_leaf_mesh()


static func _mat(colour: Color, roughness: float = 0.88, two_sided: bool = false) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = roughness
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if two_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Vertex-coloured bark material for the merged mango woody mesh (Phase
## 2.9D): albedo comes from per-vertex bark colours, so grooves, ridges and
## base darkening are baked into the geometry's colours, not a texture.
static func _mat_vertex_bark() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## Built once and shared by every farm build: the palette materials are never mutated
## after creation (only assigned as overrides), so rebuilding ~50 StandardMaterial3D
## resources on every village entry was pure churn.
static var _palette_cache: Dictionary = {}


static func _palette() -> Dictionary:
	if not _palette_cache.is_empty():
		return _palette_cache
	_palette_cache = {
		"soil_dark": _mat(Color(0.320, 0.225, 0.135)),
		"soil_rich": _mat(Color(0.385, 0.275, 0.165)),
		"soil_wet": _mat(Color(0.240, 0.185, 0.125)),
		"trench": _mat(Color(0.230, 0.170, 0.110)),
		"path_a": _mat(Color(0.620, 0.520, 0.360)),
		"path_b": _mat(Color(0.575, 0.480, 0.330)),
		"path_c": _mat(Color(0.655, 0.555, 0.385)),
		"mulch": _mat(Color(0.495, 0.415, 0.255)),
		"bamboo": _mat(Color(0.760, 0.640, 0.380)),
		"bamboo_old": _mat(Color(0.650, 0.540, 0.335)),
		"wood_dark": _mat(Color(0.360, 0.240, 0.130)),
		"wood_mid": _mat(Color(0.550, 0.385, 0.220)),
		"nipa": _mat(Color(0.625, 0.515, 0.295), 0.95),
		"nipa_dark": _mat(Color(0.500, 0.410, 0.230), 0.95, true),
		"nipa_gable": _mat(Color(0.590, 0.485, 0.275), 0.95, true),
		"leaf_deep": _mat(Color(0.160, 0.380, 0.160)),
		"leaf_mid": _mat(Color(0.240, 0.500, 0.200)),
		"leaf_light": _mat(Color(0.420, 0.640, 0.260)),
		# Two-sided twins of the leaf greens for the flat mango blades (Phase
		# 2.9B): viewed from below a blade must not vanish. Closed-geometry
		# trees keep using the single-sided materials above.
		"mango_leaf_deep": _mat(Color(0.160, 0.380, 0.160), 0.9, true),
		"mango_leaf_mid": _mat(Color(0.240, 0.500, 0.200), 0.9, true),
		"mango_leaf_light": _mat(Color(0.420, 0.640, 0.260), 0.9, true),
		"mango_bark": _mat_vertex_bark(),
		"leaf_palm": _mat(Color(0.200, 0.460, 0.200)),
		"leaf_yellowgreen": _mat(Color(0.520, 0.680, 0.280)),
		"leaf_dry": _mat(Color(0.625, 0.520, 0.300), 0.95),
		"clay": _mat(Color(0.550, 0.325, 0.205), 0.80),
		"garlic": _mat(Color(0.920, 0.880, 0.780), 0.70),
		"stem_green": _mat(Color(0.300, 0.520, 0.240)),
		"trunk_brown": _mat(Color(0.420, 0.305, 0.185)),
		"trunk_grey": _mat(Color(0.455, 0.400, 0.340)),
		"cassava_stem": _mat(Color(0.460, 0.305, 0.280)),
		"gabi_leaf": _mat(Color(0.180, 0.440, 0.220)),
		"sweetpotato_leaf": _mat(Color(0.285, 0.480, 0.220)),
		"sweetpotato_leaf_purple": _mat(Color(0.430, 0.345, 0.305)),
		"banana_trunk": _mat(Color(0.560, 0.660, 0.340)),
		"banana_leaf": _mat(Color(0.280, 0.580, 0.240)),
		"banana_heart": _mat(Color(0.620, 0.300, 0.340)),
		"eggplant": _mat(Color(0.325, 0.165, 0.485), 0.40),
		"tomato": _mat(Color(0.815, 0.225, 0.140), 0.38),
		"tomato_green": _mat(Color(0.555, 0.715, 0.320), 0.45),
		"pechay_light": _mat(Color(0.600, 0.780, 0.400)),
		"blossom": _mat(Color(0.960, 0.780, 0.250), 0.60),
		"soil_mid2": _mat(Color(0.345, 0.240, 0.145)),
		"chili_red": _mat(Color(0.850, 0.185, 0.105), 0.42),
		"chili_green": _mat(Color(0.300, 0.620, 0.220), 0.45),
		"okra_pod": _mat(Color(0.450, 0.660, 0.300), 0.55),
		"pechay": _mat(Color(0.555, 0.760, 0.340)),
		"pechay_stem": _mat(Color(0.820, 0.920, 0.720)),
		"squash_orange": _mat(Color(0.900, 0.545, 0.160), 0.45),
		"squash_dark": _mat(Color(0.720, 0.420, 0.100), 0.50),
		"squash_leaf": _mat(Color(0.220, 0.460, 0.200)),
		"bittermelon": _mat(Color(0.620, 0.760, 0.420), 0.50),
		"bean_green": _mat(Color(0.340, 0.640, 0.260), 0.50),
		"corn_leaf": _mat(Color(0.300, 0.560, 0.220)),
		"corn_cob": _mat(Color(0.920, 0.720, 0.280), 0.50),
		"pineapple_fruit": _mat(Color(0.780, 0.520, 0.200), 0.55),
		"pineapple_leaf": _mat(Color(0.240, 0.500, 0.260)),
		"mango_fruit": _mat(Color(0.945, 0.620, 0.200), 0.42),
		"papaya_fruit": _mat(Color(0.935, 0.575, 0.160), 0.45),
		"calamansi_fruit": _mat(Color(0.920, 0.660, 0.165), 0.42),
		"rambutan_fruit": _mat(Color(0.845, 0.225, 0.160), 0.50),
		"lanzones_fruit": _mat(Color(0.780, 0.820, 0.520), 0.50),
		"jackfruit": _mat(Color(0.580, 0.660, 0.280), 0.60),
		"coconut_nut": _mat(Color(0.360, 0.300, 0.180), 0.60),
		"water": _mat(Color(0.105, 0.290, 0.430), 0.45),
		"drum_blue": _mat(Color(0.165, 0.325, 0.625), 0.45),
		"basket": _mat(Color(0.720, 0.560, 0.320), 0.75),
		"sack": _mat(Color(0.780, 0.680, 0.500), 0.85),
		"stone": _mat(Color(0.560, 0.550, 0.500)),
		"compost": _mat(Color(0.280, 0.205, 0.125)),
		"metal": _mat(Color(0.550, 0.550, 0.520), 0.35),
		"mat_rust": _mat(Color(0.680, 0.420, 0.300)),
	}
	return _palette_cache


# --- tiny placement helpers ------------------------------------------------------

static func _zone(root: Node3D, zone_name: String) -> Node3D:
	var zone: Node3D = Node3D.new()
	zone.name = zone_name
	root.add_child(zone)
	return zone


static func _mi(
	parent: Node3D, mesh: Mesh, mat: BaseMaterial3D, pos: Vector3,
	scl: Vector3, rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	instance.rotation = rot
	instance.scale = scl
	parent.add_child(instance)
	return instance


static func _bx(
	parent: Node3D, centre: Vector3, size: Vector3, mat: BaseMaterial3D,
	yaw: float = 0.0
) -> MeshInstance3D:
	return _mi(parent, _box_mesh, mat, centre, size, Vector3(0.0, yaw, 0.0))


static func _ball(
	parent: Node3D, centre: Vector3, dia: Vector3, mat: BaseMaterial3D,
	rot: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	return _mi(parent, _sphere_mesh, mat, centre, dia, rot)


## A vertical cylinder of the given diameter and height, centred on `centre`.
static func _cyl(
	parent: Node3D, centre: Vector3, dia: float, height: float,
	mat: BaseMaterial3D, taper: bool = false
) -> MeshInstance3D:
	var mesh: Mesh = _cyl_taper_mesh if taper else _cyl_mesh
	return _mi(parent, mesh, mat, centre, Vector3(dia, height, dia))


## A cylinder stretched between two points: fence rails, branches, handles.
static func _rod(
	parent: Node3D, from: Vector3, to: Vector3, dia: float, mat: BaseMaterial3D
) -> MeshInstance3D:
	var dir: Vector3 = to - from
	var length: float = dir.length()
	if length < 0.001:
		return null
	var basis: Basis = Basis(Quaternion(Vector3.UP, dir.normalized())) \
		* Basis.from_scale(Vector3(dia, length, dia))
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _cyl_mesh
	instance.material_override = mat
	instance.transform = Transform3D(basis, (from + to) * 0.5)
	parent.add_child(instance)
	return instance


## A thin leaf / frond blade: length reaches along local +Z, droop tilts it.
## Negative droop lifts the tip (palm fronds arch up and out); positive drops it.
static func _leaf(
	parent: Node3D, centre: Vector3, length: float, width: float,
	yaw: float, droop: float, mat: BaseMaterial3D
) -> MeshInstance3D:
	return _mi(
		parent, _box_mesh, mat, centre,
		Vector3(width, 0.030, length), Vector3(droop, yaw, 0.0)
	)


static func _pivot(parent: Node3D, at: Vector3, yaw: float = 0.0, lean: float = 0.0) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.position = at
	pivot.rotation = Vector3(0.0, yaw, lean)
	parent.add_child(pivot)
	return pivot


## Stamps the educational metadata of `CROP_DATA[crop_id]` onto a crop's pivot,
## so any instance can later be found by crop and named in Filipino and English.
static func _tag(node: Node3D, crop_id: String) -> void:
	var info: Dictionary = CROP_DATA.get(crop_id, {}) as Dictionary
	node.set_meta("crop_id", crop_id)
	node.set_meta("filipino_name", str(info.get("filipino", crop_id)))
	node.set_meta("english_name", str(info.get("english", crop_id)))
	node.set_meta("crop_category", str(info.get("category", "")))
	node.set_meta("edible_part", str(info.get("edible", "")))


## The metadata record for a crop id (a copy; callers may not mutate the table).
static func crop_info(crop_id: String) -> Dictionary:
	return (CROP_DATA.get(crop_id, {}) as Dictionary).duplicate()


## A thin box stretched between two points along a leaf's arc: the segment's
## yaw and elevation come from the chord, so curved fronds and leaves are just
## chains of these segments with a dropping elevation.
static func _seg_box(
	parent: Node3D, from_p: Vector3, to_p: Vector3, width: float,
	mat: BaseMaterial3D, roll: float = 0.0
) -> MeshInstance3D:
	var delta: Vector3 = to_p - from_p
	var seg_len: float = delta.length()
	var yaw_seg: float = atan2(delta.x, delta.z)
	var elev: float = atan2(delta.y, Vector2(delta.x, delta.z).length())
	return _mi(parent, _box_mesh, mat, (from_p + to_p) * 0.5,
		Vector3(width, 0.030, seg_len + 0.05), Vector3(-elev, yaw_seg, roll))


## A two-segment curved leaf blade: rises from `base` along `rise_elev`, then
## arcs to `tip_elev`. Replaces the old single flat rectangles on the vegetable
## crops; widths stay leaf-like (never wider than a hand).
static func _curved_leaf(
	parent: Node3D, base: Vector3, yaw: float, length: float, width: float,
	rise_elev: float, tip_elev: float, mat: BaseMaterial3D, roll: float = 0.0
) -> void:
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var mid: Vector3 = base + dir * (length * 0.5 * cos(rise_elev)) \
		+ Vector3(0.0, length * 0.5 * sin(rise_elev), 0.0)
	var tip: Vector3 = mid + dir * (length * 0.5 * cos(tip_elev)) \
		+ Vector3(0.0, length * 0.5 * sin(tip_elev), 0.0)
	_seg_box(parent, base, mid, width, mat, roll)
	_seg_box(parent, mid, tip, width * 0.78, mat, roll)


## A pinnate compound leaf (tomato): a rib with three pairs of small leaflets.
static func _compound_leaf(
	parent: Node3D, base: Vector3, yaw: float, length: float, elev: float,
	mat: BaseMaterial3D, rng: RandomNumberGenerator
) -> void:
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var tip: Vector3 = base + dir * (length * cos(elev)) \
		+ Vector3(0.0, length * sin(elev), 0.0)
	_seg_box(parent, base, tip, 0.045, mat)
	# Two leaflet pairs (was three): at gameplay distance the pinnate read is
	# unchanged and every tomato/lanzones leaf saves two instances.
	for lt: float in [0.45, 0.75]:
		var at_p: Vector3 = base.lerp(tip, lt)
		var llen: float = length * 0.40 * (1.15 - lt)
		for side: float in [-1.0, 1.0]:
			var lyaw: float = yaw + side * rng.randf_range(0.75, 0.95)
			var ldir: Vector3 = Vector3(sin(lyaw), 0.0, cos(lyaw))
			var lelev: float = elev - rng.randf_range(0.35, 0.55)
			var ltip: Vector3 = at_p + ldir * (llen * cos(lelev)) \
				+ Vector3(0.0, llen * sin(lelev), 0.0)
			_seg_box(parent, at_p, ltip, 0.085, mat)


## A lobed leaf (okra, gabi, squash): three overlapping flattened lobes fanned
## around a centre lobe, tilted as one blade.
static func _lobed_leaf(
	parent: Node3D, centre: Vector3, yaw: float, size: float,
	tilt: float, mat: BaseMaterial3D
) -> void:
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var perp: Vector3 = Vector3(dir.z, 0.0, -dir.x)
	_ball(parent, centre, Vector3(size, size * 0.15, size * 1.08), mat,
		Vector3(tilt, yaw, 0.0))
	for side: float in [-1.0, 1.0]:
		var lobe_pos: Vector3 = centre + perp * (size * 0.36 * side) \
			- dir * (size * 0.14) + Vector3(0.0, size * 0.03, 0.0)
		_ball(parent, lobe_pos, Vector3(size * 0.66, size * 0.13, size * 0.85), mat,
			Vector3(tilt, yaw + side * 0.55, 0.0))


## A fruit-tree canopy built from many small offset foliage balls instead of
## two or three oversized spheres: the silhouette stays irregular and the
## branch junctions show through the gaps.
static func _canopy_cluster(
	parent: Node3D, centre: Vector3, radius: float, count: int,
	dia_min: float, dia_max: float, mats: Array, rng: RandomNumberGenerator,
	elong: float = 1.0
) -> void:
	for i: int in count:
		var a: float = rng.randf_range(0.0, TAU)
		var r_frac: float = rng.randf_range(0.15, 1.0)
		var pos: Vector3 = centre + Vector3(
			cos(a) * radius * r_frac,
			rng.randf_range(-0.38, 0.42) * radius,
			sin(a) * radius * r_frac)
		var dia: float = rng.randf_range(dia_min, dia_max)
		var mat: BaseMaterial3D = mats[rng.randi_range(0, mats.size() - 1)] as BaseMaterial3D
		_ball(parent, pos,
			Vector3(dia, dia * rng.randf_range(0.60, 0.82), dia * elong), mat,
			Vector3(0.0, rng.randf_range(0.0, TAU), 0.0))


## Short leafy sprigs poking out of a canopy shell: thin tapered blades angled
## outward/down that break the smooth ball silhouette at close range.
static func _canopy_sprigs(
	parent: Node3D, centre: Vector3, radius: float, count: int,
	mat: BaseMaterial3D, rng: RandomNumberGenerator
) -> void:
	for i: int in count:
		var yaw: float = rng.randf_range(0.0, TAU)
		var pitch: float = rng.randf_range(-0.35, 0.85)
		var dir: Vector3 = Vector3(
			sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var base_p: Vector3 = centre + dir * (radius * rng.randf_range(0.72, 0.98))
		var tip: Vector3 = base_p + dir * rng.randf_range(0.30, 0.44) \
			+ Vector3(0.0, -0.07, 0.0)
		_seg_box(parent, base_p, tip, 0.13, mat)


static func _capsule_collider(
	body: StaticBody3D, centre: Vector3, radius: float, height: float
) -> void:
	if body == null:
		return
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height + radius * 2.0
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = capsule
	shape.position = centre
	body.add_child(shape)


static func _box_collider_at(
	body: StaticBody3D, centre: Vector3, size: Vector3, yaw: float = 0.0
) -> void:
	if body == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.transform = Transform3D(Basis(Vector3.UP, yaw), centre)
	body.add_child(shape)


static func _j(rng: RandomNumberGenerator, amount: float) -> float:
	return rng.randf_range(-amount, amount)


# --- ground, paths and zone soils -------------------------------------------------

static func _build_ground_and_paths(
	root: Node3D, centre: Vector3, p: Dictionary, rng: RandomNumberGenerator
) -> void:
	# Zone soils sit 2 cm proud of the meadow plate; paths 2.4 cm, so the two never
	# z-fight where a path meets a bed edge. Heights are stacked, never coplanar.
	# Vegetable garden soil (SW quadrant, south of the east-west path).
	_bx(root, Vector3(centre.x - 16.2, 0.010, centre.z + 11.35),
		Vector3(16.8, 0.020, 12.5), p["soil_dark"])
	# Traditional-farm work patch under the corn and pineapple (NW core).
	_bx(root, Vector3(centre.x - 11.8, 0.009, centre.z - 3.5),
		Vector3(7.6, 0.018, 9.2), p["soil_rich"])
	# Yard apron south-east of the barn (drums, cart, compost corner).
	_bx(root, Vector3(centre.x + 0.5, 0.009, centre.z + 12.5),
		Vector3(10.5, 0.018, 9.0), p["path_b"])
	# Wet gabi patch in the root-crop zone: dark saturated soil with two shallow
	# water strips between the plant rows (a flooded patch, not a pool).
	_bx(root, Vector3(centre.x - 21.9, 0.010, centre.z - 0.6),
		Vector3(4.6, 0.020, 4.4), p["soil_wet"])
	for strip_z: float in [-1.7, 0.5]:
		# Muddy puddle ellipses with soil gaps between them, so the patch reads
		# as flooded mud rather than blue lanes or mats.
		for seg: int in 3:
			var seg_len: float = [1.25, 0.95, 1.35][seg]
			_ball(root, Vector3(centre.x - 23.1 + float(seg) * 1.35, 0.022, centre.z + strip_z),
				Vector3(seg_len, 0.018, 0.58), p["water"],
				Vector3(0.0, float(seg) * 0.35, 0.0))
	_path_ew(root, centre, p, rng)
	_path_ns(root, centre, p, rng)
	# Spur from the east-west path to the barn door (door cell x = centre.x - 1).
	_path_strip(root, Vector3(centre.x - 1.0, 0.012, centre.z + 1.05),
		Vector3(1.8, 0.024, 5.0), p, rng)
	# Spur from the north-south path to the nipa shelter's entry steps.
	_path_strip(root, Vector3(centre.x - 10.6, 0.012, centre.z - 8.0),
		Vector3(6.4, 0.024, 1.6), p, rng)
	# Gate apron: dirt continues from the gate to the road shoulder.
	_path_strip(root, Vector3(centre.x + 7.1, 0.012, centre.z + PATH_EW_Z),
		Vector3(1.6, 0.024, 2.8), p, rng)


static func _path_strip(
	root: Node3D, centre_pos: Vector3, size: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_bx(root, centre_pos, size, p["path_a"] if rng.randf() < 0.5 else p["path_b"])


static func _path_ew(root: Node3D, centre: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var mats: Array = [p["path_a"], p["path_b"], p["path_c"]]
	var x: float = centre.x + FENCE_X0 + 0.4
	var end_x: float = centre.x + FENCE_X1 - 0.2
	var index: int = 0
	while x < end_x:
		var seg: float = minf(3.1, end_x - x)
		_bx(root, Vector3(x + seg * 0.5, 0.012, centre.z + PATH_EW_Z),
			Vector3(seg, 0.024, 2.2), mats[index % mats.size()])
		x += seg
		index += 1


static func _path_ns(root: Node3D, centre: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var mats: Array = [p["path_b"], p["path_c"], p["path_a"]]
	var z: float = centre.z + FENCE_Z0 + 0.4
	var end_z: float = centre.z + FENCE_Z1 - 0.2
	var index: int = 0
	while z < end_z:
		var seg: float = minf(3.1, end_z - z)
		_bx(root, Vector3(centre.x + PATH_NS_X, 0.012, z + seg * 0.5),
			Vector3(2.0, 0.024, seg), mats[index % mats.size()])
		z += seg
		index += 1


# --- bamboo perimeter fence ---------------------------------------------------------

static func _fence_run_x(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	off0: float, off1: float, off_z: float, p: Dictionary, gap: Vector2 = Vector2.ZERO
) -> void:
	var z: float = centre.z + off_z
	var from_x: float = centre.x + off0
	var to_x: float = centre.x + off1
	# `gap` arrives in centre offsets like every other layout value here; the runs
	# and their colliders meet in absolute coordinates, so convert once, here.
	var has_gap: bool = gap != Vector2.ZERO
	var abs_gap: Vector2 = Vector2(centre.x + gap.x, centre.x + gap.y) if has_gap else gap
	for span: Vector2 in _spans(from_x, to_x, abs_gap, has_gap):
		_fence_span_x(root, span.x, span.y, z, p)
		_box_collider_at(body, Vector3((span.x + span.y) * 0.5, 0.55, z),
			Vector3(span.y - span.x, 1.1, 0.14))


static func _fence_run_z(
	root: Node3D, body: StaticBody3D, centre: Vector3,
	off0: float, off1: float, off_x: float, p: Dictionary, gap: Vector2 = Vector2.ZERO
) -> void:
	var x: float = centre.x + off_x
	var from_z: float = centre.z + off0
	var to_z: float = centre.z + off1
	var has_gap: bool = gap != Vector2.ZERO
	# `gap` arrives in centre offsets; spans and colliders meet in absolute z.
	var abs_gap: Vector2 = Vector2(centre.z + gap.x, centre.z + gap.y) if has_gap else gap
	for span: Vector2 in _spans(from_z, to_z, abs_gap, has_gap):
		_fence_span_z(root, span.x, span.y, x, p)
		if has_gap:
			# Two solid bays either side of the gate; the gate itself stays open.
			var mid: float = (span.x + span.y) * 0.5
			_box_collider_at(body, Vector3(x, 0.55, mid),
				Vector3(0.14, 1.1, span.y - span.x))
		else:
			_box_collider_at(body, Vector3(x, 0.55, (from_z + to_z) * 0.5),
				Vector3(0.14, 1.1, to_z - from_z))


static func _spans(from_v: float, to_v: float, gap: Vector2, has_gap: bool) -> Array[Vector2]:
	if not has_gap:
		return [Vector2(from_v, to_v)]
	return [Vector2(from_v, gap.x), Vector2(gap.y, to_v)]


static func _fence_span_x(root: Node3D, x0: float, x1: float, z: float, p: Dictionary) -> void:
	var length: float = x1 - x0
	var posts: int = maxi(2, int(round(length / 2.2)) + 1)
	for i: int in posts:
		var x: float = x0 + length * float(i) / float(posts - 1)
		_cyl(root, Vector3(x, 0.575, z), 0.10, 1.15, p["bamboo_old"])
	_rails_x(root, x0, x1, z, p)
	var pickets: int = int(length / 0.65)
	for i: int in pickets:
		var x: float = x0 + (float(i) + 0.5) * (length / float(pickets))
		_cyl(root, Vector3(x, 0.50, z), 0.055, 1.00, p["bamboo"])


static func _fence_span_z(root: Node3D, z0: float, z1: float, x: float, p: Dictionary) -> void:
	var length: float = z1 - z0
	var posts: int = maxi(2, int(round(length / 2.2)) + 1)
	for i: int in posts:
		var z: float = z0 + length * float(i) / float(posts - 1)
		_cyl(root, Vector3(x, 0.575, z), 0.10, 1.15, p["bamboo_old"])
	for rail_y: float in [0.42, 0.82]:
		_rod(root, Vector3(x, rail_y, z0), Vector3(x, rail_y, z1), 0.055, p["bamboo_old"])
	var pickets: int = int(length / 0.65)
	for i: int in pickets:
		var z: float = z0 + (float(i) + 0.5) * (length / float(pickets))
		_cyl(root, Vector3(x, 0.50, z), 0.055, 1.00, p["bamboo"])


static func _rails_x(root: Node3D, x0: float, x1: float, z: float, p: Dictionary) -> void:
	for rail_y: float in [0.42, 0.82]:
		_rod(root, Vector3(x0, rail_y, z), Vector3(x1, rail_y, z), 0.055, p["bamboo_old"])


static func _build_gate_posts(root: Node3D, centre: Vector3, p: Dictionary) -> void:
	var x: float = centre.x + FENCE_X1
	for side_z: float in [PATH_EW_Z - GATE_HALF, PATH_EW_Z + GATE_HALF]:
		_cyl(root, Vector3(x, 0.70, centre.z + side_z), 0.17, 1.40, p["wood_dark"])
		_ball(root, Vector3(x, 1.43, centre.z + side_z),
			Vector3(0.20, 0.14, 0.20), p["wood_mid"])
	# A small gabled thatch cap over the gate, so the entrance reads from the road.
	var cap_z: float = centre.z + PATH_EW_Z
	_bx(root, Vector3(x, 1.58, cap_z - 0.38), Vector3(0.62, 0.06, 1.15), p["nipa"],
		0.0).rotation.x = -0.62
	_bx(root, Vector3(x, 1.58, cap_z + 0.38), Vector3(0.62, 0.06, 1.15), p["nipa"],
		0.0).rotation.x = 0.62
	_rod(root, Vector3(x, 1.82, cap_z - 0.85), Vector3(x, 1.82, cap_z + 0.85),
		0.07, p["nipa_dark"])


# --- A. vegetable garden --------------------------------------------------------------

static func _build_vegetable_garden(
	root: Node3D, centre: Vector3, p: Dictionary, rng: RandomNumberGenerator
) -> void:
	# Beds run east-west; the trellis bed is northernmost, against the path, so the
	# climbing crops are the first thing read on arrival. Bed centres (z offsets):
	var bed_z: Array[float] = [6.1, 8.7, 11.3, 13.9, 16.5]
	var bed_x0: float = centre.x - 23.8
	var bed_x1: float = centre.x - 11.3
	for row: int in bed_z.size():
		var z: float = centre.z + bed_z[row]
		_bed_soil(root, bed_x0, bed_x1, z, p, rng)
	# Northern edge stones and the low bamboo edging of every bed.
	for z_off: float in bed_z:
		var z: float = centre.z + z_off
		_rod(root, Vector3(bed_x0 - 0.1, 0.16, z - 0.95), Vector3(bed_x1 + 0.1, 0.16, z - 0.95),
			0.07, p["bamboo_old"])
		_rod(root, Vector3(bed_x0 - 0.1, 0.16, z + 0.95), Vector3(bed_x1 + 0.1, 0.16, z + 0.95),
			0.07, p["bamboo_old"])
	# 1. Trellis bed: bitter gourd and string beans on a bamboo frame.
	_trellis(root, bed_x0, bed_x1, centre.z + bed_z[0], p, rng)
	# 2. Eggplant bed (13 plants at ~0.95 m).
	for i: int in 13:
		var x: float = bed_x0 + 0.7 + float(i) * 0.95 + _j(rng, 0.10)
		_eggplant(root, Vector3(x, 0.20, centre.z + bed_z[1] + _j(rng, 0.15)), p, rng)
	# 3. Tomato bed, staked (11 plants at ~1.08 m).
	for i: int in 11:
		var x: float = bed_x0 + 0.75 + float(i) * 1.08 + _j(rng, 0.10)
		_tomato(root, Vector3(x, 0.20, centre.z + bed_z[2] + _j(rng, 0.15)), p, rng)
	# 4. Chili bed (14 plants at ~0.85 m).
	for i: int in 14:
		var x: float = bed_x0 + 0.6 + float(i) * 0.85 + _j(rng, 0.09)
		_chili(root, Vector3(x, 0.20, centre.z + bed_z[3] + _j(rng, 0.18)), p, rng)
	# 5. Okra and pechay, alternating (16 slots at ~0.72 m). One slot is left
	# for the seeded scatter plant that already stands here (see header note).
	var scatter_gap: Vector2 = Vector2(centre.x - 18.62, centre.z + 16.31)
	for i: int in 16:
		var x: float = bed_x0 + 0.55 + float(i) * 0.72 + _j(rng, 0.07)
		var at: Vector3 = Vector3(x, 0.20, centre.z + bed_z[4] + _j(rng, 0.15))
		if Vector2(at.x, at.z).distance_to(scatter_gap) < 1.0:
			continue
		if i % 2 == 0:
			_okra(root, at, p, rng)
		else:
			_pechay(root, at, p, rng)
	# Volunteer weeds along the bed edges (the project's own ground-cover
	# models, kept small so they read as bed-edge growth, not crops).
	for key: String in ["clover", "grass_short"]:
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		for i: int in 6:
			var weed: Node3D = packed.instantiate() as Node3D
			if weed == null:
				continue
			var bed_i: int = rng.randi_range(0, bed_z.size() - 1)
			var side: float = -1.0 if rng.randf() < 0.5 else 1.0
			weed.position = Vector3(
				bed_x0 + rng.randf_range(-0.3, bed_x1 - bed_x0 + 0.3),
				0.0, centre.z + bed_z[bed_i] + side * rng.randf_range(1.05, 1.35))
			weed.rotation.y = rng.randf_range(0.0, TAU)
			weed.scale = Vector3.ONE * rng.randf_range(0.45, 0.65)
			root.add_child(weed)
	# Squash patch at the garden's east end, vines spreading over bare soil.
	_squash_patch(root, Vector3(centre.x - 9.4, 0.02, centre.z + 11.4), p, rng)


static func _bed_soil(root: Node3D, x0: float, x1: float, z: float, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var length: float = x1 - x0
	_bx(root, Vector3((x0 + x1) * 0.5, 0.11, z), Vector3(length, 0.22, 1.7), p["soil_dark"])
	# Top band in three alternating soil tones so the bed is not one flat slab.
	var seg_len: float = (length - 0.25) / 3.0
	for seg: int in 3:
		var mat: BaseMaterial3D = p["soil_rich"] if seg % 2 == 0 else p["soil_mid2"]
		_bx(root, Vector3(x0 + 0.125 + seg_len * (float(seg) + 0.5), 0.225, z),
			Vector3(seg_len, 0.03, 1.45), mat)
	# Two planting furrows and a sparse scatter of mulch flecks on the surface.
	for off_z: float in [-0.42, 0.42]:
		_bx(root, Vector3((x0 + x1) * 0.5, 0.243, z + off_z),
			Vector3(length - 0.5, 0.012, 0.20), p["soil_dark"])
	for i: int in 7:
		_ball(root, Vector3(
			x0 + rng.randf_range(0.4, length - 0.4), 0.245,
			z + rng.randf_range(-0.62, 0.62)),
			Vector3(0.24, 0.05, 0.22), p["mulch"],
			Vector3(0.0, rng.randf_range(0.0, TAU), 0.0))
	# Low soil mounds between the furrows: the bed surface undulates instead of
	# reading as one slab at gameplay distance.
	for i: int in 5:
		_ball(root, Vector3(
			x0 + rng.randf_range(0.8, length - 0.8), 0.235,
			z + rng.randf_range(-0.55, 0.55)),
			Vector3(0.38, 0.09, 0.32), p["soil_rich"],
			Vector3(0.0, rng.randf_range(0.0, TAU), 0.0))


static func _eggplant(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "eggplant")
	var s: float = rng.randf_range(0.9, 1.15)
	plant.scale = Vector3.ONE * s
	# Short trunk forking into three or four fruiting branches.
	_cyl(plant, Vector3(0.0, 0.18, 0.0), 0.06, 0.36, p["stem_green"])
	var branch_count: int = rng.randi_range(3, 4)
	for i: int in branch_count:
		var a: float = TAU * float(i) / float(branch_count) + _j(rng, 0.45)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var fork: Vector3 = Vector3(0.0, 0.34, 0.0)
		var tip: Vector3 = dir * rng.randf_range(0.38, 0.50) + Vector3(0.0, rng.randf_range(0.58, 0.72), 0.0)
		_rod(plant, fork, tip, 0.040, p["stem_green"])
		# Two broad curved leaves per branch, alternating shades.
		for k: int in 2:
			var base_p: Vector3 = fork.lerp(tip, 0.55 + float(k) * 0.35)
			_curved_leaf(plant, base_p, a + _j(rng, 0.7), rng.randf_range(0.48, 0.60),
				0.34, rng.randf_range(0.35, 0.60), rng.randf_range(-0.35, -0.10),
				p["leaf_deep"] if (i + k) % 2 == 0 else p["leaf_mid"])
		# One elongated purple fruit hanging from the branch fork on its stalk.
		var hang: Vector3 = fork.lerp(tip, 0.62)
		_rod(plant, hang, hang + Vector3(0.0, -0.09, 0.0) + Vector3(dir.x * 0.05, 0.0, dir.z * 0.05),
			0.025, p["stem_green"])
		var fruit_pos: Vector3 = hang + dir * 0.09 + Vector3(0.0, -0.20, 0.0)
		_ball(plant, fruit_pos, Vector3(0.115, 0.23, 0.115), p["eggplant"],
			Vector3(dir.z * 0.38, 0.0, -dir.x * 0.38))
		_mi(plant, _cone_mesh, p["leaf_light"], fruit_pos + Vector3(0.0, 0.115, 0.0)
			+ dir * 0.02, Vector3(0.10, 0.07, 0.10))


static func _tomato(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "tomato")
	# Bamboo stake with the main stem tied up it, three lateral branches.
	_cyl(plant, Vector3(0.09, 0.62, 0.05), 0.045, 1.24, p["bamboo_old"])
	_rod(plant, Vector3(0.0, 0.0, 0.0), Vector3(0.07, 1.12, 0.04), 0.050, p["stem_green"])
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.5)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var start: Vector3 = Vector3(0.03, 0.42 + float(i) * 0.22, 0.02)
		var tip: Vector3 = start + dir * rng.randf_range(0.38, 0.48) \
			+ Vector3(0.0, rng.randf_range(0.10, 0.20), 0.0)
		_rod(plant, start, tip, 0.032, p["stem_green"])
		# Pinnate compound leaves at the branch tip and mid-branch.
		_compound_leaf(plant, tip, a + _j(rng, 0.4), rng.randf_range(0.48, 0.58),
			rng.randf_range(-0.15, 0.20),
			p["leaf_mid"] if i % 2 == 0 else p["leaf_deep"], rng)
		_compound_leaf(plant, start.lerp(tip, 0.5), a + PI * 0.5 + _j(rng, 0.4),
			0.42, rng.randf_range(-0.05, 0.25), p["leaf_mid"], rng)
		# A hanging truss: three fruits (two ripe, one green) on short stems.
		var truss: Vector3 = start.lerp(tip, 0.72) + Vector3(0.0, -0.05, 0.0)
		for k: int in 3:
			var off: Vector3 = Vector3(_j(rng, 0.09), -0.10 - float(k % 2) * 0.07, _j(rng, 0.09))
			_rod(plant, truss, truss + off, 0.018, p["stem_green"])
			_ball(plant, truss + off + Vector3(0.0, -0.07, 0.0),
				Vector3(0.13, 0.13, 0.13), p["tomato_green"] if k == 2 else p["tomato"])
	# Crown compound leaf at the stem top.
	_compound_leaf(plant, Vector3(0.07, 1.12, 0.04), rng.randf_range(0.0, TAU),
		0.50, 0.35, p["leaf_light"], rng)


static func _chili(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "chili")
	_cyl(plant, Vector3(0.0, 0.16, 0.0), 0.045, 0.32, p["stem_green"])
	# Three upright branches with narrow pointed leaves and many small peppers
	# hanging at varied tilts, red and green mixed.
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.5)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var tip: Vector3 = Vector3(0.0, 0.30, 0.0) + dir * rng.randf_range(0.26, 0.34) \
			+ Vector3(0.0, rng.randf_range(0.30, 0.42), 0.0)
		_rod(plant, Vector3(0.0, 0.28, 0.0), tip, 0.030, p["stem_green"])
		for k: int in 2:
			var base_p: Vector3 = Vector3(0.0, 0.28, 0.0).lerp(tip, 0.55 + float(k) * 0.4)
			_curved_leaf(plant, base_p, a + _j(rng, 0.9), rng.randf_range(0.30, 0.38),
				0.095, rng.randf_range(0.30, 0.55), rng.randf_range(-0.30, -0.05),
				p["leaf_mid"] if (i + k) % 2 == 0 else p["leaf_light"])
		for k: int in 3:
			var hang: Vector3 = Vector3(0.0, 0.28, 0.0).lerp(tip, 0.45 + float(k) * 0.25)
			var sway: float = rng.randf_range(-0.45, 0.45)
			var pdir: Vector3 = Vector3(sin(a + sway), 0.0, cos(a + sway))
			var mat: BaseMaterial3D = p["chili_red"] if rng.randf() < 0.55 else p["chili_green"]
			_mi(plant, _cone_mesh, mat, hang + pdir * 0.06 + Vector3(0.0, -0.075, 0.0),
				Vector3(0.055, 0.14, 0.055),
				Vector3(PI - rng.randf_range(0.15, 0.5), 0.0, rng.randf_range(-0.3, 0.3)))


static func _okra(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "okra")
	var height: float = rng.randf_range(1.05, 1.30)
	_cyl(plant, Vector3(0.0, height * 0.5, 0.0), 0.06, height, p["stem_green"])
	# Side branches carry large lobed leaves and upright pointed pods.
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.5)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var base_y: float = height * (0.45 + float(i) * 0.16)
		var tip: Vector3 = dir * rng.randf_range(0.34, 0.44) + Vector3(0.0, base_y + 0.16, 0.0)
		_rod(plant, Vector3(0.0, base_y, 0.0), tip, 0.028, p["stem_green"])
		_lobed_leaf(plant, tip + dir * 0.20 + Vector3(0.0, 0.10, 0.0), a,
			rng.randf_range(0.48, 0.58), rng.randf_range(-0.55, -0.35),
			p["leaf_mid"] if i % 2 == 0 else p["leaf_light"])
		# Upright tapered pod at the leaf axil.
		var pod_pos: Vector3 = tip * 0.8 + Vector3(0.0, 0.10, 0.0)
		_mi(plant, _cone_mesh, p["okra_pod"], pod_pos, Vector3(0.065, 0.21, 0.065),
			Vector3(rng.randf_range(-0.25, 0.25), 0.0, rng.randf_range(-0.25, 0.25)))
	# Crown shoot: two small lobed leaves at the top.
	_lobed_leaf(plant, Vector3(0.10, height + 0.06, 0.02), rng.randf_range(0.0, TAU),
		0.40, -0.35, p["leaf_light"])
	_lobed_leaf(plant, Vector3(-0.09, height - 0.02, -0.04), rng.randf_range(0.0, TAU),
		0.36, -0.45, p["leaf_mid"])


static func _pechay(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	_pechay_v2(root, at, p, rng)


static func _trellis(root: Node3D, x0: float, x1: float, z: float, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var posts: int = 7
	for i: int in posts:
		var x: float = x0 + (x1 - x0) * float(i) / float(posts - 1)
		_cyl(root, Vector3(x, 0.95, z), 0.075, 1.90, p["bamboo_old"])
	for rail_y: float in [0.85, 1.45, 1.88]:
		_rod(root, Vector3(x0, rail_y, z), Vector3(x1, rail_y, z), 0.05, p["bamboo"])
	# Cross lashings read as warmth at garden distance and cost one rod each.
	for i: int in posts:
		var x: float = x0 + (x1 - x0) * float(i) / float(posts - 1)
		_rod(root, Vector3(x - 0.22, 1.90, z), Vector3(x + 0.22, 1.55, z), 0.035, p["bamboo"])
	var vines: int = 11
	for i: int in vines:
		var x: float = x0 + 0.8 + float(i) * ((x1 - x0 - 1.6) / float(vines - 1)) + _j(rng, 0.15)
		var vine: Node3D = _pivot(root, Vector3(x, 0.20, z))
		# Climbing stem zig-zags up the frame in three reaches.
		var pts: Array[Vector3] = [
			Vector3.ZERO,
			Vector3(_j(rng, 0.06), 0.55, _j(rng, 0.05)),
			Vector3(_j(rng, 0.06), 1.05, _j(rng, 0.05)),
			Vector3(_j(rng, 0.05), 1.58, _j(rng, 0.04)),
		]
		for s_i: int in 3:
			_rod(vine, pts[s_i], pts[s_i + 1], 0.028, p["stem_green"])
			# One short lateral shoot per reach, kept close to the stem so the
			# frame reads as connected growth, not crossed rectangles.
			var side_dir: Vector3 = Vector3(sin(0.9 if s_i % 2 == 0 else -0.9), 0.0, 0.55).normalized()
			_rod(vine, pts[s_i + 1], pts[s_i + 1] + side_dir * 0.18 + Vector3(0.0, 0.07, 0.06),
				0.020, p["stem_green"])
		# Leaves at four heights on alternating faces of the frame (front/back
		# depth breaks the flat tangled look): ampalaya gets lobed blades,
		# beans get broader curved ones.
		var is_ampalaya: bool = i % 2 == 0
		for k: int in 4:
			var ly: float = 0.45 + float(k) * 0.34
			var depth_off: float = 0.16 if k % 2 == 0 else -0.13
			var side: float = 1.0 if (k + i) % 2 == 0 else -1.0
			var centre_p: Vector3 = Vector3(side * 0.22, ly, depth_off)
			if is_ampalaya:
				_lobed_leaf(vine, centre_p, side * 1.1 + _j(rng, 0.3),
					rng.randf_range(0.36, 0.44), rng.randf_range(-0.55, -0.30), p["leaf_mid"])
			else:
				_curved_leaf(vine, Vector3(0.0, ly - 0.06, depth_off * 0.5),
					side * 1.15 + _j(rng, 0.3), rng.randf_range(0.40, 0.48), 0.26,
					rng.randf_range(0.25, 0.45), rng.randf_range(-0.45, -0.20), p["leaf_mid"])
		if is_ampalaya:
			_tag(vine, "bitter_gourd")
			# Three pale warty fruit hanging from leaf axils on short stalks.
			for k: int in 3:
				var hy: float = 0.70 + float(k) * 0.34
				var hx: float = 0.16 if k % 2 == 0 else -0.14
				var hang_top: Vector3 = Vector3(hx * 0.5, hy + 0.14, 0.10)
				_rod(vine, hang_top, hang_top + Vector3(hx * 0.4, -0.10, 0.04), 0.018, p["stem_green"])
				_ball(vine, hang_top + Vector3(hx * 0.45, -0.30, 0.05),
					Vector3(0.095, 0.30, 0.095), p["bittermelon"],
					Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.20, 0.20)))
		else:
			_tag(vine, "string_beans")
			# Two tied clusters of long thin pods hanging from the top rails.
			for cluster: int in 2:
				var top_y: float = 1.45 - float(cluster) * 0.30
				var base_x: float = -0.08 + float(cluster) * 0.20
				for k: int in 5:
					var bx: float = base_x + float(k) * 0.048 + _j(rng, 0.015)
					var pod_len: float = rng.randf_range(0.44, 0.60)
					_cyl(vine, Vector3(bx, top_y - pod_len * 0.5, 0.10 + _j(rng, 0.04)),
						0.032, pod_len, p["bean_green"])


static func _squash_patch(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	_squash_v2(root, at, p, rng)


static func _pineapple_leaf(
	parent: Node3D, base: Vector3, yaw: float, length: float, width: float,
	rise_elev: float, tip_elev: float, mat: BaseMaterial3D, roll: float
) -> void:
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var mid1: Vector3 = base + dir * (length * 0.42 * cos(rise_elev)) \
		+ Vector3(0.0, length * 0.42 * sin(rise_elev), 0.0)
	var mid_elev: float = lerpf(rise_elev, tip_elev, 0.5)
	var mid2: Vector3 = mid1 + dir * (length * 0.33 * cos(mid_elev)) \
		+ Vector3(0.0, length * 0.33 * sin(mid_elev), 0.0)
	var tip: Vector3 = mid2 + dir * (length * 0.25 * cos(tip_elev)) \
		+ Vector3(0.0, length * 0.25 * sin(tip_elev), 0.0)
	_seg_box(parent, base, mid1, width, mat, roll)
	_seg_box(parent, mid1, mid2, width * 0.68, mat, roll)
	_seg_box(parent, mid2, tip, width * 0.34, mat, roll)


static func _pineapple_v2(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "pineapple")
	plant.scale = Vector3.ONE * rng.randf_range(0.95, 1.2)
	_ball(plant, Vector3(0.0, 0.05, 0.0), Vector3(0.36, 0.13, 0.36), p["soil_rich"])
	# Three rosette rings: long arching outer leaves, upright inner spike.
	# Outer ring uses two-segment curved leaves and slightly fewer blades:
	# at gameplay distance the silhouette is unchanged, and 36 plants stop
	# dominating the farm's instance count (Phase 2.8 profile).
	var rings: Array = [
		[7, 1.08, 0.15, -0.62, 0.085],
		[6, 0.84, 0.48, -0.20, 0.078],
		[5, 0.64, 0.85, 0.30, 0.068],
	]
	for ring_i: int in rings.size():
		var ring: Array = rings[ring_i] as Array
		var count: int = int(ring[0])
		for i: int in count:
			var a: float = TAU * float(i) / float(count) + float(ring_i) * 0.35 + _j(rng, 0.18)
			var mat: BaseMaterial3D = p["pineapple_leaf"] if (i + ring_i) % 2 == 0 else p["leaf_deep"]
			if ring_i == 2 and i % 2 == 0:
				mat = p["leaf_mid"]
			var leaf_base: Vector3 = Vector3(0.0, 0.10 + float(ring_i) * 0.035, 0.0)
			if ring_i == 0:
				_curved_leaf(plant, leaf_base, a,
					float(ring[1]) * rng.randf_range(0.9, 1.12), float(ring[4]),
					float(ring[2]), float(ring[3]), mat,
					0.65 if i % 2 == 0 else -0.65)
			else:
				_pineapple_leaf(plant, leaf_base, a,
					float(ring[1]) * rng.randf_range(0.9, 1.12), float(ring[4]),
					float(ring[2]), float(ring[3]), mat,
					0.65 if i % 2 == 0 else -0.65)
	# Central fruit on its stalk: the Polyfork crosshatched pineapple
	# (CC BY 4.0) with a procedural fallback of the same silhouette.
	_cyl(plant, Vector3(0.0, 0.26, 0.0), 0.055, 0.34, p["stem_green"])
	var fruit_pivot: Node3D = _pivot(plant, Vector3(0.0, 0.34, 0.0))
	if _place_imported(fruit_pivot, "pineapple", 0.48) == null:
		_ball(plant, Vector3(0.0, 0.52, 0.0), Vector3(0.30, 0.44, 0.30), p["pineapple_fruit"])
		for i: int in 6:
			var a: float = TAU * float(i) / 6.0
			_mi(plant, _cone_mesh, p["pineapple_leaf"],
				Vector3(cos(a) * 0.07, 0.82, sin(a) * 0.07), Vector3(0.09, 0.26, 0.09),
				Vector3(sin(a) * 0.45, 0.0, -cos(a) * 0.45))


static func _cassava_v2(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU), rng.randf_range(-0.05, 0.05))
	_tag(plant, "cassava")
	_cyl(plant, Vector3(0.0, 0.55, 0.0), 0.09, 1.10, p["cassava_stem"])
	for ring_y: float in [0.35, 0.65, 0.95]:
		_cyl(plant, Vector3(0.0, ring_y, 0.0), 0.105, 0.05, p["trunk_grey"])
	var fork_base: Vector3 = Vector3(0.0, 1.05, 0.0)
	var tips: Array[Vector3] = [Vector3(0.0, 1.72, 0.0)]
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.4)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var tip: Vector3 = fork_base + dir * rng.randf_range(0.30, 0.42) \
			+ Vector3(0.0, rng.randf_range(0.55, 0.75), 0.0)
		_rod(plant, fork_base, tip, 0.045, p["cassava_stem"])
		tips.append(tip)
	for tip_i: int in tips.size():
		var tip: Vector3 = tips[tip_i]
		var out_dir: Vector3 = Vector3(tip.x, 0.0, tip.z)
		if out_dir.length() < 0.1:
			out_dir = Vector3.RIGHT
		out_dir = out_dir.normalized()
		var palm_base: Vector3 = tip + out_dir * 0.34 + Vector3(0.0, 0.12, 0.0)
		_rod(plant, tip, palm_base, 0.028, p["stem_green"])
		var fan_yaw: float = atan2(out_dir.x, out_dir.z)
		for k: int in 7:
			var spread: float = -0.95 + float(k) * (1.90 / 6.0) + _j(rng, 0.12)
			_curved_leaf(plant, palm_base, fan_yaw + spread,
				rng.randf_range(0.55, 0.70), 0.105,
				rng.randf_range(0.25, 0.55), rng.randf_range(-0.65, -0.30),
				p["leaf_yellowgreen"] if (k + tip_i) % 2 == 0 else p["leaf_mid"],
				0.45 if k % 2 == 0 else -0.45)


static func _gabi_fill(plant: Node3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.55)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var perp: Vector3 = Vector3(dir.z, 0.0, -dir.x)
		var stalk_top: Vector3 = dir * rng.randf_range(0.28, 0.40) \
			+ Vector3(0.0, rng.randf_range(0.58, 0.78), 0.0)
		_rod(plant, Vector3(0.0, 0.02, 0.0), stalk_top, 0.10, p["stem_green"])
		var tilt: float = rng.randf_range(-0.55, -0.32)
		var blade_centre: Vector3 = stalk_top + dir * 0.30 + Vector3(0.0, 0.06, 0.0)
		_ball(plant, blade_centre, Vector3(0.95, 0.11, 1.10), p["gabi_leaf"],
			Vector3(tilt, atan2(dir.x, dir.z), 0.0))
		for side: float in [-1.0, 1.0]:
			var lobe_pos: Vector3 = blade_centre + perp * (0.26 * side) \
				- dir * 0.08 + Vector3(0.0, 0.05, 0.0)
			_ball(plant, lobe_pos, Vector3(0.58, 0.10, 0.68), p["gabi_leaf"],
				Vector3(tilt, atan2(dir.x, dir.z) + side * 0.4, 0.0))
		# Pale midrib and two side veins laid on the blade surface.
		var junction: Vector3 = stalk_top + dir * 0.10 + Vector3(0.0, 0.09, 0.0)
		_seg_box(plant, junction, blade_centre + dir * 0.44 + Vector3(0.0, 0.05, 0.0),
			0.045, p["leaf_light"])
		for side: float in [-1.0, 1.0]:
			var vein_tip: Vector3 = blade_centre + perp * (0.30 * side) \
				+ dir * 0.16 + Vector3(0.0, 0.05, 0.0)
			_seg_box(plant, junction, vein_tip, 0.032, p["leaf_light"])


## One flattened, pointed leaf lobe: a cone laid along its direction, tip
## outward. `elev` is the tip elevation angle (radians, up positive).
## (Phase 2.8F prototype geometry, integrated in 2.8G.)
static func _lobe_cone(
	parent: Node3D, base: Vector3, yaw: float, length: float, width: float,
	elev: float, mat: BaseMaterial3D, roll: float
) -> void:
	var dir: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var centre: Vector3 = base + dir * (length * 0.5 * cos(elev)) \
		+ Vector3(0.0, length * 0.5 * sin(elev), 0.0)
	_mi(parent, _cone_mesh, mat, centre, Vector3(width, length, width * 0.22),
		Vector3(PI * 0.5 - elev, yaw, roll))


## One palmate papaya blade: seven tapering lobes fanning from one junction
## (centre lobe longest), each a flattened pointed cone with a slight roll.
static func _palmate_blade(
	parent: Node3D, junction: Vector3, yaw: float, size: float,
	droop: float, mat: BaseMaterial3D, rng: RandomNumberGenerator
) -> void:
	for k: int in range(-3, 4):
		var spread: float = float(k) * 0.30 + rng.randf_range(-0.06, 0.06)
		var llen: float = size * (1.0 - absf(float(k)) * 0.10) * rng.randf_range(0.92, 1.05)
		var elev: float = droop - absf(float(k)) * 0.08
		_lobe_cone(parent, junction, yaw + spread, llen, 0.30, elev, mat,
			0.35 if k % 2 == 0 else -0.35)


static func _papaya_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_mulch_disc(root, at, 0.9, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU), rng.randf_range(-0.04, 0.04))
	_tag(tree, "papaya")
	# One tapered trunk with subtle ring bands (the old stacked segments
	# read as separated pots at close range).
	_cyl(tree, Vector3(0.0, 1.68, 0.0), 0.27, 3.35, p["trunk_grey"], true)
	for ring_y: float in [0.55, 1.10, 1.65, 2.20, 2.75]:
		_cyl(tree, Vector3(0.0, ring_y, 0.0), 0.285 - ring_y * 0.012, 0.045, p["trunk_brown"])
	var top_y: float = 3.35
	# Palmate crown (Phase 2.8F prototype, integrated 2.8G): long petioles
	# radiate from the trunk top; each ends in a banner of seven lobes fanning
	# from one junction. Mature outer leaves droop, young leaves stand upright
	# near the centre -- layered depth instead of a flat fan.
	for i: int in 7:
		var a: float = TAU * float(i) / 7.0 + rng.randf_range(-0.2, 0.2)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var junction: Vector3 = dir * rng.randf_range(1.0, 1.2) \
			+ Vector3(0.0, top_y + rng.randf_range(0.35, 0.55), 0.0)
		_rod(tree, Vector3(0.0, top_y, 0.0), junction, 0.042, p["stem_green"])
		var mat: BaseMaterial3D = p["leaf_yellowgreen"] if i % 2 == 0 else p["leaf_mid"]
		_palmate_blade(tree, junction, a, rng.randf_range(0.95, 1.15),
			rng.randf_range(-0.72, -0.42), mat, rng)
	# Mid ring: shorter petioles, gentler droop.
	for i: int in 5:
		var a: float = TAU * float(i) / 5.0 + 0.4
		var junction: Vector3 = Vector3(sin(a) * 0.55, top_y + 0.62, cos(a) * 0.55)
		_rod(tree, Vector3(0.0, top_y + 0.1, 0.0), junction, 0.034, p["stem_green"])
		_palmate_blade(tree, junction, a, rng.randf_range(0.72, 0.88),
			rng.randf_range(-0.25, 0.05), p["leaf_mid"], rng)
	# Young upright leaves clustered at the crown centre.
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + 0.3
		var junction: Vector3 = Vector3(sin(a) * 0.18, top_y + 0.42, cos(a) * 0.18)
		_rod(tree, Vector3(0.0, top_y + 0.15, 0.0), junction, 0.030, p["stem_green"])
		_palmate_blade(tree, junction, a, rng.randf_range(0.55, 0.70),
			rng.randf_range(0.25, 0.55), p["leaf_light"], rng)
	for i: int in 7:
		var a: float = rng.randf_range(0.0, TAU)
		var y: float = 1.30 + float(i % 3) * 0.42
		var fmat: BaseMaterial3D = p["papaya_fruit"] if i % 3 != 2 else p["tomato_green"]
		# Fruit sits half-embedded against the trunk, never floating off it.
		_ball(tree, Vector3(cos(a) * 0.15, y, sin(a) * 0.15),
			Vector3(0.17, 0.24, 0.17), fmat, Vector3(_j(rng, 0.3), 0.0, _j(rng, 0.3)))
	_capsule_collider(body, at + Vector3(0.0, 1.55, 0.0), 0.14, 3.10)


static func _squash_v2(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	for i: int in 9:
		var pos: Vector3 = at + Vector3(_j(rng, 1.15), 0.10, _j(rng, 4.6))
		var vine: Node3D = _pivot(root, pos, rng.randf_range(0.0, TAU))
		_tag(vine, "squash")
		var run_toward: float = rng.randf_range(0.0, TAU)
		var run_dir: Vector3 = Vector3(sin(run_toward), 0.0, cos(run_toward))
		var mid_ground: Vector3 = run_dir * rng.randf_range(0.5, 0.7) + Vector3(0.0, -0.04, 0.0)
		var end_ground: Vector3 = mid_ground + run_dir * rng.randf_range(0.4, 0.6) \
			+ Vector3(_j(rng, 0.2), -0.06, _j(rng, 0.2))
		_rod(vine, Vector3.ZERO, mid_ground, 0.05, p["stem_green"])
		_rod(vine, mid_ground, end_ground, 0.04, p["stem_green"])
		_ball(vine, mid_ground, Vector3(0.13, 0.10, 0.13), p["stem_green"])
		_lobed_leaf(vine, Vector3(0.0, 0.16, 0.0), rng.randf_range(0.0, TAU),
			rng.randf_range(0.75, 0.90), -0.18, p["squash_leaf"])
		_lobed_leaf(vine, mid_ground + Vector3(0.0, 0.14, 0.0), rng.randf_range(0.0, TAU),
			rng.randf_range(0.65, 0.80), -0.22,
			p["leaf_mid"] if i % 2 == 0 else p["squash_leaf"])
		_lobed_leaf(vine, end_ground + Vector3(0.0, 0.12, 0.0), rng.randf_range(0.0, TAU),
			rng.randf_range(0.55, 0.70), -0.28, p["squash_leaf"])
		# Pale centre vein on the crown leaf.
		_seg_box(vine, Vector3(0.0, 0.22, 0.0),
			Vector3(run_dir.x * 0.4, 0.20, run_dir.z * 0.4), 0.05, p["leaf_light"])
		_mi(vine, _cone_mesh, p["blossom"], end_ground + Vector3(0.12, 0.16, 0.06),
			Vector3(0.20, 0.10, 0.20), Vector3(0.3, rng.randf_range(0.0, TAU), 0.2))
		_ball(vine, end_ground + Vector3(0.12, 0.20, 0.06),
			Vector3(0.08, 0.06, 0.08), p["squash_orange"])
	for i: int in 7:
		var pos: Vector3 = at + Vector3(_j(rng, 1.0), 0.16, _j(rng, 4.4))
		_ball(root, pos + Vector3(0.0, 0.03, 0.0),
			Vector3(0.36, 0.26, 0.36), p["squash_orange"])
		# Ribs: five proud strips around the fruit.
		for rib: int in 5:
			var ra: float = TAU * float(rib) / 5.0 + _j(rng, 0.15)
			var rib_pos: Vector3 = pos + Vector3(cos(ra) * 0.165, 0.05, sin(ra) * 0.165)
			_bx(root, rib_pos, Vector3(0.020, 0.18, 0.07), p["squash_dark"], -ra)


static func _pechay_v2(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "pechay")
	plant.scale = Vector3.ONE * rng.randf_range(0.85, 1.25)
	_cyl(plant, Vector3(0.0, 0.06, 0.0), 0.12, 0.12, p["pechay_stem"])
	# Outer ring: pale stalk third flowing into a broad curved green blade.
	for i: int in 6:
		var a: float = TAU * float(i) / 6.0 + _j(rng, 0.35)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var base_p: Vector3 = dir * 0.05 + Vector3(0.0, 0.07, 0.0)
		var mid: Vector3 = base_p + dir * 0.17 + Vector3(0.0, 0.09, 0.0)
		var tip: Vector3 = base_p + dir * rng.randf_range(0.38, 0.46) \
			+ Vector3(0.0, rng.randf_range(-0.03, 0.03), 0.0)
		_seg_box(plant, base_p, mid, 0.22, p["pechay_stem"])
		_seg_box(plant, mid, tip, 0.34, p["pechay"])
	# Inner upright leaves and a small pale heart.
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + _j(rng, 0.4) + 0.5
		_curved_leaf(plant, Vector3(0.0, 0.10, 0.0), a,
			rng.randf_range(0.36, 0.44), 0.24, rng.randf_range(0.80, 1.05),
			rng.randf_range(0.20, 0.40), p["pechay_light"])
	_ball(plant, Vector3(0.0, 0.14, 0.0), Vector3(0.20, 0.13, 0.20), p["pechay_light"])


static func _sweet_potato_v2(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var patch: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(patch, "sweet_potato")
	_ball(patch, Vector3(0.0, 0.05, 0.0), Vector3(0.55, 0.20, 0.55), p["soil_rich"])
	_ball(patch, Vector3(0.0, 0.16, 0.0), Vector3(0.80, 0.28, 0.80), p["sweetpotato_leaf"])
	for v: int in 5:
		var a: float = TAU * float(v) / 5.0 + _j(rng, 0.5)
		var dir: Vector3 = Vector3(sin(a), 0.0, cos(a))
		var reach: float = rng.randf_range(0.95, 1.25)
		var mid_p: Vector3 = dir * (reach * 0.55) + Vector3(0.0, 0.07, 0.0)
		var tip_p: Vector3 = dir * reach + Vector3(_j(rng, 0.15), 0.15, _j(rng, 0.15))
		_rod(patch, Vector3(0.0, 0.09, 0.0), mid_p, 0.045, p["stem_green"])
		_rod(patch, mid_p, tip_p, 0.038, p["stem_green"])
		for k: int in 4:
			var stalk_base: Vector3 = mid_p.lerp(tip_p, 0.10 + float(k) * 0.27)
			# Leaves sit OFF the vine line on visible petioles, alternating
			# sides, so from overhead the vine-leaf connections read clearly.
			var perp_off: Vector3 = Vector3(dir.z, 0.0, -dir.x) * (0.11 if k % 2 == 0 else -0.11)
			var leaf_pos: Vector3 = stalk_base + perp_off + Vector3(_j(rng, 0.05), 0.17, _j(rng, 0.05))
			# Visible petiole from vine to leaf underside.
			_rod(patch, stalk_base, leaf_pos + Vector3(0.0, -0.03, 0.0), 0.028, p["stem_green"])
			var mat: BaseMaterial3D = p["sweetpotato_leaf"]
			if rng.randf() < 0.35:
				mat = p["sweetpotato_leaf_purple"]
			elif rng.randf() < 0.35:
				mat = p["leaf_mid"]
			var lyaw: float = rng.randf_range(0.0, TAU)
			_ball(patch, leaf_pos, Vector3(0.58, 0.10, 0.64), mat,
				Vector3(rng.randf_range(-0.35, -0.10), lyaw, 0.0))
			# Pointed heart tip toward the leaf's facing.
			var tip_off: Vector3 = Vector3(sin(lyaw), 0.0, cos(lyaw)) * 0.34
			_ball(patch, leaf_pos + tip_off + Vector3(0.0, -0.01, 0.0),
				Vector3(0.30, 0.08, 0.34), mat,
				Vector3(rng.randf_range(-0.35, -0.10), lyaw, 0.0))


## Shared mango leaf blade (Phase 2.9A prototype geometry, integrated 2.9B):
## unit length along +Z from the base, widest (~0.22) just past the middle,
## pointed at both ends, a raised midrib ridge (V-fold), a gentle
## arch-to-droop centreline and a slight twist to the tip.
static func _build_mango_leaf_mesh() -> ArrayMesh:
	var stations: Array[float] = [0.0, 0.16, 0.38, 0.62, 0.84, 1.0]
	var lefts: Array[Vector3] = []
	var mids: Array[Vector3] = []
	var rights: Array[Vector3] = []
	for t: float in stations:
		var profile: float = sin(PI * pow(t, 0.78))
		var hw: float = 0.11 * pow(profile, 0.85)
		var arc: float = 0.10 * sin(PI * t) - 0.20 * t * t * t
		var ridge: float = 0.055 * profile
		var y_mid: float = arc + ridge
		var y_edge: float = arc - 0.018 * profile
		var twist: float = 0.35 * t
		var cs: float = cos(twist)
		var sn: float = sin(twist)
		var rows: Array[Vector3] = []
		for pair: Array in [[-hw, y_edge], [0.0, y_mid], [hw, y_edge]]:
			var dx: float = float(pair[0])
			var dy: float = float(pair[1]) - arc
			rows.append(Vector3(dx * cs - dy * sn, arc + dx * sn + dy * cs, t))
		lefts.append(rows[0])
		mids.append(rows[1])
		rights.append(rows[2])
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in stations.size() - 1:
		# Left strip (upward winding), then right strip across the ridge.
		st.add_vertex(lefts[i])
		st.add_vertex(lefts[i + 1])
		st.add_vertex(mids[i])
		st.add_vertex(mids[i])
		st.add_vertex(lefts[i + 1])
		st.add_vertex(mids[i + 1])
		st.add_vertex(mids[i])
		st.add_vertex(mids[i + 1])
		st.add_vertex(rights[i])
		st.add_vertex(rights[i])
		st.add_vertex(mids[i + 1])
		st.add_vertex(rights[i + 1])
	st.index()
	st.generate_normals()
	return st.commit() as ArrayMesh


## Collects the transforms of one terminal mango spray (Phase 2.9B
## refinements applied: centre elevation capped so upper sprays angle
## outward instead of fountaining, leaf elevation clamped likewise).
## Transforms are grouped by tone key ("deep"/"mid"/"light") for merging.
static func _mango_spray_xf(
	by_tone: Dictionary, base: Vector3, centre_dir: Vector3, count: int,
	len_min: float, len_max: float, rng: RandomNumberGenerator
) -> void:
	var cyaw: float = atan2(centre_dir.x, centre_dir.z)
	var celev: float = minf(asin(clampf(centre_dir.y, -1.0, 1.0)), 0.62)
	for i: int in count:
		var yaw: float = cyaw + rng.randf_range(-1.0, 1.0)
		var elev: float = clampf(celev + rng.randf_range(-0.75, 0.35), -0.95, 0.95)
		var length: float = rng.randf_range(len_min, len_max)
		var width: float = length * rng.randf_range(0.23, 0.29)
		var roll_pick: float = rng.randf()
		var tone: String = "mid" if roll_pick < 0.42 else ("deep" if roll_pick < 0.74 else "light")
		var xf: Transform3D = Transform3D(
			Basis.from_euler(Vector3(-elev, yaw, rng.randf_range(-0.6, 0.6)))
				* Basis.from_scale(Vector3(width / 0.22, length, length)),
			base)
		(by_tone[tone] as Array).append(xf)


## Merges each tone's leaf transforms into ONE ArrayMesh (one MeshInstance3D
## per tone per tree) instead of hundreds of leaf nodes. Identical leaf
## geometry is preserved; the farm's static batcher then merges the clumps
## with everything else as before.
static func _mango_leaf_clumps(tree: Node3D, by_tone: Dictionary, p: Dictionary) -> void:
	for tone: String in ["deep", "mid", "light"]:
		var xfs: Array = by_tone[tone] as Array
		if xfs.is_empty():
			continue
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for xf: Transform3D in xfs:
			st.append_from(_mango_leaf_mesh, 0, xf)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = p["mango_leaf_" + tone] as BaseMaterial3D
		tree.add_child(mi)


## Mango (Phase 2.9B, from the approved 2.9A prototype): woody trunk ->
## five secondary limbs -> four tertiary branches each with continuation
## twigs -> terminal sprays of the shared lanceolate blade. Fruit clusters
## hang from actual tertiary branch points at the baseline heights/scale.
## Bark vertex colour (Phase 2.9C prototype, integrated 2.9D): warm browns
## modulated by slow angular waves (longitudinal grooves) and patch noise,
## darkened toward the base. `along` is distance along the limb/trunk.
static func _mango_bark_color(angle: float, along: float, seed_off: float, t01: float) -> Color:
	var groove: float = 0.5 + 0.5 * sin(angle * 3.0 + along * 2.0 + seed_off)
	var patch: float = 0.5 + 0.5 * sin(angle * 5.0 - along * 3.0 + seed_off * 1.7)
	var c: Color = Color(0.275, 0.185, 0.110).lerp(
		Color(0.520, 0.375, 0.235), clampf(groove * 0.75 + patch * 0.35, 0.0, 1.0))
	var shade: float = 0.82 + 0.18 * t01
	return Color(c.r * shade, c.g * shade, c.b * shade)


## Appends one bark tube (spine points + radii) into a SurfaceTool with
## vertex colours: radius modulated by slow angular waves so longitudinal
## grooves/ridges run along the wood, never across it.
static func _mango_add_tube(
	st: SurfaceTool, points: Array, radii: Array, radial: int, seed_off: float,
	noise_scale: float = 1.0, noise_ramp: float = 0.0
) -> void:
	var ring_pos: Array = []
	var ring_col: Array = []
	var along: float = 0.0
	for i: int in points.size():
		var pt: Vector3 = points[i] as Vector3
		if i > 0:
			along += pt.distance_to(points[i - 1] as Vector3)
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] as Vector3 - pt).normalized()
		elif i == points.size() - 1:
			tangent = (pt - (points[i - 1] as Vector3)).normalized()
		else:
			tangent = ((points[i + 1] as Vector3) - (points[i - 1] as Vector3)).normalized()
		var ref: Vector3 = Vector3.UP if absf(tangent.y) < 0.9 else Vector3.RIGHT
		var nrm: Vector3 = (ref - tangent * ref.dot(tangent)).normalized()
		var binrm: Vector3 = tangent.cross(nrm).normalized()
		var t01: float = float(i) / float(maxi(points.size() - 1, 1))
		# Groove noise fades in from the buried base (branches pass a ramp):
		# the emergence ring stays round instead of triangulating (2.9F).
		var nscale: float = noise_scale
		if noise_ramp > 0.0:
			nscale *= lerpf(0.15, 1.0, smoothstep(0.0, noise_ramp, t01))
		var pos_row: Array = []
		var col_row: Array = []
		for j: int in radial + 1:
			var ang: float = TAU * float(j) / float(radial)
			var g: float = 1.0 + nscale * (0.09 * sin(ang * 3.0 + along * 2.0 + seed_off) \
				+ 0.05 * sin(ang * 7.0 - along * 3.9 + seed_off * 1.7))
			var dirv: Vector3 = nrm * cos(ang) + binrm * sin(ang)
			pos_row.append(pt + dirv * (float(radii[i]) * g))
			col_row.append(_mango_bark_color(ang, along, seed_off, t01))
		ring_pos.append(pos_row)
		ring_col.append(col_row)
	for i: int in points.size() - 1:
		var row0: Array = ring_pos[i] as Array
		var row1: Array = ring_pos[i + 1] as Array
		var crow0: Array = ring_col[i] as Array
		var crow1: Array = ring_col[i + 1] as Array
		for j: int in radial:
			var a: Vector3 = row0[j] as Vector3
			var b: Vector3 = row0[j + 1] as Vector3
			var c: Vector3 = row1[j] as Vector3
			var d: Vector3 = row1[j + 1] as Vector3
			var ca: Color = crow0[j] as Color
			var cb: Color = crow0[j + 1] as Color
			var cc: Color = crow1[j] as Color
			var cd: Color = crow1[j + 1] as Color
			st.set_color(ca)
			st.add_vertex(a)
			st.set_color(cc)
			st.add_vertex(c)
			st.set_color(cb)
			st.add_vertex(b)
			st.set_color(cb)
			st.add_vertex(b)
			st.set_color(cc)
			st.add_vertex(c)
			st.set_color(cd)
			st.add_vertex(d)


## One woody branch as a curved tapered tube drawn into the shared bark
## SurfaceTool. The base sits deep inside the parent wood and the radius
## ramps in from near-zero to full working diameter over the first half of
## the spine (Phase 2.9F): no collar bulge, no abrupt shoulder where the
## branch emerges -- the silhouette reads as grown, not inserted.
static func _mango_add_branch(
	st: SurfaceTool, from_p: Vector3, ctrl: Vector3, to_p: Vector3,
	r_base: float, r_tip: float, seed_off: float, radial: int = 7,
	rings: int = 5, noise_scale: float = 1.0
) -> void:
	var pts: Array = []
	var radii: Array = []
	for i: int in rings:
		var t: float = float(i) / float(rings - 1)
		pts.append(from_p.lerp(ctrl, t).lerp(ctrl.lerp(to_p, t), t))
		var grow: float = 0.22 + 0.78 * smoothstep(0.0, 0.55, t)
		var r: float = lerpf(r_base, r_tip, pow(t, 0.85)) * grow
		radii.append(r)
	_mango_add_tube(st, pts, radii, radial, seed_off, noise_scale, 0.45)


static func _mango_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator, s: float
) -> void:
	_mulch_disc(root, at, 1.5 * s, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(tree, "mango")
	# Woody structure (Phase 2.9C prototype, integrated 2.9D): one merged
	# vertex-coloured bark mesh -- flared trunk tube plus curved tapered
	# branches. The foliage and fruit below are the approved 2.9B builds.
	var bark: SurfaceTool = SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spine_y: Array[float] = [-0.18, 0.02, 0.30, 0.55, 0.85, 1.25, 1.75, 2.15, 2.40, 2.58]
	var spine_r: Array[float] = [0.66, 0.60, 0.48, 0.39, 0.32, 0.27, 0.235, 0.21, 0.185, 0.16]
	var spine_pts: Array = []
	var spine_radii: Array = []
	for i: int in spine_y.size():
		var sy: float = spine_y[i]
		spine_pts.append(Vector3(0.045 * sin(sy * 1.4), sy, 0.035 * cos(sy * 1.15)) * s)
		spine_radii.append(spine_r[i] * s)
	_mango_add_tube(bark, spine_pts, spine_radii, 10, 0.0, 0.8)
	var trunk_top: Vector3 = Vector3(0.0, 2.05 * s, 0.0)
	var limb_ends: Array[Vector3] = [
		Vector3(0.0, 3.45, 0.0) * s, Vector3(1.60, 3.10, 0.40) * s,
		Vector3(-1.50, 3.20, -0.35) * s, Vector3(0.35, 3.85, -1.00) * s,
		Vector3(-0.55, 2.90, 1.30) * s,
	]
	# Spray points collected during the build: [position, direction, count, len_min, len_max].
	var spray_points: Array = []
	var fruit_anchors: Array[Vector3] = []
	var seed_off: float = 0.0
	for li: int in limb_ends.size():
		var limb_end: Vector3 = limb_ends[li]
		var limb_dir: Vector3 = (limb_end - trunk_top).normalized()
		# Staggered emergence (2.9F): each limb leaves the trunk axis at its
		# own height instead of converging on one crowded V/X point. The
		# spine starts on the axis deep inside the wood and the radius ramps
		# in gradually (see _mango_add_branch), so the surface transition is
		# continuous. Endpoints/sprays below are unchanged.
		var axis_y: float = [1.90, 1.38, 1.52, 1.72, 1.62][li]
		var limb_base: Vector3 = Vector3(
			0.045 * sin(axis_y * 1.4), axis_y, 0.035 * cos(axis_y * 1.15)) * s
		var limb_ctrl: Vector3 = limb_base.lerp(limb_end, 0.38) + Vector3(0.0, 0.04 * s, 0.0)
		# The two near-vertical central leaders run slightly slimmer so the
		# trunk stays dominant over them (2.9G hierarchy).
		var limb_r: float = 0.155 if li == 0 or li == 3 else 0.175
		_mango_add_branch(bark, limb_base, limb_ctrl, limb_end, limb_r * s, 0.095 * s, seed_off, 10, 9, 0.55)
		seed_off += 1.37
		spray_points.append([limb_end, limb_dir, 9, 0.70, 1.05])
		spray_points.append([trunk_top.lerp(limb_end, 0.32), limb_dir, 5, 0.60, 0.88])
		spray_points.append([trunk_top.lerp(limb_end, 0.55), limb_dir, 6, 0.65, 0.95])
		var cyaw: float = atan2(limb_dir.x, limb_dir.z)
		var celev: float = asin(clampf(limb_dir.y, -1.0, 1.0))
		for k: int in 4:
			var yaw: float = cyaw + [-1.15, -0.4, 0.35, 1.1][k] + rng.randf_range(-0.25, 0.25)
			var elev: float = minf(celev * 0.8 + rng.randf_range(-0.35, 0.15), 0.85)
			var tdir: Vector3 = Vector3(
				sin(yaw) * cos(elev), sin(elev), cos(yaw) * cos(elev)).normalized()
			var tip: Vector3 = limb_end + tdir * rng.randf_range(0.75, 1.10) * s
			# Structural pruning (2.9G): the k=2 tertiary is the redundant
			# inner branch on every limb (nearly parallel to its parent and
			# crowded against neighbours) -- its tube is removed and its
			# sprays ride the limb endpoint instead. Draws below are
			# unchanged, so foliage/fruit transforms are preserved.
			var pruned: bool = k == 2
			if not pruned:
				var t_base: Vector3 = limb_end - tdir * (0.22 * s)
				var t_ctrl: Vector3 = t_base.lerp(tip, 0.45) + Vector3(0.0, 0.05 * s, 0.0)
				_mango_add_branch(bark, t_base, t_ctrl, tip, 0.085 * s, 0.048 * s, seed_off, 7, 7, 0.7)
			seed_off += 0.91
			# Thin continuation twig past the tip so the silhouette breaks
			# irregularly and the spray covers the twig end. Kept only on
			# k=1/k=3 tertiaries; elsewhere its spray rides the tip.
			var twig_end: Vector3 = tip + tdir * rng.randf_range(0.28, 0.42) * s
			if k == 1 or k == 3:
				var w_base: Vector3 = tip - tdir * (0.08 * s)
				_mango_add_branch(bark, w_base, w_base.lerp(twig_end, 0.5), twig_end, 0.045 * s, 0.020 * s, seed_off, 7, 5, 0.8)
			seed_off += 0.53
			var mid42: Vector3 = limb_end.lerp(tip, 0.42)
			var mid72: Vector3 = limb_end.lerp(tip, 0.72)
			var tip_p: Vector3 = tip
			var twig_p: Vector3 = twig_end
			if pruned:
				mid42 = limb_end
				mid72 = limb_end
				tip_p = limb_end
				twig_p = limb_end
			elif k == 0:
				twig_p = tip
			spray_points.append([mid42, tdir, 7, 0.60, 0.90])
			spray_points.append([mid72, tdir, 8, 0.65, 0.95])
			spray_points.append([tip_p, tdir, 9, 0.75, 1.12])
			spray_points.append([twig_p, tdir, 6, 0.60, 0.88])
			if k == 1 and fruit_anchors.size() < 4:
				fruit_anchors.append(limb_end.lerp(tip, 0.55))
	bark.index()
	bark.generate_normals()
	var woody: MeshInstance3D = MeshInstance3D.new()
	woody.mesh = bark.commit()
	woody.material_override = p["mango_bark"] as BaseMaterial3D
	tree.add_child(woody)
	var by_tone: Dictionary = {"deep": [], "mid": [], "light": []}
	for sp: Array in spray_points:
		var sp_pos: Vector3 = sp[0] as Vector3
		var sp_dir: Vector3 = sp[1] as Vector3
		_mango_spray_xf(by_tone, sp_pos + sp_dir * (0.09 * s), sp_dir, int(sp[2]),
			float(sp[3]) * s, float(sp[4]) * s, rng)
	_mango_leaf_clumps(tree, by_tone, p)
	# Fruit clusters (baseline: four clusters of three) hang from actual
	# tertiary branch points.
	for anchor: Vector3 in fruit_anchors:
		var base: Vector3 = anchor + Vector3(0.0, -0.34 * s, 0.0)
		_rod(tree, anchor, base, 0.025 * s, p["stem_green"])
		for i: int in 3:
			var fmat: BaseMaterial3D = p["mango_fruit"] if i < 2 else p["tomato_green"]
			_ball(tree,
				base + Vector3(_j(rng, 0.13) * s, -0.10 * s + _j(rng, 0.08) * s, _j(rng, 0.13) * s),
				Vector3(0.16, 0.20, 0.16) * s, fmat,
				Vector3(_j(rng, 0.4), 0.0, _j(rng, 0.4)))
	_capsule_collider(body, at + Vector3(0.0, 1.10 * s, 0.0), 0.30 * s, 2.20 * s)


static func _calamansi_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_mulch_disc(root, at, 1.1, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(tree, "calamansi")
	_cyl(tree, Vector3(0.0, 0.55, 0.0), 0.24, 1.10, p["trunk_brown"], true)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + _j(rng, 0.4)
		_rod(tree, Vector3(0.0, 1.05, 0.0),
			Vector3(sin(a) * 0.55, 1.45, cos(a) * 0.55), 0.09, p["trunk_brown"])
	_canopy_cluster(tree, Vector3(0.0, 1.58, 0.0), 0.85, 12, 0.52, 0.82,
		[p["leaf_deep"], p["leaf_mid"]], rng, 1.15)
	for i: int in 22:
		var a: float = rng.randf_range(0.0, TAU)
		var r: float = rng.randf_range(0.78, 1.00)
		var pos: Vector3 = Vector3(cos(a) * r, 1.60 + rng.randf_range(-0.62, 0.50), sin(a) * r)
		_ball(tree, pos, Vector3(0.09, 0.09, 0.09), p["calamansi_fruit"])
	_capsule_collider(body, at + Vector3(0.0, 0.80, 0.0), 0.16, 1.60)


static func _rambutan_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_mulch_disc(root, at, 1.5, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(tree, "rambutan")
	_cyl(tree, Vector3(0.0, 1.05, 0.0), 0.42, 2.10, p["trunk_brown"], true)
	_canopy_cluster(tree, Vector3(0.0, 3.05, 0.0), 1.35, 10, 0.95, 1.45,
		[p["leaf_deep"], p["leaf_mid"]], rng, 1.3)
	_canopy_sprigs(tree, Vector3(0.0, 3.05, 0.0), 1.45, 8, p["leaf_mid"], rng)
	for cluster: int in 5:
		var a: float = rng.randf_range(0.0, TAU)
		var hang_from: Vector3 = Vector3(cos(a) * 1.25, 2.85 + _j(rng, 0.3), sin(a) * 1.25)
		var base: Vector3 = hang_from + Vector3(0.0, -0.28, 0.0)
		_rod(tree, hang_from, base, 0.025, p["stem_green"])
		for i: int in 5:
			var fpos: Vector3 = base + Vector3(_j(rng, 0.14), _j(rng, 0.13), _j(rng, 0.14))
			_ball(tree, fpos, Vector3(0.12, 0.12, 0.12), p["rambutan_fruit"])
			# Soft hair-like spines: three tiny cones per fruit.
			for sp: int in 3:
				var sa: float = rng.randf_range(0.0, TAU)
				_mi(tree, _cone_mesh, p["rambutan_fruit"],
					fpos + Vector3(cos(sa) * 0.055, 0.045 + _j(rng, 0.03), sin(sa) * 0.055),
					Vector3(0.035, 0.075, 0.035),
					Vector3(sin(sa) * 0.7, 0.0, -cos(sa) * 0.7))
	_capsule_collider(body, at + Vector3(0.0, 1.05, 0.0), 0.24, 2.10)


static func _lanzones_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_mulch_disc(root, at, 1.3, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(tree, "lanzones")
	_cyl(tree, Vector3(0.0, 1.20, 0.0), 0.34, 2.40, p["trunk_brown"], true)
	_canopy_cluster(tree, Vector3(0.0, 3.15, 0.0), 1.20, 10, 0.85, 1.30,
		[p["leaf_mid"], p["leaf_light"], p["leaf_deep"]], rng, 1.25)
	_canopy_sprigs(tree, Vector3(0.0, 3.15, 0.0), 1.30, 8, p["leaf_light"], rng)
	# Compound-leaf sprays on the canopy shell.
	for i: int in 6:
		var a: float = rng.randf_range(0.0, TAU)
		var shell_p: Vector3 = Vector3(sin(a) * 1.05, 3.15 + rng.randf_range(-0.4, 0.5), cos(a) * 1.05)
		_compound_leaf(tree, shell_p, a, 0.75, rng.randf_range(-0.25, 0.15),
			p["leaf_light"], rng)
	for cluster: int in 6:
		var a: float = rng.randf_range(0.0, TAU)
		var hang_from: Vector3 = Vector3(cos(a) * 1.10, 2.70 + _j(rng, 0.3), sin(a) * 1.10)
		var base: Vector3 = hang_from + Vector3(0.0, -0.30, 0.0)
		_rod(tree, hang_from, base, 0.022, p["stem_green"])
		for i: int in 6:
			_ball(tree, base + Vector3(_j(rng, 0.10), -float(i % 3) * 0.09, _j(rng, 0.10)),
				Vector3(0.085, 0.085, 0.085), p["lanzones_fruit"])
	_capsule_collider(body, at + Vector3(0.0, 1.20, 0.0), 0.20, 2.40)


static func _jackfruit_v2(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_mulch_disc(root, at, 1.4, p)
	var tree: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(tree, "jackfruit")
	_cyl(tree, Vector3(0.0, 1.15, 0.0), 0.48, 2.30, p["trunk_brown"], true)
	for i: int in 3:
		var a: float = TAU * float(i) / 3.0 + 0.5
		_rod(tree, Vector3(0.0, 2.15, 0.0),
			Vector3(cos(a) * 1.15, 3.05, sin(a) * 1.15), 0.24, p["trunk_brown"])
	_canopy_cluster(tree, Vector3(0.0, 3.40, 0.0), 1.30, 9, 0.95, 1.40,
		[p["leaf_deep"], p["leaf_mid"]], rng, 1.2)
	_canopy_sprigs(tree, Vector3(0.0, 3.40, 0.0), 1.40, 8, p["leaf_mid"], rng)
	for i: int in 3:
		var a: float = rng.randf_range(0.0, TAU)
		var pos: Vector3 = Vector3(cos(a) * 0.42, 1.15 + float(i) * 0.32, sin(a) * 0.42)
		_rod(tree, Vector3(0.0, pos.y + 0.28, 0.0), pos + Vector3(0.0, 0.18, 0.0), 0.05, p["trunk_brown"])
		_ball(tree, pos, Vector3(0.36, 0.52, 0.36), p["jackfruit"],
			Vector3(_j(rng, 0.25), 0.0, _j(rng, 0.25)))
	for i: int in 2:
		var a: float = TAU * float(i) / 3.0 + 0.5 + 0.7
		var branch_pt: Vector3 = Vector3(cos(a) * 0.55, 2.45, sin(a) * 0.55)
		var fruit_pos: Vector3 = branch_pt + Vector3(0.0, -0.38, 0.0)
		_rod(tree, branch_pt, fruit_pos + Vector3(0.0, 0.20, 0.0), 0.05, p["trunk_brown"])
		_ball(tree, fruit_pos, Vector3(0.33, 0.47, 0.33), p["jackfruit"],
			Vector3(_j(rng, 0.2), 0.0, _j(rng, 0.2)))
	_capsule_collider(body, at + Vector3(0.0, 1.15, 0.0), 0.27, 2.30)


# --- B. root crop plantation ---------------------------------------------------------------

static func _build_root_crops(
	root: Node3D, body: StaticBody3D, centre: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Soil ridges run east-west in three rows; sweet potato carpets the west block,
	# cassava stands in the north-east of the zone, gabi fills the wet south-west.
	var ridge_z: Array[float] = [-9.5, -6.0, -2.5]
	for z_off: float in ridge_z:
		var z: float = centre.z + z_off
		var ridge: MeshInstance3D = _mi(root, _cyl_mesh, p["soil_rich"],
			Vector3(centre.x - 20.5, -0.05, z), Vector3(0.62, 8.4, 0.62),
			Vector3(0.0, 0.0, PI * 0.5))
		ridge.name = "SoilRidge"
	# Dark furrow strips along each ridge crest.
	for z_off: float in ridge_z:
		_bx(root, Vector3(centre.x - 20.5, 0.245, centre.z + z_off),
			Vector3(8.2, 0.015, 0.30), p["soil_dark"])
	for cx: int in 3:
		for cz: int in 3:
			var at: Vector3 = Vector3(centre.x - 23.4 + float(cx) * 2.0 + _j(rng, 0.35),
				0.06, centre.z - 9.6 + float(cz) * 2.9 + _j(rng, 0.5))
			_sweet_potato(root, at, p, rng)
	for cx: int in 3:
		for cz: int in 3:
			var at: Vector3 = Vector3(centre.x - 20.4 + float(cx) * 1.55 + _j(rng, 0.25),
				0.04, centre.z - 10.0 + float(cz) * 3.3 + _j(rng, 0.35))
			_cassava(root, at, p, rng)
	for cx: int in 3:
		for cz: int in 2:
			var at: Vector3 = Vector3(centre.x - 22.9 + float(cx) * 1.7 + _j(rng, 0.3),
				0.03, centre.z - 1.9 + float(cz) * 1.9 + _j(rng, 0.35))
			_gabi(root, at, p, rng)
	# Mud mounds breaking up the wet patch between the water strips.
	for i: int in 5:
		_ball(root, Vector3(centre.x - 23.8 + float(i) * 1.0, 0.05, centre.z - 0.6 + _j(rng, 0.3)),
			Vector3(0.55, 0.16, 0.45), p["soil_wet"],
			Vector3(0.0, rng.randf_range(0.0, TAU), 0.0))
	# The irrigation channel that feeds the gabi patch, along the west fence.
	_channel(root, Vector3(centre.x - 24.6, 0.0, centre.z - 6.0),
		Vector3(0.6, 0.0, 12.0), p)
	# A scatter of the project's own ground-cover models as understory weeds:
	# `plant` and `clover` read as volunteer greens between the ridges.
	for key: String in ["plant", "clover"]:
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		for i: int in 5:
			var weed: Node3D = packed.instantiate() as Node3D
			if weed == null:
				continue
			weed.position = Vector3(centre.x - 24.0 + rng.randf_range(0.0, 8.5),
				0.0, centre.z - 11.0 + rng.randf_range(0.0, 9.5))
			weed.rotation.y = rng.randf_range(0.0, TAU)
			weed.scale = Vector3.ONE * rng.randf_range(0.7, 0.95)
			root.add_child(weed)


static func _sweet_potato(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	_sweet_potato_v2(root, at, p, rng)


static func _cassava(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	_cassava_v2(root, at, p, rng)


static func _gabi(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "gabi")
	# Polyfork Taro Plant (CC BY 4.0): faceted heart leaves with veins on
	# long stalks, one opaque vertex-coloured material -- the prototype
	# winner for gabi. Falls back to the veined procedural build.
	if _place_imported(plant, "taro_plant", 1.08) == null:
		_gabi_fill(plant, p, rng)


static func _channel(root: Node3D, centre_pos: Vector3, size: Vector3, p: Dictionary) -> void:
	_bx(root, centre_pos + Vector3(0.0, 0.015, 0.0), size + Vector3(0.0, 0.03, 0.0), p["trench"])
	_bx(root, centre_pos + Vector3(0.0, 0.034, 0.0),
		Vector3(maxf(size.x - 0.28, 0.05), 0.012, maxf(size.z - 0.28, 0.05)), p["water"])


# --- C. fruit orchard -------------------------------------------------------------------------

static func _build_orchard(
	root: Node3D, body: StaticBody3D, centre: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Ten fruit trees around the barn, each kept clear of the barn footprint, the
	# marker's camera corridor and its neighbours' canopies.
	_mango(root, body, centre + Vector3(4.8, 0.0, -10.2), p, rng, 1.0)
	_mango(root, body, centre + Vector3(-4.3, 0.0, -9.0), p, rng, 0.9)
	_papaya(root, body, centre + Vector3(5.4, 0.0, -4.0), p, rng)
	_papaya(root, body, centre + Vector3(-4.9, 0.0, -3.0), p, rng)
	_papaya(root, body, centre + Vector3(4.4, 0.0, 1.1), p, rng)
	_calamansi(root, body, centre + Vector3(0.6, 0.0, -11.4), p, rng)
	_calamansi(root, body, centre + Vector3(-2.2, 0.0, -10.8), p, rng)
	_rambutan(root, body, centre + Vector3(3.7, 0.0, -6.6), p, rng)
	_lanzones(root, body, centre + Vector3(-5.1, 0.0, -0.5), p, rng)
	_jackfruit(root, body, centre + Vector3(1.8, 0.0, -8.2), p, rng)


static func _mulch_disc(root: Node3D, at: Vector3, radius: float, p: Dictionary) -> void:
	_cyl(root, at + Vector3(0.0, 0.018, 0.0), radius * 2.0, 0.036, p["mulch"])
	# Fallen leaves settled at the disc's edge (fixed offsets: no rng needed,
	# and the litter pattern is the same under every tree).
	for off: Vector3 in [
		Vector3(radius * 0.82, 0.045, radius * 0.30),
		Vector3(-radius * 0.55, 0.045, radius * 0.78),
		Vector3(-radius * 0.30, 0.045, -radius * 0.85),
	]:
		_ball(root, at + off, Vector3(radius * 0.38, 0.04, radius * 0.32),
			p["leaf_dry"], Vector3(0.0, off.x * 3.0 + off.z * 2.0, 0.0))


static func _mango(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator, s: float
) -> void:
	_mango_v2(root, body, at, p, rng, s)


static func _papaya(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_papaya_v2(root, body, at, p, rng)


static func _calamansi(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_calamansi_v2(root, body, at, p, rng)


static func _rambutan(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_rambutan_v2(root, body, at, p, rng)


static func _lanzones(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_lanzones_v2(root, body, at, p, rng)


static func _jackfruit(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_jackfruit_v2(root, body, at, p, rng)


static func _build_traditional(
	root: Node3D, body: StaticBody3D, centre: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Coconut row along the north fence (the intercropping overstorey).
	for off_x: float in [-23.0, -19.5, -16.0, -12.5]:
		_coconut(root, body, centre + Vector3(off_x, 0.0, FENCE_Z0 + 1.1), p, rng)
	_coconut(root, body, centre + Vector3(FENCE_X0 + 1.1, 0.0, -4.0), p, rng)
	# Banana clusters: north boundary, by the corn, and east by the shelter path.
	_banana_cluster(root, body, centre + Vector3(-14.5, 0.0, -10.0), p, rng)
	# Cluster bases sit clear of the path edges by more than the (reduced)
	# leaf span, so crowns shade the beds, not the walkways or the camera.
	_banana_cluster(root, body, centre + Vector3(-9.4, 0.0, -1.2), p, rng)
	_banana_cluster(root, body, centre + Vector3(-3.4, 0.0, 16.6), p, rng)
	# Corn block (5 x 4 at tighter spacing so the stand reads as a stand).
	for cx: int in 5:
		for cz: int in 4:
			var at: Vector3 = Vector3(centre.x - 15.0 + float(cx) * 1.05 + _j(rng, 0.15),
				0.02, centre.z - 8.2 + float(cz) * 1.35 + _j(rng, 0.2))
			_corn(root, at, p, rng)
	# Pineapple rows south of the corn, under the coconut shade line
	# (4 rows of 9 at 0.8 m -- the old 3x7 stand left the patch looking bare).
	for row: int in 4:
		for i: int in 9:
			var at: Vector3 = Vector3(centre.x - 15.4 + float(i) * 0.82 + _j(rng, 0.10),
				0.02, centre.z - 3.9 + float(row) * 1.05 + _j(rng, 0.12))
			_pineapple(root, at, p, rng)
	_nipa_shelter(root, body, centre + Vector3(-10.2, 0.0, -9.8), p, rng)
	# Vinish bamboo clumps (CC BY 4.0): one backing the shelter's north-west
	# corner inside the fence, one as scenery outside the west fence. Both
	# carry a single trunk capsule so the learner cannot walk through the canes.
	_bamboo_clump(root, body, centre + Vector3(-13.8, 0.0, -12.2), rng)
	_bamboo_clump(root, body, centre + Vector3(FENCE_X0 - 1.6, 0.0, -6.0), rng)


static func _bamboo_clump(
	root: Node3D, body: StaticBody3D, at: Vector3, rng: RandomNumberGenerator
) -> void:
	var pivot: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_place_imported(pivot, "bamboo_clump", rng.randf_range(5.6, 6.6))
	_capsule_collider(body, at + Vector3(0.0, 1.10, 0.0), 0.55, 2.20)



## Places an imported farm model (ModelLibrary.farm_imported key) under
## `parent`, scaled so its measured bounds reach `target_height`, base centred
## on the parent's origin. The parent carries position/yaw/lean as before.
static func _place_imported(parent: Node3D, key: String, target_height: float) -> Node3D:
	var packed: PackedScene = ModelLibrary.farm_imported(key)
	if packed == null:
		push_warning("PhilippineFarm: imported model '%s' is unavailable." % key)
		return null
	var bounds: AABB = ModelLibrary.bounds_of(packed)
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		push_warning("PhilippineFarm: imported model '%s' did not instantiate." % key)
		return null
	# Vertex-coloured imports (Polyfork) arrive white: Godot does not enable
	# vertex_color_use_as_albedo for them. Enable it wherever the mesh carries
	# a colour array. The fixed duplicate is cached per source material, so
	# repeated placements (36 pineapple fruits) share one resource instead of
	# duplicating per instance. The duplicate is never mutated afterwards.
	for node: Node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s: int in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			if arrays.size() <= Mesh.ARRAY_COLOR:
				continue
			var colours: Variant = arrays[Mesh.ARRAY_COLOR]
			if not (colours is PackedColorArray) or (colours as PackedColorArray).is_empty():
				continue
			var base_mat: Material = mi.get_active_material(s)
			if base_mat is StandardMaterial3D:
				var cache_key: int = (base_mat as Resource).get_instance_id()
				if not _vcol_mat_cache.has(cache_key):
					var dup: StandardMaterial3D = (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.vertex_color_use_as_albedo = true
					_vcol_mat_cache[cache_key] = dup
				mi.set_surface_override_material(s, _vcol_mat_cache[cache_key] as Material)
	var centre: Vector3 = bounds.get_center()
	inst.position = Vector3(-centre.x, -bounds.position.y, -centre.z)
	var holder: Node3D = Node3D.new()
	holder.add_child(inst)
	parent.add_child(holder)
	if bounds.size.y > 0.01:
		holder.scale = Vector3.ONE * (target_height / bounds.size.y)
	return holder


static func _coconut(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var yaw: float = rng.randf_range(0.0, TAU)
	var lean: float = rng.randf_range(0.04, 0.11)
	var palm: Node3D = _pivot(root, at, yaw, lean)
	_tag(palm, "coconut")
	# Vinish coconut palm (CC BY 4.0): ringed leaning trunk, pinnate fronds
	# with dry skirt and a nut cluster -- replaces the procedural crown.
	_place_imported(palm, "coconut_palm", rng.randf_range(4.9, 5.6))
	# Trunk collider stays vertical at the base; the lean is well inside it.
	_capsule_collider(body, at + Vector3(0.0, 1.60, 0.0), 0.20, 3.20)


static func _banana_cluster(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Mother plant plus ONE pup: the model already carries two sucker shoots,
	# so the old three-instance cluster read as nine plants of foliage and
	# threw oversized leaves across the paths and camera views.
	_banana(root, at, p, rng, 1.0)
	_banana(root, at + Vector3(0.62, 0.0, 0.34), p, rng, 0.66)
	_capsule_collider(body, at + Vector3(0.0, 0.85, 0.0), 0.17, 1.70)


static func _banana(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator, s: float) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU), rng.randf_range(-0.05, 0.05))
	_tag(plant, "banana")
	# Vinish banana plant (CC BY 4.0): torn paddle leaves, two suckers and a
	# hanging bunch with its purple bud are modelled in. Mother plants target
	# 2.55-2.85 m (Phase 2.7B camera pass: at 3.1-3.5 m the leaf span reached
	# ~3.4 m and covered Tonyo and the paths); `s` scales the pup.
	_place_imported(plant, "banana_plant", rng.randf_range(2.55, 2.85) * s)


static func _corn(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var plant: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_tag(plant, "corn")
	_cyl(plant, Vector3(0.0, 1.0, 0.0), 0.06, 2.0, p["stem_green"])
	for i: int in 4:
		var a: float = TAU * float(i) / 4.0 + _j(rng, 0.4)
		var dir: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_leaf(plant, dir * 0.38 + Vector3(0.0, 1.25 + float(i % 2) * 0.25, 0.0),
			1.05, 0.10, atan2(dir.x, dir.z), 0.38, p["corn_leaf"])
	_rod(plant, Vector3(0.03, 0.95, 0.0), Vector3(0.16, 1.18, 0.05), 0.085, p["corn_cob"])
	_ball(plant, Vector3(0.0, 2.05, 0.0), Vector3(0.10, 0.22, 0.10), p["leaf_yellowgreen"])


static func _pineapple(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	_pineapple_v2(root, at, p, rng)


static func _nipa_shelter(
	root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var hut: Node3D = _pivot(root, at, 0.0)
	# Raised bamboo-slat floor on four posts (the bahay-kubo kubo layer).
	for i: int in 6:
		_bx(hut, Vector3(0.0, 0.48, -1.15 + float(i) * 0.46),
			Vector3(3.2, 0.06, 0.38), p["bamboo"] if i % 2 == 0 else p["bamboo_old"])
	_bx(hut, Vector3(-1.45, 0.42, 0.0), Vector3(0.14, 0.12, 2.6), p["wood_dark"])
	_bx(hut, Vector3(1.45, 0.42, 0.0), Vector3(0.14, 0.12, 2.6), p["wood_dark"])
	for sx: float in [-1.45, 1.45]:
		for sz: float in [-1.15, 1.15]:
			_cyl(hut, Vector3(sx, 1.20, sz), 0.13, 2.40, p["wood_dark"], true)
	# Woven banig mat and a low bench inside.
	_bx(hut, Vector3(-0.5, 0.53, 0.1), Vector3(1.5, 0.025, 1.0), p["mat_rust"], 0.08)
	_bx(hut, Vector3(0.85, 0.68, -0.55), Vector3(1.5, 0.07, 0.42), p["wood_mid"])
	_bx(hut, Vector3(0.30, 0.60, -0.55), Vector3(0.10, 0.24, 0.36), p["wood_dark"])
	_bx(hut, Vector3(1.40, 0.60, -0.55), Vector3(0.10, 0.24, 0.36), p["wood_dark"])
	# Two-step entry stair on the south face.
	_bx(hut, Vector3(0.0, 0.14, 1.55), Vector3(1.1, 0.28, 0.42), p["wood_mid"])
	_bx(hut, Vector3(0.0, 0.34, 1.32), Vector3(1.1, 0.18, 0.40), p["bamboo_old"])
	# Gabled nipa roof: two thick thatch slabs and two gable triangles.
	var pitch: float = 0.575
	_bx(hut, Vector3(0.0, 2.98, 0.94), Vector3(4.15, 0.09, 2.25), p["nipa"],
		0.0).rotation.x = pitch
	_bx(hut, Vector3(0.0, 2.98, -0.94), Vector3(4.15, 0.09, 2.25), p["nipa"],
		0.0).rotation.x = -pitch
	# Thatch layering: a darker second skin peeking at each eave.
	_bx(hut, Vector3(0.0, 2.90, 1.02), Vector3(4.15, 0.05, 2.05), p["nipa_dark"],
		0.0).rotation.x = pitch
	_bx(hut, Vector3(0.0, 2.90, -1.02), Vector3(4.15, 0.05, 2.05), p["nipa_dark"],
		0.0).rotation.x = -pitch
	_rod(hut, Vector3(-2.10, 3.58, 0.0), Vector3(2.10, 3.58, 0.0), 0.09, p["nipa_dark"])
	_triangle(hut, Vector3(-2.02, 2.38, 0.0), -PI * 0.5, 1.85, 1.20, p["nipa_gable"])
	_triangle(hut, Vector3(2.02, 2.38, 0.0), PI * 0.5, 1.85, 1.20, p["nipa_gable"])
	# Hanging basket under the south eave.
	_rod(hut, Vector3(1.30, 2.42, 1.55), Vector3(1.30, 2.05, 1.55), 0.025, p["wood_dark"])
	_cyl(hut, Vector3(1.30, 1.90, 1.55), 0.30, 0.28, p["basket"])
	_shelter_details(hut, p, rng)
	# Colliders: floor slab blocks entry (raised hut), posts carry their own.
	_box_collider_at(body, at + Vector3(0.0, 0.25, 0.0), Vector3(3.2, 0.5, 2.6))
	for sx: float in [-1.45, 1.45]:
		for sz: float in [-1.15, 1.15]:
			_box_collider_at(body, at + Vector3(sx, 1.20, sz), Vector3(0.16, 2.4, 0.16))


## Provincial daily-life dressing for the shelter: woven bamboo back wall, cogon
## roof rows and eave fringe, a second bamboo bench, stored harvest, tools and
## small signs of use. All of it sits inside the existing collider footprint;
## nothing here adds collision or blocks the entry steps.
static func _shelter_details(hut: Node3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	# Woven bamboo back wall (north side): horizontal slats between the posts,
	# tied by two vertical battens. The west side gets a low half-panel.
	for i: int in 5:
		_bx(hut, Vector3(0.0, 0.78 + float(i) * 0.20, -1.12),
			Vector3(2.9, 0.14, 0.05), p["bamboo"] if i % 2 == 0 else p["bamboo_old"])
	for bx: float in [-1.0, 0.0, 1.0]:
		_bx(hut, Vector3(bx, 1.18, -1.09), Vector3(0.09, 0.95, 0.05), p["wood_dark"])
	for i: int in 3:
		_bx(hut, Vector3(-1.42, 0.82 + float(i) * 0.20, -0.45),
			Vector3(0.05, 0.14, 1.25), p["bamboo_old"] if i % 2 == 0 else p["bamboo"])
	# Cogon thatch rows lashed across both slopes, standing proud of the slabs.
	var pitch: float = 0.575
	var slope_basis: Basis = Basis.from_euler(Vector3(pitch, 0.0, 0.0))
	for row_off: float in [-0.62, 0.05, 0.68]:
		var south_pos: Vector3 = Vector3(0.0, 2.98, 0.94) \
			+ slope_basis * Vector3(0.0, -0.085, row_off)
		_bx(hut, south_pos, Vector3(4.22, 0.045, 0.30), p["nipa_dark"]).rotation.x = pitch
		var north_pos: Vector3 = Vector3(0.0, 2.98, -0.94) \
			+ slope_basis * Vector3(0.0, -0.085, -row_off)
		_bx(hut, north_pos, Vector3(4.22, 0.045, 0.30), p["nipa_dark"]).rotation.x = -pitch
	# Nipa fringe hanging from the south eave.
	for i: int in 7:
		var fx: float = -1.85 + float(i) * 0.62 + _j(rng, 0.08)
		_bx(hut, Vector3(fx, 2.28, 1.90), Vector3(0.50, 0.20, 0.03), p["nipa_dark"],
			_j(rng, 0.10)).rotation.x = 0.18 + _j(rng, 0.10)
	# Second bench: bamboo slats on the west side, with coconut-shell cups.
	for i: int in 3:
		_bx(hut, Vector3(-1.05, 0.64, 0.35 + float(i) * 0.15),
			Vector3(0.55, 0.045, 0.12), p["bamboo"] if i % 2 == 0 else p["bamboo_old"])
	_bx(hut, Vector3(-1.05, 0.56, 0.28), Vector3(0.45, 0.16, 0.06), p["wood_dark"])
	_bx(hut, Vector3(-1.05, 0.56, 0.72), Vector3(0.45, 0.16, 0.06), p["wood_dark"])
	for cup_x: float in [-1.18, -0.94]:
		_cyl(hut, Vector3(cup_x, 0.705, 0.50), 0.11, 0.07, p["wood_dark"])
	# Stored harvest on the floor: a basket of calamansi and a rice sack.
	_basket(hut, Vector3(-1.02, 0.51, -0.62), p["calamansi_fruit"], p, rng)
	_ball(hut, Vector3(1.05, 0.72, 0.55), Vector3(0.52, 0.58, 0.44), p["sack"],
		Vector3(0.0, 0.5, 0.12))
	_cyl(hut, Vector3(1.05, 1.02, 0.55), 0.20, 0.10, p["bamboo_old"])
	# Clay palayok pot by the steps, and a rolled banig mat against the west wall.
	_cyl(hut, Vector3(1.15, 0.30, 1.72), 0.52, 0.60, p["clay"], true)
	_cyl(hut, Vector3(1.15, 0.62, 1.72), 0.34, 0.08, p["clay"])
	_rod(hut, Vector3(-1.28, 0.55, -0.85), Vector3(-1.28, 1.55, -1.05), 0.17, p["mat_rust"])
	# Bolo (machete) leaning on the south-east post; walis broom by the steps.
	_rod(hut, Vector3(1.52, 0.06, 1.28), Vector3(1.38, 0.95, 1.18), 0.045, p["wood_dark"])
	_bx(hut, Vector3(1.36, 1.08, 1.17), Vector3(0.05, 0.34, 0.13), p["metal"],
		0.2).rotation.x = 0.25
	_rod(hut, Vector3(-0.85, 0.04, 1.62), Vector3(-1.02, 1.15, 1.30), 0.035, p["bamboo_old"])
	_bx(hut, Vector3(-0.83, 0.10, 1.60), Vector3(0.30, 0.20, 0.10), p["leaf_dry"], 0.4)
	# Garlic and chili string hanging from the south beam: signs of the kitchen.
	_rod(hut, Vector3(-1.30, 2.38, 1.20), Vector3(-1.30, 1.92, 1.20), 0.018, p["wood_dark"])
	for i: int in 6:
		var gy: float = 2.28 - float(i) * 0.085
		var gmat: BaseMaterial3D = p["garlic"] if i % 3 != 2 else p["chili_red"]
		_ball(hut, Vector3(-1.30 + _j(rng, 0.03), gy, 1.20),
			Vector3(0.075, 0.09, 0.075), gmat)


static func _triangle(
	parent: Node3D, base_centre: Vector3, yaw: float,
	half_width: float, height: float, mat: BaseMaterial3D
) -> MeshInstance3D:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in [
		Vector3(-half_width, 0.0, 0.0), Vector3(half_width, 0.0, 0.0), Vector3(0.0, height, 0.0),
	]:
		tool.set_normal(Vector3(0.0, 0.0, 1.0))
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(point)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = tool.commit()
	instance.material_override = mat
	instance.position = base_centre
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance


# --- E. farm infrastructure -----------------------------------------------------------------------

static func _build_infrastructure(
	root: Node3D, body: StaticBody3D, centre: Vector3, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	# Garden irrigation channel along the south soil edge, with a bamboo sluice.
	_channel(root, Vector3(centre.x - 16.2, 0.0, centre.z + 17.9),
		Vector3(16.4, 0.0, 0.6), p)
	for gx: float in [-22.0, -16.2, -10.4]:
		_bx(root, Vector3(centre.x + gx, 0.10, centre.z + 17.9),
			Vector3(0.16, 0.20, 0.85), p["bamboo_old"])
	# Water drums by the barn's south-west corner and at the shelter.
	_drum(root, body, centre + Vector3(-3.4, 0.0, -0.4), p)
	_drum(root, body, centre + Vector3(-4.1, 0.0, 0.5), p)
	_drum(root, body, centre + Vector3(-8.2, 0.0, -8.2), p)
	# Wooden cart parked by the barn door yard, loaded with sacks.
	_cart(root, body, centre + Vector3(3.6, 0.0, 1.2), 0.55, p, rng)
	# Harvest baskets at the path junction, the garden gate and the barn door.
	_basket(root, centre + Vector3(-7.2, 0.0, 4.6), p["tomato"], p, rng)
	_basket(root, centre + Vector3(-7.8, 0.0, 5.3), p["mango_fruit"], p, rng)
	_basket(root, centre + Vector3(-8.4, 0.0, 6.1), p["eggplant"], p, rng)
	_basket(root, centre + Vector3(-12.3, 0.0, 5.0), p["calamansi_fruit"], p, rng)
	_basket(root, centre + Vector3(2.6, 0.0, 0.2), p["corn_cob"], p, rng)
	# Compost corner in the south-east: slat surround and a dark heap.
	_compost(root, centre + Vector3(4.6, 0.0, 16.9), p, rng)
	# Tools: shovel against the barn wall, hoe at the shelter, rake in the garden.
	_shovel(root, centre + Vector3(0.9, 0.0, -0.9), -0.5, p)
	_hoe(root, centre + Vector3(-8.3, 0.0, -9.0), 0.4, p)
	_rake(root, centre + Vector3(-8.2, 0.0, 5.6), 0.9, p)
	# Log seats west of the shelter.
	for i: int in 2:
		var log_pos: Vector3 = centre + Vector3(-13.4 + float(i) * 1.5, 0.22, -10.8)
		_rod(root, log_pos + Vector3(-0.55, 0.0, 0.0), log_pos + Vector3(0.55, 0.0, 0.0),
			0.42, p["trunk_brown"])
	# Stacked firewood by the shelter's east post.
	for i: int in 4:
		var base: Vector3 = centre + Vector3(-8.0, 0.14 + float(i % 2) * 0.24, -9.6 + float(i / 2) * 0.26)
		_rod(root, base + Vector3(0.0, 0.0, -0.45), base + Vector3(0.0, 0.0, 0.45),
			0.20, p["wood_mid"])


static func _drum(root: Node3D, body: StaticBody3D, at: Vector3, p: Dictionary) -> void:
	_cyl(root, at + Vector3(0.0, 0.44, 0.0), 0.56, 0.88, p["drum_blue"])
	_cyl(root, at + Vector3(0.0, 0.90, 0.0), 0.58, 0.05, p["drum_blue"])
	_cyl(root, at + Vector3(0.0, 0.30, 0.0), 0.585, 0.06, p["drum_blue"])
	_box_collider_at(body, at + Vector3(0.0, 0.45, 0.0), Vector3(0.60, 0.90, 0.60))


static func _basket(
	root: Node3D, at: Vector3, fruit_mat: BaseMaterial3D, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var basket: Node3D = _pivot(root, at, rng.randf_range(0.0, TAU))
	_cyl(basket, Vector3(0.0, 0.19, 0.0), 0.56, 0.38, p["basket"])
	_cyl(basket, Vector3(0.0, 0.40, 0.0), 0.62, 0.07, p["bamboo_old"])
	_cyl(basket, Vector3(0.0, 0.10, 0.0), 0.59, 0.06, p["bamboo_old"])
	for i: int in 5:
		var a: float = TAU * float(i) / 5.0 + _j(rng, 0.3)
		_ball(basket, Vector3(cos(a) * 0.16, 0.42, sin(a) * 0.16),
			Vector3(0.13, 0.13, 0.13), fruit_mat)
	_ball(basket, Vector3(0.0, 0.48, 0.0), Vector3(0.13, 0.13, 0.13), fruit_mat)


static func _cart(
	root: Node3D, body: StaticBody3D, at: Vector3, yaw: float, p: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	var cart: Node3D = _pivot(root, at, yaw)
	_bx(cart, Vector3(0.0, 0.78, 0.0), Vector3(1.75, 0.10, 1.05), p["wood_mid"])
	for sz: float in [-0.50, 0.50]:
		_bx(cart, Vector3(0.0, 0.98, sz), Vector3(1.75, 0.32, 0.06), p["wood_mid"])
	for sx: float in [-0.85, 0.85]:
		_bx(cart, Vector3(sx, 0.98, 0.0), Vector3(0.06, 0.32, 1.05), p["wood_mid"])
	for sz: float in [-0.62, 0.62]:
		var wheel: MeshInstance3D = _mi(cart, _cyl_mesh, p["wood_dark"],
			Vector3(-0.15, 0.44, sz), Vector3(0.88, 0.09, 0.88), Vector3(PI * 0.5, 0.0, 0.0))
		wheel.name = "CartWheel"
		_cyl(cart, Vector3(-0.15, 0.44, sz * 1.06), 0.20, 0.14, p["wood_mid"])
		_rod(cart, Vector3(-0.15, 0.10, sz), Vector3(-0.15, 0.78, sz * 0.82), 0.07, p["wood_dark"])
	# Two pulling handles rest on the ground ahead of the bed.
	for sz: float in [-0.38, 0.38]:
		_rod(cart, Vector3(0.85, 0.78, sz), Vector3(1.75, 0.08, sz * 1.15), 0.06, p["wood_mid"])
	# Load: two sacks and a basket of corn.
	_ball(cart, Vector3(-0.35, 1.02, -0.15), Vector3(0.62, 0.42, 0.48), p["sack"],
		Vector3(0.0, 0.4, 0.0))
	_ball(cart, Vector3(0.25, 1.00, 0.18), Vector3(0.55, 0.38, 0.44), p["sack"],
		Vector3(0.0, -0.3, 0.0))
	_cyl(cart, Vector3(0.45, 1.02, -0.28), 0.42, 0.26, p["basket"])
	_cyl(cart, Vector3(0.45, 1.16, -0.28), 0.46, 0.05, p["bamboo_old"])
	for i: int in 3:
		_ball(cart, Vector3(0.45 + _j(rng, 0.16), 1.18, -0.28 + _j(rng, 0.16)),
			Vector3(0.10, 0.10, 0.22), p["corn_cob"], Vector3(0.0, rng.randf_range(0.0, TAU), 0.0))
	_box_collider_at(body, at + Vector3(0.0, 0.55, 0.0), Vector3(1.9, 1.1, 1.35), yaw)


static func _compost(root: Node3D, at: Vector3, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var corner: Node3D = _pivot(root, at, 0.15)
	# Low bamboo-slat surround on two sides, open to the yard.
	for i: int in 5:
		_bx(corner, Vector3(-1.1, 0.30, -0.95 + float(i) * 0.48),
			Vector3(0.07, 0.60, 0.40), p["bamboo_old"])
		_bx(corner, Vector3(-1.1 + float(i) * 0.55, 0.30, -1.15),
			Vector3(0.47, 0.60, 0.07), p["bamboo_old"])
	_rod(corner, Vector3(-1.1, 0.58, -1.15), Vector3(-1.1, 0.58, 0.85), 0.05, p["bamboo"])
	_rod(corner, Vector3(-1.1, 0.58, -1.15), Vector3(1.15, 0.58, -1.15), 0.05, p["bamboo"])
	_ball(corner, Vector3(0.0, 0.22, 0.0), Vector3(2.1, 0.62, 1.7), p["compost"])
	_ball(corner, Vector3(0.25, 0.48, -0.15), Vector3(1.3, 0.45, 1.05), p["soil_dark"])
	_ball(corner, Vector3(-0.35, 0.58, 0.25), Vector3(0.85, 0.32, 0.70), p["compost"])
	for i: int in 4:
		_leaf(corner, Vector3(_j(rng, 0.7), 0.62, _j(rng, 0.5)), 0.42, 0.18,
			rng.randf_range(0.0, TAU), -0.2, p["leaf_mid"])


static func _shovel(root: Node3D, at: Vector3, yaw: float, p: Dictionary) -> void:
	var tool: Node3D = _pivot(root, at, yaw)
	var blade_pos: Vector3 = Vector3(0.0, 0.10, 0.10)
	_bx(tool, blade_pos, Vector3(0.17, 0.03, 0.26), p["metal"], 0.15)
	_rod(tool, blade_pos + Vector3(0.0, 0.03, -0.05), Vector3(0.13, 1.22, -0.34), 0.045, p["wood_mid"])
	_bx(tool, Vector3(0.15, 1.28, -0.37), Vector3(0.16, 0.05, 0.10), p["wood_dark"])


static func _hoe(root: Node3D, at: Vector3, yaw: float, p: Dictionary) -> void:
	var tool: Node3D = _pivot(root, at, yaw)
	_rod(tool, Vector3(0.0, 0.04, 0.06), Vector3(-0.10, 1.30, -0.30), 0.045, p["wood_mid"])
	_bx(tool, Vector3(-0.16, 1.34, -0.30), Vector3(0.34, 0.04, 0.20), p["metal"], 0.4)


static func _rake(root: Node3D, at: Vector3, yaw: float, p: Dictionary) -> void:
	var tool: Node3D = _pivot(root, at, yaw)
	_rod(tool, Vector3(0.0, 0.05, 0.05), Vector3(0.08, 1.25, -0.28), 0.04, p["bamboo_old"])
	_bx(tool, Vector3(0.10, 1.30, -0.29), Vector3(0.42, 0.04, 0.07), p["wood_dark"], yaw)
	for i: int in 5:
		_bx(tool, Vector3(-0.06 + float(i) * 0.08, 1.36, -0.29),
			Vector3(0.03, 0.12, 0.03), p["metal"])
