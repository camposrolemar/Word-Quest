# class_name BuildingKit (removed to avoid conflict with WorldBuildingKit; preloaded by village_3d.gd)
extends RefCounted
## The geometry workflow every 3D location is assembled by.
##
## Two things in this project must not be re-derived per building: where a kit piece's origin
## actually is, and what a "door" wall really contains. Both are measured by
## `measure_models.gd` and both live here once, so the cottage, the Sari-Sari Store, and later
## the Church, School, Gymnasium and Cold Spring are built by the same rules and stay as
## trustworthy as the measurements behind them.
##
## This module owns no state and no game logic. It places pieces, derives colliders from
## measured bounds, cuts a walkable aperture through a door wall and fills a gable triangle.
## Anything that is *art direction* -- which wall goes where, which props stand outside -- stays
## in the location script that calls in here.

## Places a piece by its origin. Walls, floors and corner trims sit on the kit's own grid, so
## their origin is the right handle and the measured AABB becomes the collider.
static func place_wall_or_floor(parent: Node3D, body: StaticBody3D, key: String, position: Vector3, yaw: float) -> Node3D:
	var instance: Node3D = place_piece(parent, key, position, yaw)
	if instance == null:
		return null
	box_collider(body, instance, ModelLibrary.bounds_of(ModelLibrary.piece_any(key)))
	return instance


## Props and fixtures have asymmetric origins, so they are placed by their bounds centre
## instead. Pass a body to give the piece collision; props the learner should see but not walk
## through (fences, crates, the wagon) all carry one. Keys may name either a kit piece or a
## nature-scatter prop: the store's produce shelf uses both.
static func place_centred(parent: Node3D, key: String, centre: Vector3, yaw: float, body: StaticBody3D = null) -> Node3D:
	var bounds: AABB = ModelLibrary.bounds_of(ModelLibrary.piece_any(key))
	var offset: Vector3 = bounds.get_center().rotated(Vector3.UP, yaw)
	var instance: Node3D = place_piece(parent, key, centre - offset, yaw)
	if instance != null and body != null:
		box_collider(body, instance, bounds)
	return instance


static func place_piece(parent: Node3D, key: String, position: Vector3, yaw: float) -> Node3D:
	var packed: PackedScene = ModelLibrary.piece_any(key)
	if packed == null:
		push_error("BuildingKit: no model belongs to the key '%s'." % key)
		return null
	var instance: Node3D = packed.instantiate() as Node3D
	if instance == null:
		push_warning("BuildingKit: '%s' is not a Node3D." % key)
		return null
	instance.position = position
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance


static func box_collider(body: StaticBody3D, instance: Node3D, bounds: AABB) -> void:
	local_box(body, instance, bounds)


## A box collider expressed in a placed piece's own local space, so a collider can be *part* of
## a piece -- a jamb, a lintel -- rather than always the whole of it.
static func local_box(body: StaticBody3D, instance: Node3D, box: AABB) -> void:
	if body == null or instance == null:
		return
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = box.size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.shape = shape
	collider.transform = instance.transform * Transform3D(Basis(), box.get_center())
	body.add_child(collider)


## Cuts the doorway out of a door wall's collider.
##
## `Wall_Plaster_Door_Flat` is a genuine opening -- measured, not named -- but the AABB collider
## every other wall shares wraps around it and fills it in, which is why a wall with a
## door-shaped hole in it behaved like a solid wall. Two jambs and a lintel leave that measured
## aperture walkable while the wall itself stays solid. The numbers come from the caller, because
## they come from `measure_models.gd`, and every building's door wall is measured the same way.
static func doorway_colliders(body: StaticBody3D, door_wall: Node3D, half_width: float, height: float) -> void:
	if door_wall == null:
		return
	var bounds: AABB = ModelLibrary.bounds_of(ModelLibrary.village("wall_door"))
	var left: float = bounds.position.x
	var right: float = bounds.end.x
	var top: float = bounds.end.y
	var back: float = bounds.position.z
	var depth: float = bounds.size.z
	# Left jamb.
	local_box(body, door_wall, AABB(
		Vector3(left, 0.0, back),
		Vector3(maxf(-half_width - left, 0.001), top, depth)
	))
	# Right jamb.
	local_box(body, door_wall, AABB(
		Vector3(half_width, 0.0, back),
		Vector3(maxf(right - half_width, 0.001), top, depth)
	))
	# Lintel: everything above the head of the opening.
	local_box(body, door_wall, AABB(
		Vector3(-half_width, height, back),
		Vector3(half_width * 2.0, maxf(top - height, 0.001), depth)
	))


## Fills the triangle between the top of a gable wall and the roof's underside, and borrows the
## wall's own plaster material so the patch cannot read as a different shade of cream from the
## wall it is filling in.
##
## Built in-engine rather than kit-bashed: the Medieval Village MegaKit ships 176 free models
## and not one of them is a gable infill (checked against the pack's own file list), and the two
## shapes that come closest -- Roof_2x4_RoundTile and Roof_FrontSupports -- are a second roof and
## an eave board. A triangle whose corners come from the measured underside probe is both smaller
## and more accurate than anything the kit could be bent into.
static func gable_infill(
	parent: Node3D,
	node_name: String,
	base_position: Vector3,
	yaw: float,
	half_width: float,
	base_y: float,
	apex_y: float,
	plaster_texture: String
) -> void:
	if apex_y <= base_y + 0.01:
		# A flat-roofed building. Silently drawing a zero-area triangle would look fine in a
		# scene graph and do nothing at all.
		push_warning("BuildingKit: gable '%s' has no height (%.3f -> %.3f); skipped." % [
			node_name, base_y, apex_y,
		])
		return
	var apex: float = apex_y - base_y
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in [
		Vector3(-half_width, 0.0, 0.0),
		Vector3(half_width, 0.0, 0.0),
		Vector3(0.0, apex, 0.0),
	]:
		tool.set_normal(Vector3(0.0, 0.0, 1.0))
		# Roughly the wall's own plaster density, so the two do not read as different materials.
		tool.set_uv(Vector2((point.x + half_width) * 0.5, point.y * 0.5))
		tool.add_vertex(point)
	tool.index()

	var infill: MeshInstance3D = MeshInstance3D.new()
	infill.name = node_name
	infill.mesh = tool.commit()
	var material: StandardMaterial3D = ModelLibrary.material_for_texture(
		ModelLibrary.village("wall_straight"), plaster_texture
	)
	if material != null:
		# Seen from both sides, and the two gable ends of a building face opposite ways.
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		infill.material_override = material
	else:
		infill.material_override = flat_material(Color(0.685, 0.620, 0.498))
	infill.position = base_position
	infill.rotation.y = yaw
	parent.add_child(infill)


## A flat untextured material. Used for the gable fallback and the original in-engine geometry
## (signposts, marker rings, the shop's produce counter) that has no kit equivalent.
static func flat_material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## A stone material for the plinth. The kit's walls are plaster over a timber frame with no
## foundation course, and a building that stops dead on the grass reads as a shed rather than a
## house, so the base is built here instead.
static func stone_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.40, 0.385, 0.35)
	material.roughness = 0.95
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## A dark timber for the gable trim and the window box, matching the kit's own dark wood
## (`DoorFrame_Flat_WoodDark`) rather than inventing a third brown.
static func timber_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.28, 0.17, 0.09)
	material.roughness = 0.8
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## An unlit dark pane. A kit wall with a window in it is a hole, not a window: nothing in the
## Medieval Village pack is glazed, so without this every opening reads as a black rectangle from
## outside and a see-through one from inside.
static func pane_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color(0.10, 0.13, 0.17)
	material.roughness = 0.25
	material.metallic = 0.35
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# A window has to read from the inside as well as the outside, or it is a hole with a sticker on
	# it rather than a glazed opening.
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## A box of the given size centred on `centre`, in the parent's own space. The shared building
## block of the plinth, the gable trim and the window box. Pass a body for collision.
static func _box(
	parent: Node3D,
	node_name: String,
	centre: Vector3,
	size: Vector3,
	material: BaseMaterial3D,
	body: StaticBody3D = null
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	parent.add_child(instance)
	if body != null:
		local_box(body, instance, AABB(Vector3(-0.5, -0.5, -0.5), Vector3(0.5, 0.5, 0.5)))
	return instance


## A vertical board of the given height, for the barge boards that follow a roof slope.
static func _sloped_board(
	parent: Node3D,
	node_name: String,
	centre: Vector3,
	length: float,
	height: float,
	depth: float,
	pitch: float,
	material: BaseMaterial3D
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(length, height, depth)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	instance.rotation.z = pitch
	parent.add_child(instance)
	return instance


static func material_for_texture(key: String, texture_file_name: String) -> StandardMaterial3D:
	return ModelLibrary.material_for_texture(ModelLibrary.village(key), texture_file_name)


## A flat unlit quad facing +Z before its yaw is applied. Used for window panes, which the kit does
## not ship glazed.
static func _quad(
	parent: Node3D,
	node_name: String,
	centre: Vector3,
	size: Vector2,
	yaw: float,
	material: BaseMaterial3D
) -> MeshInstance3D:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = centre
	instance.rotation.y = yaw
	parent.add_child(instance)
	return instance


## A low stone plinth around a building's footprint, so the walls read as standing on a base rather
## than ending dead on the grass.
##
## `half_x`/`half_z` are the plinth's own outer extents, measured from `centre`, and `depth` is how
## thick the band is. The south band is split around a gap -- `gap_x` and `gap_half_width`, in the
## ring's own frame -- because a foundation course that ran across the threshold would be a wall the
## learner cannot step over, and the door is the one place the plinth has to let them through.
static func plinth_ring(
	parent: Node3D,
	body: StaticBody3D,
	centre: Vector3,
	half_x: float,
	half_z: float,
	height: float,
	depth: float,
	gap_x: float,
	gap_half_width: float,
	material: BaseMaterial3D = null
) -> void:
	if material == null:
		material = stone_material()
	var top: float = height * 0.5
	_box(parent, "PlinthNorth", centre + Vector3(0.0, top, -half_z), Vector3(half_x * 2.0, height, depth), material, body)
	_box(parent, "PlinthEast", centre + Vector3(half_x, top, 0.0), Vector3(depth, height, half_z * 2.0), material, body)
	_box(parent, "PlinthWest", centre + Vector3(-half_x, top, 0.0), Vector3(depth, height, half_z * 2.0), material, body)
	var west_end: float = -half_x
	var gap_west: float = gap_x - gap_half_width
	var gap_east: float = gap_x + gap_half_width
	var east_end: float = half_x
	if gap_west > west_end:
		var span: float = gap_west - west_end
		_box(parent, "PlinthWestOfGap", centre + Vector3(west_end + span * 0.5, top, half_z), Vector3(span, height, depth), material, body)
	if east_end > gap_east:
		var span2: float = east_end - gap_east
		_box(parent, "PlinthEastOfGap", centre + Vector3(gap_east + span2 * 0.5, top, half_z), Vector3(span2, height, depth), material, body)


## Timber trim for a gable end: a barge board following each slope and a tie beam across the base.
## The kit's only long board is `Roof_FrontSupports`, a 5.49 m eave fascia, which is far too long
## for a 3.4 m slope and far too short for the pair, so the trim is built here instead.
##
## `base_position` is the gable infill's own base position, and `half_width`/`base_y`/`apex_y` are
## the same measured triangle the infill was built from, so the two agree by construction.
static func gable_trim(
	parent: Node3D,
	node_name: String,
	base_position: Vector3,
	yaw: float,
	half_width: float,
	base_y: float,
	apex_y: float,
	board: float,
	depth: float,
	material: BaseMaterial3D = null
) -> void:
	if material == null:
		material = timber_material()
	var rise: float = apex_y - base_y
	var slope: float = sqrt(half_width * half_width + rise * rise)
	var pitch: float = atan2(rise, half_width)
	# The boards sit on the infill's face, offset along the slope's outward normal.
	var standoff: float = board * 0.5 + 0.015
	for side: int in 2:
		var sign: float = 1.0 if side == 0 else -1.0
		var normal: Vector3 = Vector3(sign * rise, half_width, 0.0) / slope
		var mid: Vector3 = base_position + Vector3(sign * half_width * 0.5, base_y + rise * 0.5, 0.0) + normal * standoff
		_sloped_board(
			parent,
			"%sBarge%s" % [node_name, "E" if side == 0 else "W"],
			mid, slope, board, depth, -sign * pitch, material
		)
	_box(
		parent,
		"%sTie" % node_name,
		base_position + Vector3(0.0, board * 0.5, 0.0),
		Vector3(half_width * 2.0, board, depth),
		material
	)


## A window as the learner sees it: the kit's window wall, shutters on its face, and a sill and
## window box under it.
##
## `Wall_Plaster_Window_Wide_Flat` is a solid wall carrying a brick-surround window, measured rather
## than named, so what is missing is everything around it. The kit ships the shutters but no sill
## and no box, and a window with neither reads as a hole in a wall rather than something a person
## lives behind. `centre` is the wall piece's origin and `yaw` its facing; `window_base_y` is the
## measured bottom of the opening and `window_centre_y` the vertical centre the shutters hang over.
static func window_unit(
	parent: Node3D,
	body: StaticBody3D,
	centre: Vector3,
	yaw: float,
	window_base_y: float,
	window_centre_y: float,
	shutters_key: String = "window_shutters"
) -> void:
	place_wall_or_floor(parent, body, "wall_window", centre, yaw)
	# Shutters on the face, proud of the plaster.
	var face: Vector3 = Vector3(0.0, window_centre_y, -0.314 - 0.12).rotated(Vector3.UP, yaw)
	place_centred(parent, shutters_key, centre + face, yaw)
	# Sill, then the window box hanging under it.
	_box(parent, "WindowSill", centre + Vector3(0.0, window_base_y - 0.05, -0.36).rotated(Vector3.UP, yaw), Vector3(1.5, 0.10, 0.20), stone_material(), body)
	_box(parent, "WindowBox", centre + Vector3(0.0, window_base_y - 0.18, -0.44).rotated(Vector3.UP, yaw), Vector3(1.2, 0.16, 0.26), timber_material(), body)
	_box(
		parent,
		"WindowBoxFoliage",
		centre + Vector3(0.0, window_base_y - 0.09, -0.44).rotated(Vector3.UP, yaw),
		Vector3(1.1, 0.12, 0.22),
		flat_material(Color(0.14, 0.32, 0.13))
	)


## A small attic window for a gable infill: a pane, a timber frame and a sill, sized to sit inside
## the triangle without touching its edges. Built here for the same reason as the trim -- the kit has
## nothing this size -- and placed by the caller on the infill's own plane.
##
## The gable infill is a solid triangle facing the caller's outward direction, so this is a glazed
## surface set into it: a pane with a timber frame, finished off with a sill and a glazing bar.
static func loft_window(
	parent: Node3D,
	centre: Vector3,
	yaw: float,
	width: float,
	height: float
) -> void:
	var facing: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var depth: float = 0.09
	_quad(parent, "LoftPane", centre + facing * 0.01, Vector2(width, height), yaw, pane_material())
	# Frame: sill, head and jambs, slightly proud of the pane.
	var frame: float = 0.055
	_box(parent, "LoftSill", centre + (Vector3(0.0, -height * 0.5 - frame * 0.5, 0.0) + facing * depth * 0.5).rotated(Vector3.UP, yaw), Vector3(width + frame * 2.0, frame, depth), timber_material())
	_box(parent, "LoftHead", centre + (Vector3(0.0, height * 0.5 + frame * 0.5, 0.0) + facing * depth * 0.5).rotated(Vector3.UP, yaw), Vector3(width + frame * 2.0, frame, depth), timber_material())
	_box(parent, "LoftJambW", centre + (Vector3(-width * 0.5 - frame * 0.5, 0.0, 0.0) + facing * depth * 0.5).rotated(Vector3.UP, yaw), Vector3(frame, height, depth), timber_material())
	_box(parent, "LoftJambE", centre + (Vector3(width * 0.5 + frame * 0.5, 0.0, 0.0) + facing * depth * 0.5).rotated(Vector3.UP, yaw), Vector3(frame, height, depth), timber_material())
	# A glazing bar, so the pane reads as a four-light window rather than a dark rectangle.
	_box(parent, "LoftBarV", centre + (Vector3(0.0, 0.0, 0.0) + facing * depth).rotated(Vector3.UP, yaw), Vector3(frame * 0.6, height, depth), timber_material())
	_box(parent, "LoftBarH", centre + (Vector3(0.0, 0.0, 0.0) + facing * depth).rotated(Vector3.UP, yaw), Vector3(width, frame * 0.6, depth), timber_material())


## A warm light inside a building, so the interior reads as a room someone is in rather than a black
## box when the learner looks through the door. The kit ships no fixtures, and the sun alone leaves
## the corners dark from every angle the door does not face.
static func interior_light(parent: Node3D, centre: Vector3, energy: float = 6.0, range: float = 7.0) -> void:
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "InteriorLight"
	light.position = centre
	light.light_color = Color(1.0, 0.82, 0.58)
	light.light_energy = energy
	light.omni_range = range
	light.shadow_enabled = false
	parent.add_child(light)


## A run of the kit's own border edging, for the edges of a path, a porch or a garden bed.
## `prop_border` is 2.0 m long with its origin at one end of its depth, so `count` of them laid from
## `start` along the local X cover `count` * 2.0 m.
static func border_run(
	parent: Node3D,
	body: StaticBody3D,
	start: Vector3,
	count: int,
	yaw: float,
	material: BaseMaterial3D = null
) -> void:
	if material == null:
		material = timber_material()
	for index: int in count:
		var offset: Vector3 = Vector3(2.0 * float(index), 0.0, 0.0).rotated(Vector3.UP, yaw)
		place_centred(parent, "prop_border", start + offset, yaw, body)
