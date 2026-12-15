class_name ParishChurch
extends RefCounted
## WORD QUEST - the Church stop (Day 3): a Filipino provincial Catholic parish church.
##
## Replaces the Medieval-Village box church and its fenced yard. The reference is a small
## barangay parish church in the San Isidro Labrador (Pulilan) / San Geronimo (Morong) family:
## a symmetrical cream façade around a deep arched portal, a stepped pediment, one square bell
## tower with real arched bell openings and a bronze bell, tall arched side windows, and a
## red-brown clay-tile gable roof over a nave that runs back behind the façade.
##
## The churchyard is open by design: no fence, no gate, no courtyard wall. A paved forecourt
## and a short walkway to the street carry the learner from the road to the door, and the rest
## of the site is lawn with a few ornamental plants.
##
## Build conventions:
##   * Everything is built in the church's own frame. Local +x is east, local +z is south (the
##     façade faces the street side and the Day 3 signpost), local y = 0 is the village plate.
##     `build()` receives the site so the position stays owned by `VillageWorld`.
##   * Every dimension derives from the constants below; the two halves of the façade, the two
##     roof planes, the two door leaves and the four tower faces are all generated from the same
##     numbers, so the building cannot come out lopsided.
##   * Collision is added to the solid ground-level elements only (walls, façade, plinth, pews,
##     altar). Trim, arches, the bell, the tower and the roof are decorative or unreachable and
##     carry none, so there is no invisible obstacle in the churchyard.
##   * GL Compatibility only: boxes, cylinders, a torus and small SurfaceTool meshes. No
##     shaders, no Vulkan-only features.

# --- Plan ---------------------------------------------------------------------------------
## Outer nave: 8.0 m wide, 10.0 m long. The façade sits on the south end, the rear wall closes
## the north end. The nave is deliberately longer than it is wide; the old church was 8 x 8.
const NAVE_HALF_WIDTH: float = 4.00
const NAVE_FRONT_Z: float = 4.00
const NAVE_BACK_Z: float = -6.00
const WALL_THICKNESS: float = 0.32
const WALL_HEIGHT: float = 5.10
const PLINTH_HEIGHT: float = 0.30
const PLINTH_DEPTH: float = 0.36

## The façade block is wider than the nave and a full metre thick: the portal reads as a deep
## recess, and the pediment plugs the front of the roof.
const FACADE_HALF_WIDTH: float = 4.30
const FACADE_HEIGHT: float = 6.50
const FACADE_BACK_Z: float = 3.00

## Central arched double door: 2.6 m clear, springing at 2.7 m, semicircular head.
const DOOR_HALF_WIDTH: float = 1.30
const DOOR_SPRING_Y: float = 2.70
const DOOR_ARCH_THICKNESS: float = 0.54
const DOOR_LEAF_HEIGHT: float = 2.60
const DOOR_HINGE_Z: float = 3.02
const DOOR_OPEN_ANGLE: float = 1.75

## Roof: a gable whose underside meets the wall head at the wall plane, with a 0.5 m eave.
const ROOF_UNDERSIDE_AT_WALL: float = 5.12
const ROOF_UNDERSIDE_RIDGE: float = 8.55
const ROOF_THICKNESS: float = 0.16
const ROOF_OVERHANG: float = 0.50
## The roof starts inside the façade block (which is 1 m thick, z 3.0 .. 4.0): from the front the
## pediment closes it, so no tile edge cuts across the façade's face.
const ROOF_FRONT_Z: float = 3.50
## The pediment above the cornice is a 0.55 m parapet, not a 1 m block: from the side it reads as
## the top of the façade, not as a stack of blocks on the roof.
const PEDIMENT_DEPTH: float = 0.55
const ROOF_BACK_Z: float = -6.45

## A single white cross crowns the front gable. No tower, no steeple, no belfry. It is sized to
## stay recognisable from the Choose Your Character camera (about 39 m away) while remaining a
## modest fraction of the 8.6 m facade: 1.35 m tall and 1.52 m across, on a 0.12 m thick frame.
const GABLE_CROSS_HEIGHT: float = 1.35
const GABLE_CROSS_ARM: float = 0.76
const GABLE_CROSS_THICKNESS: float = 0.12

## Stepped pediment: (top y, half width) from the façade cornice upward.
const PEDIMENT_STEPS: Array[Vector2] = [
	Vector2(7.20, 4.15),
	Vector2(8.20, 2.90),
	Vector2(8.65, 1.70),
	Vector2(8.95, 0.80),
]
const PEDIMENT_BASE_Y: float = 6.50
const ROSE_WINDOW_RADIUS: float = 0.36
const ROSE_WINDOW_Y: float = 7.70

## Churchyard: a small forecourt in front of the façade and one walkway to the street. The
## Day 3 signpost stands at local (+2.4, +8.6), on the forecourt.
const FORECOURT_HALF_WIDTH: float = 4.30
const FORECOURT_FRONT_Z: float = 9.40
const WALKWAY_X_MIN: float = 4.30
const WALKWAY_X_MAX: float = 6.80
const WALKWAY_Z_MIN: float = 6.60
const WALKWAY_Z_MAX: float = 9.00

## Tall arched side windows: three bays per side, plus one light each side of the portal.
const WINDOW_BAYS: Array[float] = [1.00, -1.60, -4.20]
const WINDOW_SILL_Y: float = 2.15
const WINDOW_WIDTH: float = 0.95
const WINDOW_RECT_HEIGHT: float = 1.55
const FACADE_WINDOW_X: float = 2.60
const FACADE_WINDOW_SILL_Y: float = 3.05
const FACADE_WINDOW_WIDTH: float = 0.72
const FACADE_WINDOW_RECT_HEIGHT: float = 0.95

## Sign: a framed CHURCH plaque on the façade above the portal, clear of the arch and cornice.
const SIGN_CENTRE_Y: float = 4.95
const SIGN_WIDTH: float = 2.40
const SIGN_HEIGHT: float = 0.72

# --- Materials ----------------------------------------------------------------------------
const CREAM_TINT: Color = Color(1.00, 0.965, 0.905)
const STONE: Color = Color(0.735, 0.695, 0.590)
const TRIM: Color = Color(0.835, 0.800, 0.690)
const RIDGE: Color = Color(0.400, 0.195, 0.135)
const TIMBER: Color = Color(0.300, 0.180, 0.090)
const DOOR_WOOD: Color = Color(0.435, 0.255, 0.130)
const IRON: Color = Color(0.130, 0.125, 0.115)
const GLASS: Color = Color(0.115, 0.155, 0.195)
const BRONZE: Color = Color(0.560, 0.430, 0.190)
const WHITE: Color = Color(0.955, 0.940, 0.880)
const GOLD: Color = Color(0.860, 0.700, 0.300)
const PAVING: Color = Color(0.600, 0.585, 0.530)
const PAVING_LIGHT: Color = Color(0.700, 0.680, 0.610)
const FLOOR_STONE: Color = Color(0.755, 0.725, 0.635)
const CARPET: Color = Color(0.380, 0.105, 0.105)
const PEW_WOOD: Color = Color(0.470, 0.310, 0.170)
const DRAPE: Color = Color(0.340, 0.115, 0.115)
const BELL_TOWER_STONE: Color = Color(0.800, 0.775, 0.690)

## Ornamental plants, all existing village ground-cover assets: (key, local x, local z, scale).
const ORNAMENTALS: Array = [
	["bush_flowering", -5.70, 5.20, 1.00],
	["flower_group", -5.50, 7.40, 0.95],
	["bush_flowering", 5.20, 5.20, 1.05],
	["flower_group", 5.15, 7.40, 0.90],
	["plant", 5.30, -1.60, 0.95],
	["fern", 5.25, -4.40, 0.90],
	["bush_common", -5.30, -2.30, 0.95],
	["plant", -5.35, -4.90, 1.00],
	["flower_group", -2.20, -7.40, 0.95],
	["bush_flowering", 2.60, -7.50, 1.00],
]

static var _unit_box: BoxMesh = null
static var _flat_cache: Dictionary = {}
static var _plaster: StandardMaterial3D = null
static var _plaster_double: StandardMaterial3D = null
static var _tiles: StandardMaterial3D = null
static var _glass: StandardMaterial3D = null
static var _bronze: StandardMaterial3D = null


## Builds the whole Church location under a new `Church` root at `site`.
static func build(world: Node, site: Vector3) -> void:
	if world == null:
		push_error("ParishChurch: build() needs a world node.")
		return
	if world.get_node_or_null("Church") != null:
		return
	var root: Node3D = Node3D.new()
	root.name = "Church"
	root.position = site
	world.add_child(root)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ChurchBody"
	root.add_child(body)
	_build_grounds(root)
	_build_walls(root, body)
	_build_facade(root, body)
	_build_roof(root)
	_build_front_gable(root)
	_build_interior(root, body)
	_build_landscaping(root)
	_build_sign(root)


# --- Grounds ------------------------------------------------------------------------------
static func _build_grounds(root: Node3D) -> void:
	# Nave floor: flush with the plate, so the doorway has no step to climb.
	_box(root, "NaveFloor", Vector3(0.0, 0.0, -1.50), Vector3(7.68, 0.08, 9.0), _flat(FLOOR_STONE))
	# Deep threshold under the portal, one shallow sill proud of the paving.
	_box(root, "DoorThreshold", Vector3(0.0, 0.0, 3.50), Vector3(2.90, 0.09, 1.10), _flat(STONE))
	_box(root, "DoorSill", Vector3(0.0, 0.0, 4.00), Vector3(3.00, 0.08, 0.26), _flat(TRIM))
	# Paved forecourt: 8.6 x 5.4 m, a forecourt rather than a plaza.
	_box(
		root, "Forecourt",
		Vector3(0.0, 0.0, (NAVE_FRONT_Z + FORECOURT_FRONT_Z) * 0.5),
		Vector3(FORECOURT_HALF_WIDTH * 2.0, 0.07, FORECOURT_FRONT_Z - NAVE_FRONT_Z),
		_flat(PAVING)
	)
	# A lighter centre panel from the portal to the walkway, so the entrance reads as an axis.
	_box(
		root, "ForecourtAxis",
		Vector3(0.0, 0.004, (NAVE_FRONT_Z + FORECOURT_FRONT_Z) * 0.5),
		Vector3(2.90, 0.07, FORECOURT_FRONT_Z - NAVE_FRONT_Z - 0.20),
		_flat(PAVING_LIGHT)
	)
	# Walkway to the street shoulder on the east side of the forecourt.
	_box(
		root, "Walkway",
		Vector3((WALKWAY_X_MIN + WALKWAY_X_MAX) * 0.5, 0.0, (WALKWAY_Z_MIN + WALKWAY_Z_MAX) * 0.5),
		Vector3(WALKWAY_X_MAX - WALKWAY_X_MIN, 0.06, WALKWAY_Z_MAX - WALKWAY_Z_MIN),
		_flat(PAVING)
	)
	# Deep red runner down the aisle.
	_box(root, "AisleCarpet", Vector3(0.0, 0.045, -1.20), Vector3(2.40, 0.012, 8.20), _flat(CARPET))


# --- Walls --------------------------------------------------------------------------------
static func _build_walls(root: Node3D, body: StaticBody3D) -> void:
	var length: float = NAVE_FRONT_Z - NAVE_BACK_Z
	var centre_z: float = (NAVE_FRONT_Z + NAVE_BACK_Z) * 0.5
	var wall_x: float = NAVE_HALF_WIDTH - WALL_THICKNESS * 0.5
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		_box(
			root, "NaveWall%s" % tag,
			Vector3(side * wall_x, WALL_HEIGHT * 0.5, centre_z),
			Vector3(WALL_THICKNESS, WALL_HEIGHT, length),
			_cream(), body, true
		)
		for bay: int in WINDOW_BAYS.size():
			_arched_window(
				root, "NaveWindow%s%d" % [tag, bay],
				Vector3(side * NAVE_HALF_WIDTH, WINDOW_SILL_Y, WINDOW_BAYS[bay]),
				WINDOW_WIDTH, WINDOW_RECT_HEIGHT, side * PI * 0.5
			)
	_box(
		root, "NaveWallRear",
		Vector3(0.0, WALL_HEIGHT * 0.5, NAVE_BACK_Z + WALL_THICKNESS * 0.5),
		Vector3(NAVE_HALF_WIDTH * 2.0, WALL_HEIGHT, WALL_THICKNESS),
		_cream(), body, true
	)
	# Rear gable, closing the roof's north end, with one small arched light so the rear elevation
	# still reads as a church rather than as the back of a shed.
	_gable_prism(
		root, "RearGable", Vector3(0.0, WALL_HEIGHT, NAVE_BACK_Z + WALL_THICKNESS * 0.5),
		NAVE_HALF_WIDTH, ROOF_UNDERSIDE_RIDGE - WALL_HEIGHT, WALL_THICKNESS
	)
	_arched_window(
		root, "RearGableWindow", Vector3(0.0, 6.20, NAVE_BACK_Z), 0.70, 0.90, PI
	)
	_build_plinth(root, body)


## Foundation course around the building, split across the doorway so the threshold stays
## walkable. Built here rather than with `WorldBuildingKit.plinth_ring`, whose band colliders are
## one-metre cubes: a church with a 0.30 m course needs colliders that are the course, not a
## 1 m invisible block in front of the portal.
static func _build_plinth(root: Node3D, body: StaticBody3D) -> void:
	var half_x: float = NAVE_HALF_WIDTH + PLINTH_DEPTH * 0.5
	var front_z: float = NAVE_FRONT_Z + PLINTH_DEPTH * 0.5
	var back_z: float = NAVE_BACK_Z - PLINTH_DEPTH * 0.5
	var centre_y: float = PLINTH_HEIGHT * 0.5
	var length: float = front_z - back_z
	for side: float in [-1.0, 1.0]:
		_box(
			root, "ChurchPlinth%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * half_x, centre_y, (front_z + back_z) * 0.5),
			Vector3(PLINTH_DEPTH, PLINTH_HEIGHT, length), _flat(STONE), body, true
		)
	_box(
		root, "ChurchPlinthNorth", Vector3(0.0, centre_y, back_z),
		Vector3(half_x * 2.0 + PLINTH_DEPTH, PLINTH_HEIGHT, PLINTH_DEPTH),
		_flat(STONE), body, true
	)
	# The south course is split around the portal, whose clear width plus a jamb reveal is 3.0 m.
	var gap_half: float = DOOR_HALF_WIDTH + 0.20
	var run: float = half_x + PLINTH_DEPTH * 0.5 - gap_half
	for side: float in [-1.0, 1.0]:
		_box(
			root, "ChurchPlinthSouth%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * (gap_half + run * 0.5), centre_y, front_z),
			Vector3(run, PLINTH_HEIGHT, PLINTH_DEPTH), _flat(STONE), body, true
		)


# --- Façade -------------------------------------------------------------------------------
static func _build_facade(root: Node3D, body: StaticBody3D) -> void:
	var facade_centre_z: float = (NAVE_FRONT_Z + FACADE_BACK_Z) * 0.5
	var facade_depth: float = NAVE_FRONT_Z - FACADE_BACK_Z
	var side_width: float = FACADE_HALF_WIDTH - DOOR_HALF_WIDTH
	# The wall above the portal starts at the arch's crown; the stone band stands proud of it.
	var head_top: float = DOOR_SPRING_Y + DOOR_HALF_WIDTH
	# Two full-height side panels leave the portal open; the panel above the arch closes the wall
	# from the arch's own crown outward, so nothing floats over the opening.
	for side: float in [-1.0, 1.0]:
		_box(
			root, "Facade%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * (DOOR_HALF_WIDTH + side_width * 0.5), FACADE_HEIGHT * 0.5, facade_centre_z),
			Vector3(side_width, FACADE_HEIGHT, facade_depth),
			_cream(), body, true
		)
	_box(
		root, "FacadeHead",
		Vector3(0.0, (head_top + FACADE_HEIGHT) * 0.5, facade_centre_z),
		Vector3(DOOR_HALF_WIDTH * 2.0, FACADE_HEIGHT - head_top, facade_depth),
		_cream(), body, true
	)
	# Portal: a deep stone arch band whose outer edge meets the wall's corners exactly, a
	# keystone, and the open timber double door standing in the recess.
	_arch_band(
		root, "DoorArch", Vector3(0.0, DOOR_SPRING_Y, NAVE_FRONT_Z + 0.05),
		DOOR_HALF_WIDTH, DOOR_ARCH_THICKNESS, 0.50, 0.0, _flat(STONE)
	)
	# The keystone sits on the arch's crown, not at its springing: at the springing it is a block
	# hanging in the middle of the doorway opening.
	_box(
		root, "DoorKeystone",
		Vector3(0.0, DOOR_SPRING_Y + DOOR_HALF_WIDTH + 0.24, NAVE_FRONT_Z + 0.10),
		Vector3(0.34, 0.56, 0.56), _flat(TRIM)
	)
	_build_door_leaves(root)
	for side: float in [-1.0, 1.0]:
		_arched_window(
			root, "FacadeWindow%s" % ("East" if side > 0.0 else "West"),
			Vector3(side * FACADE_WINDOW_X, FACADE_WINDOW_SILL_Y, NAVE_FRONT_Z),
			FACADE_WINDOW_WIDTH, FACADE_WINDOW_RECT_HEIGHT, 0.0
		)
	# Pilasters: two flanking the portal, two at the outer corners, each with a base and capital.
	for x: float in [
		-DOOR_HALF_WIDTH - 0.55, DOOR_HALF_WIDTH + 0.55,
		-FACADE_HALF_WIDTH + 0.25, FACADE_HALF_WIDTH - 0.25,
	]:
		_box(
			root, "FacadePilaster", Vector3(x, 2.55, NAVE_FRONT_Z + 0.07),
			Vector3(0.45, 5.10, 0.16), _cream()
		)
		_box(root, "FacadePilasterBase", Vector3(x, 0.22, NAVE_FRONT_Z + 0.10),
			Vector3(0.57, 0.44, 0.24), _flat(TRIM))
		_box(root, "FacadePilasterCapital", Vector3(x, 5.10, NAVE_FRONT_Z + 0.11),
			Vector3(0.62, 0.22, 0.26), _flat(TRIM))
	# One modest cornice under the gable: the mid-band was removed so the façade reads as a
	# simple barangay church rather than a stacked monumental one.
	_box(root, "FacadeCornice", Vector3(0.0, 6.38, facade_centre_z),
		Vector3(FACADE_HALF_WIDTH * 2.0 + 0.34, 0.30, facade_depth + 0.14), _flat(TRIM))


static func _build_door_leaves(root: Node3D) -> void:
	# Both leaves stand open into the nave, hinged at the inner face of the recess so they do not
	# cut through the reveal. The doorway is therefore genuinely walkable.
	for side: float in [-1.0, 1.0]:
		var tag: String = "West" if side < 0.0 else "East"
		var pivot: Node3D = Node3D.new()
		pivot.name = "DoorLeaf%s" % tag
		pivot.position = Vector3(side * DOOR_HALF_WIDTH, 0.0, DOOR_HINGE_Z)
		pivot.rotation.y = -side * DOOR_OPEN_ANGLE
		root.add_child(pivot)
		var leaf_width: float = DOOR_HALF_WIDTH - 0.04
		_box(
			pivot, "DoorLeaf%sPanel" % tag,
			Vector3(-side * leaf_width * 0.5, DOOR_LEAF_HEIGHT * 0.5, 0.0),
			Vector3(leaf_width, DOOR_LEAF_HEIGHT, 0.09), _flat(DOOR_WOOD)
		)
		# Two raised panels on the street face, and the iron ring pull at the leading edge.
		for row: float in [0.95, 2.05]:
			_box(
				pivot, "DoorLeaf%sRaised%d" % [tag, int(row * 100.0)],
				Vector3(-side * leaf_width * 0.5, row, 0.06),
				Vector3(leaf_width - 0.28, 0.86, 0.035), _flat(TIMBER)
			)
		var handle: MeshInstance3D = MeshInstance3D.new()
		handle.name = "DoorLeaf%sRing" % tag
		var torus: TorusMesh = TorusMesh.new()
		torus.inner_radius = 0.055
		torus.outer_radius = 0.085
		torus.rings = 12
		torus.ring_segments = 6
		handle.mesh = torus
		handle.material_override = _flat(IRON)
		handle.position = Vector3(-side * (leaf_width - 0.16), 1.24, 0.09)
		handle.rotation.x = PI * 0.5
		pivot.add_child(handle)


static func _build_pediment(root: Node3D) -> void:
	var centre_z: float = NAVE_FRONT_Z - PEDIMENT_DEPTH * 0.5
	var previous_y: float = PEDIMENT_BASE_Y
	for index: int in PEDIMENT_STEPS.size():
		var step: Vector2 = PEDIMENT_STEPS[index]
		var height: float = step.x - previous_y
		var centre_y: float = (previous_y + step.x) * 0.5
		_box(
			root, "PedimentStep%d" % (index + 1),
			Vector3(0.0, centre_y, centre_z),
			Vector3(step.y * 2.0, height, PEDIMENT_DEPTH), _cream()
		)
		# A slim trim cap on each step: the cornice that makes the setback read as a step and not
		# as one flat wall with a jagged outline.
		_box(
			root, "PedimentCap%d" % (index + 1),
			Vector3(0.0, step.x - 0.04, centre_z + 0.03),
			Vector3(step.y * 2.0 + 0.16, 0.12, PEDIMENT_DEPTH + 0.08), _flat(TRIM)
		)
		previous_y = step.x
	# A small round window in the second step, clear of both caps.
	var rose: MeshInstance3D = MeshInstance3D.new()
	rose.name = "PedimentRoseWindow"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = ROSE_WINDOW_RADIUS
	disc.bottom_radius = ROSE_WINDOW_RADIUS
	disc.height = 0.05
	disc.radial_segments = 20
	rose.mesh = disc
	rose.material_override = _glass_material()
	rose.position = Vector3(0.0, ROSE_WINDOW_Y, NAVE_FRONT_Z + 0.02)
	rose.rotation.x = PI * 0.5
	root.add_child(rose)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "PedimentRoseRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = ROSE_WINDOW_RADIUS - 0.02
	torus.outer_radius = ROSE_WINDOW_RADIUS + 0.10
	torus.rings = 20
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = _flat(TRIM)
	ring.position = rose.position + Vector3(0.0, 0.0, 0.03)
	ring.rotation.x = PI * 0.5
	root.add_child(ring)


# --- Roof ---------------------------------------------------------------------------------
static func _build_roof(root: Node3D) -> void:
	var run: float = NAVE_HALF_WIDTH + ROOF_OVERHANG
	var rise: float = ROOF_UNDERSIDE_RIDGE - ROOF_UNDERSIDE_AT_WALL
	var pitch: float = atan2(rise, NAVE_HALF_WIDTH)
	var eave_drop: float = run * rise / NAVE_HALF_WIDTH
	var eave_y: float = ROOF_UNDERSIDE_RIDGE - eave_drop
	var slope_length: float = Vector2(run, ROOF_UNDERSIDE_RIDGE - eave_y).length()
	var roof_length: float = ROOF_FRONT_Z - ROOF_BACK_Z
	var roof_z: float = (ROOF_FRONT_Z + ROOF_BACK_Z) * 0.5
	# The plate's mid-plane is the underside line lifted half a thickness along its own normal.
	var normal: Vector2 = Vector2(sin(pitch), cos(pitch))
	for side: float in [-1.0, 1.0]:
		var mid_x: float = side * run * 0.5
		var mid_y: float = (ROOF_UNDERSIDE_RIDGE + eave_y) * 0.5
		var centre: Vector3 = Vector3(
			mid_x + side * normal.x * ROOF_THICKNESS * 0.5,
			mid_y + normal.y * ROOF_THICKNESS * 0.5,
			roof_z
		)
		_box(
			root, "RoofPlane%s" % ("East" if side > 0.0 else "West"),
			centre, Vector3(slope_length + 0.04, ROOF_THICKNESS, roof_length),
			_tile_material(), null, false, Vector3(0.0, 0.0, -side * pitch)
		)
	# Ridge cap along the whole run, so the two planes meet in a tile ridge and not a seam.
	_box(
		root, "RoofRidge",
		Vector3(0.0, ROOF_UNDERSIDE_RIDGE + ROOF_THICKNESS + 0.02, roof_z),
		Vector3(0.52, 0.16, roof_length), _flat(RIDGE)
	)


# --- Front gable --------------------------------------------------------------------------
## A simple triangular gable closing the façade, matching the nave roof's pitch, with one small
## white cross at its apex. No tower, no steeple, no belfry.
static func _build_front_gable(root: Node3D) -> void:
	var gable_centre_z: float = NAVE_FRONT_Z - PEDIMENT_DEPTH * 0.5
	var gable_base_y: float = FACADE_HEIGHT
	var gable_rise: float = ROOF_UNDERSIDE_RIDGE - gable_base_y
	_gable_prism(
		root, "FrontGable", Vector3(0.0, gable_base_y, gable_centre_z),
		FACADE_HALF_WIDTH, gable_rise, PEDIMENT_DEPTH
	)
	_cross(
		root, "FrontCross",
		Vector3(0.0, ROOF_UNDERSIDE_RIDGE, gable_centre_z),
		GABLE_CROSS_HEIGHT, GABLE_CROSS_ARM, GABLE_CROSS_THICKNESS, _flat(WHITE)
	)
	# A small round window on the gable face, restrained ornament.
	var rose: MeshInstance3D = MeshInstance3D.new()
	rose.name = "PedimentRoseWindow"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = ROSE_WINDOW_RADIUS
	disc.bottom_radius = ROSE_WINDOW_RADIUS
	disc.height = 0.05
	disc.radial_segments = 20
	rose.mesh = disc
	rose.material_override = _glass_material()
	rose.position = Vector3(0.0, ROSE_WINDOW_Y, NAVE_FRONT_Z + 0.02)
	rose.rotation.x = PI * 0.5
	root.add_child(rose)
	var ring: MeshInstance3D = MeshInstance3D.new()
	ring.name = "PedimentRoseRing"
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = ROSE_WINDOW_RADIUS - 0.02
	torus.outer_radius = ROSE_WINDOW_RADIUS + 0.10
	torus.rings = 20
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = _flat(TRIM)
	ring.position = rose.position + Vector3(0.0, 0.0, 0.03)
	ring.rotation.x = PI * 0.5
	root.add_child(ring)


# --- Interior -----------------------------------------------------------------------------
static func _build_interior(root: Node3D, body: StaticBody3D) -> void:
	# Flat ceiling under the pitched roof, so the inside reads as a room.
	_box(root, "NaveCeiling", Vector3(0.0, 5.05, -1.50), Vector3(7.68, 0.10, 9.0), _cream())
	WorldBuildingKit.interior_light(root, Vector3(0.0, 3.60, -1.00), 7.0, 11.0)
	# Four rows of pews, two blocks, a 2.8 m aisle between them.
	var row_z: Array[float] = [1.20, -0.35, -1.90, -3.45]
	for row: int in row_z.size():
		for side: float in [-1.0, 1.0]:
			_pew(root, body, "%s%d" % ["West" if side < 0.0 else "East", row],
				side * 2.45, row_z[row])
	# Altar: draped table, gold cross and two candles, against a draped reredos.
	_box(root, "AltarTable", Vector3(0.0, 0.46, -4.70), Vector3(2.20, 0.92, 0.90),
		_flat(PEW_WOOD), body, true)
	_box(root, "AltarCloth", Vector3(0.0, 0.74, -4.66), Vector3(2.34, 0.54, 1.00), _flat(WHITE))
	_cross(root, "AltarCross", Vector3(0.0, 1.01, -4.66), 0.76, 0.38, 0.055, _flat(GOLD))
	for side: float in [-1.0, 1.0]:
		var candle: MeshInstance3D = MeshInstance3D.new()
		candle.name = "AltarCandle"
		var candle_mesh: CylinderMesh = CylinderMesh.new()
		candle_mesh.top_radius = 0.045
		candle_mesh.bottom_radius = 0.055
		candle_mesh.height = 0.30
		candle_mesh.radial_segments = 8
		candle.mesh = candle_mesh
		candle.material_override = _flat(WHITE)
		candle.position = Vector3(side * 0.78, 1.16, -4.66)
		root.add_child(candle)
	# Reredos on the rear wall: a cream frame around a red drape.
	_box(root, "ReredosDrape", Vector3(0.0, 2.30, NAVE_BACK_Z + 0.34), Vector3(1.70, 2.40, 0.06), _flat(DRAPE))
	for side: float in [-1.0, 1.0]:
		_box(root, "ReredosPilaster", Vector3(side * 1.05, 2.30, NAVE_BACK_Z + 0.36),
			Vector3(0.20, 2.60, 0.12), _flat(TRIM))
	_box(root, "ReredosHead", Vector3(0.0, 3.66, NAVE_BACK_Z + 0.36), Vector3(2.30, 0.20, 0.12), _flat(TRIM))
	_box(root, "ReredosSill", Vector3(0.0, 1.00, NAVE_BACK_Z + 0.36), Vector3(2.30, 0.16, 0.14), _flat(TRIM))


static func _pew(root: Node3D, body: StaticBody3D, tag: String, centre_x: float, centre_z: float) -> void:
	# The altar is at -Z from the pews, so a seated learner faces -Z and the backrest
	# belongs on the +Z side of the seat, behind them. (It was authored on the -Z side,
	# which turned every pew to face away from the altar and cross.)
	_box(root, "Pew%sSeat" % tag, Vector3(centre_x, 0.46, centre_z), Vector3(1.85, 0.10, 0.44), _flat(PEW_WOOD))
	_box(root, "Pew%sBack" % tag, Vector3(centre_x, 0.82, centre_z + 0.19), Vector3(1.85, 0.72, 0.09), _flat(PEW_WOOD))
	for side: float in [-1.0, 1.0]:
		_box(
			root, "Pew%sLeg%s" % [tag, "W" if side < 0.0 else "E"],
			Vector3(centre_x + side * 0.78, 0.22, centre_z + 0.02),
			Vector3(0.10, 0.44, 0.38), _flat(PEW_WOOD)
		)
	_collide(body, "Pew%s" % tag, Vector3(centre_x, 0.47, centre_z + 0.06), Vector3(1.85, 0.95, 0.55))


# --- Landscaping and sign -----------------------------------------------------------------
static func _build_landscaping(root: Node3D) -> void:
	var planting: Node3D = Node3D.new()
	planting.name = "Landscaping"
	root.add_child(planting)
	for spec: Array in ORNAMENTALS:
		var key: String = str(spec[0])
		var packed: PackedScene = ModelLibrary.nature(key)
		if packed == null:
			continue
		var plant: Node3D = packed.instantiate() as Node3D
		if plant == null:
			continue
		plant.name = "Ornament_%s" % key
		plant.position = Vector3(float(spec[1]), 0.0, float(spec[2]))
		var scale_value: float = float(spec[3])
		plant.scale = Vector3(scale_value, scale_value, scale_value)
		# A fixed spread of yaws, so the beds do not look like a copied row and the capture is
		# reproducible.
		plant.rotation.y = float(planting.get_child_count()) * 1.13
		planting.add_child(plant)


static func _build_sign(root: Node3D) -> void:
	var centre: Vector3 = Vector3(0.0, SIGN_CENTRE_Y, NAVE_FRONT_Z + 0.07)
	var backing: MeshInstance3D = MeshInstance3D.new()
	backing.name = "ChurchSignBacking"
	var backing_mesh: BoxMesh = BoxMesh.new()
	backing_mesh.size = Vector3(SIGN_WIDTH + 0.12, SIGN_HEIGHT + 0.12, 0.08)
	backing.mesh = backing_mesh
	backing.material_override = _flat(TIMBER)
	backing.position = centre
	root.add_child(backing)
	var face: MeshInstance3D = MeshInstance3D.new()
	face.name = "ChurchSignFace"
	var face_mesh: BoxMesh = BoxMesh.new()
	face_mesh.size = Vector3(SIGN_WIDTH, SIGN_HEIGHT, 0.10)
	face.mesh = face_mesh
	face.material_override = _flat(Color(0.660, 0.470, 0.260))
	face.position = centre + Vector3(0.0, 0.0, 0.02)
	root.add_child(face)
	var label: Label3D = Label3D.new()
	label.name = "ChurchSignLabel"
	label.text = "CHURCH"
	label.font_size = 48
	label.pixel_size = 0.004
	label.outline_size = 16
	label.modulate = Color(1.0, 1.0, 1.0)
	label.outline_modulate = Color(0.15, 0.10, 0.06)
	label.position = face.position + Vector3(0.0, 0.0, 0.065)
	root.add_child(label)


# --- Shared parts -------------------------------------------------------------------------
## A window on a wall face: recessed dark pane, stone jambs, sill and an arch band.
## `centre` sits on the wall face at the window's sill; `yaw` turns local +z outward.
static func _arched_window(
	parent: Node3D, node_name: String, centre: Vector3,
	width: float, rect_height: float, facing: float
) -> void:
	var window: Node3D = Node3D.new()
	window.name = node_name
	window.position = centre
	window.rotation.y = facing
	parent.add_child(window)
	var radius: float = width * 0.5
	# The kit wall is solid, so the glazing sits just proud of its face and the stone surround
	# stands a little prouder still — a recessed pane would be a pane buried inside the wall.
	var face: float = 0.010
	_box(window, "WindowPane", Vector3(0.0, rect_height * 0.5, face),
		Vector3(width, rect_height, 0.05), _glass_material())
	var head: MeshInstance3D = MeshInstance3D.new()
	head.name = "WindowPaneHead"
	var disc: CylinderMesh = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.05
	disc.radial_segments = 16
	head.mesh = disc
	head.material_override = _glass_material()
	head.position = Vector3(0.0, rect_height, face - 0.002)
	head.rotation.x = PI * 0.5
	window.add_child(head)
	# Stone surround.
	for side: float in [-1.0, 1.0]:
		_box(window, "WindowJamb", Vector3(side * (width * 0.5 + 0.055), rect_height * 0.5, 0.045),
			Vector3(0.11, rect_height, 0.09), _flat(STONE))
	_box(window, "WindowSill", Vector3(0.0, -0.08, 0.07), Vector3(width + 0.40, 0.16, 0.22), _flat(TRIM))
	_arch_band(window, "WindowArch", Vector3(0.0, rect_height, 0.045),
		radius, 0.13, 0.10, 0.0, _flat(STONE))


## A plaster gable: a triangular prism whose front face closes the building end.
static func _gable_prism(
	parent: Node3D, node_name: String, base_centre: Vector3,
	half_width: float, rise: float, thickness: float
) -> MeshInstance3D:
	var half_depth: float = thickness * 0.5
	var front: float = half_depth
	var back: float = -half_depth
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Vector3 = Vector3(-half_width, 0.0, 0.0)
	var right: Vector3 = Vector3(half_width, 0.0, 0.0)
	var apex: Vector3 = Vector3(0.0, rise, 0.0)
	# Front and back faces.
	_tri(tool, left + Vector3(0, 0, front), right + Vector3(0, 0, front), apex + Vector3(0, 0, front), Vector3(0, 0, 1))
	_tri(tool, right + Vector3(0, 0, back), left + Vector3(0, 0, back), apex + Vector3(0, 0, back), Vector3(0, 0, -1))
	# Two slopes and the base, so the prism is closed.
	_tri(tool, left + Vector3(0, 0, back), left + Vector3(0, 0, front), apex + Vector3(0, 0, front),
		Vector3(-rise, half_width, 0.0).normalized())
	_tri(tool, left + Vector3(0, 0, back), apex + Vector3(0, 0, front), apex + Vector3(0, 0, back),
		Vector3(-rise, half_width, 0.0).normalized())
	_tri(tool, right + Vector3(0, 0, front), right + Vector3(0, 0, back), apex + Vector3(0, 0, back),
		Vector3(rise, half_width, 0.0).normalized())
	_tri(tool, right + Vector3(0, 0, front), apex + Vector3(0, 0, back), apex + Vector3(0, 0, front),
		Vector3(rise, half_width, 0.0).normalized())
	_tri(tool, left + Vector3(0, 0, back), right + Vector3(0, 0, back), right + Vector3(0, 0, front), Vector3(0, -1, 0))
	_tri(tool, left + Vector3(0, 0, back), right + Vector3(0, 0, front), left + Vector3(0, 0, front), Vector3(0, -1, 0))
	tool.index()
	var gable: MeshInstance3D = MeshInstance3D.new()
	gable.name = node_name
	gable.mesh = tool.commit()
	gable.material_override = _cream_double()
	gable.position = base_centre
	parent.add_child(gable)
	return gable


## A half-annulus in the local XY plane, extruded along Z: the visible stone ring of an arch.
static func _arch_band(
	parent: Node3D, node_name: String, centre: Vector3, inner_radius: float,
	thickness: float, depth: float, yaw: float, material: BaseMaterial3D, segments: int = 14
) -> MeshInstance3D:
	var holder: Node3D = Node3D.new()
	holder.name = "%sRoot" % node_name
	holder.position = centre
	holder.rotation.y = yaw
	parent.add_child(holder)
	var half: float = depth * 0.5
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in segments:
		var a0: float = PI * float(index) / float(segments)
		var a1: float = PI * float(index + 1) / float(segments)
		var dir0: Vector2 = Vector2(cos(a0), sin(a0))
		var dir1: Vector2 = Vector2(cos(a1), sin(a1))
		var inner0: Vector2 = dir0 * inner_radius
		var inner1: Vector2 = dir1 * inner_radius
		var outer0: Vector2 = dir0 * (inner_radius + thickness)
		var outer1: Vector2 = dir1 * (inner_radius + thickness)
		_quad(tool,
			Vector3(inner0.x, inner0.y, half), Vector3(outer0.x, outer0.y, half),
			Vector3(outer1.x, outer1.y, half), Vector3(inner1.x, inner1.y, half), Vector3(0, 0, 1))
		_quad(tool,
			Vector3(inner1.x, inner1.y, -half), Vector3(outer1.x, outer1.y, -half),
			Vector3(outer0.x, outer0.y, -half), Vector3(inner0.x, inner0.y, -half), Vector3(0, 0, -1))
		var mid: Vector2 = Vector2(cos((a0 + a1) * 0.5), sin((a0 + a1) * 0.5))
		_quad(tool,
			Vector3(outer0.x, outer0.y, half), Vector3(outer1.x, outer1.y, half),
			Vector3(outer1.x, outer1.y, -half), Vector3(outer0.x, outer0.y, -half),
			Vector3(mid.x, mid.y, 0))
		_quad(tool,
			Vector3(inner1.x, inner1.y, half), Vector3(inner0.x, inner0.y, half),
			Vector3(inner0.x, inner0.y, -half), Vector3(inner1.x, inner1.y, -half),
			Vector3(-mid.x, -mid.y, 0))
	# The two springing ends.
	for direction: Vector2 in [Vector2(1, 0), Vector2(-1, 0)]:
		_quad(tool,
			Vector3(direction.x * inner_radius, 0.0, half), Vector3(direction.x * (inner_radius + thickness), 0.0, half),
			Vector3(direction.x * (inner_radius + thickness), 0.0, -half), Vector3(direction.x * inner_radius, 0.0, -half),
			Vector3(0, -1, 0))
	tool.index()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = tool.commit()
	mesh.material_override = material
	holder.add_child(mesh)
	return mesh


## The plaster above an arched opening: the region between the arc and the stage's top line.
static func _arch_spandrel(
	parent: Node3D, node_name: String, spring_centre: Vector3,
	radius: float, head_height: float, yaw: float, segments: int = 14
) -> MeshInstance3D:
	var holder: Node3D = Node3D.new()
	holder.name = "%sRoot" % node_name
	holder.position = spring_centre
	holder.rotation.y = yaw
	parent.add_child(holder)
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in segments:
		var a0: float = PI * float(index) / float(segments)
		var a1: float = PI * float(index + 1) / float(segments)
		var x0: float = cos(a0) * radius
		var x1: float = cos(a1) * radius
		var y0: float = sin(a0) * radius
		var y1: float = sin(a1) * radius
		_quad(tool,
			Vector3(x0, y0, 0.002), Vector3(x1, y1, 0.002),
			Vector3(x1, head_height, 0.002), Vector3(x0, head_height, 0.002), Vector3(0, 0, 1))
		_quad(tool,
			Vector3(x1, y1, -0.002), Vector3(x0, y0, -0.002),
			Vector3(x0, head_height, -0.002), Vector3(x1, head_height, -0.002), Vector3(0, 0, -1))
	tool.index()
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = tool.commit()
	mesh.material_override = _cream_double()
	holder.add_child(mesh)
	return mesh


static func _cross(
	parent: Node3D, node_name: String, base: Vector3,
	height: float, arm: float, thickness: float, material: BaseMaterial3D
) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = node_name
	node.position = base
	parent.add_child(node)
	_box(node, "CrossUpright", Vector3(0.0, height * 0.5, 0.0), Vector3(thickness, height, thickness), material)
	_box(node, "CrossBar", Vector3(0.0, height * 0.68, 0.0), Vector3(arm * 2.0, thickness, thickness), material)
	return node


# --- Low-level helpers --------------------------------------------------------------------
static func _box(
	parent: Node3D, node_name: String, centre: Vector3, size: Vector3,
	material: BaseMaterial3D, body: StaticBody3D = null, collide: bool = false,
	rotation: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = _unit_box
	mesh.position = centre
	mesh.scale = size
	mesh.rotation = rotation
	mesh.material_override = material
	parent.add_child(mesh)
	if collide and body != null:
		_collide(body, node_name, centre, size, rotation)
	return mesh


static func _collide(
	body: StaticBody3D, node_name: String, centre: Vector3, size: Vector3,
	rotation: Vector3 = Vector3.ZERO
) -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = node_name
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = centre
	shape.rotation = rotation
	body.add_child(shape)


static func _quad(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3
) -> void:
	for point: Vector3 in [a, b, c, a, c, d]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x, point.y) * 0.5)
		tool.add_vertex(point)


static func _tri(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	for point: Vector3 in [a, b, c]:
		tool.set_normal(normal)
		tool.set_uv(Vector2(point.x, point.y) * 0.5)
		tool.add_vertex(point)


static func _flat(color: Color) -> StandardMaterial3D:
	var key: String = color.to_html(false)
	if _flat_cache.has(key):
		return _flat_cache[key] as StandardMaterial3D
	var material: StandardMaterial3D = WorldBuildingKit.flat_material(color)
	_flat_cache[key] = material
	return material


## The village's own cream plaster, warmed very slightly toward ivory so the church reads as
## aged concrete rather than as another cottage wall, with the texture repeated at roughly the
## kit's own wall density (about one tile per 2 m).
static func _cream() -> StandardMaterial3D:
	if _plaster == null:
		_plaster = ModelLibrary.material_for_texture(
			ModelLibrary.village("wall_straight"), "T_Plaster_BaseColor.png"
		)
		if _plaster == null:
			_plaster = WorldBuildingKit.flat_material(Color(0.870, 0.840, 0.740))
		else:
			_plaster.albedo_color = CREAM_TINT
			_plaster.uv1_scale = Vector3(2.0, 1.6, 1.0)
	if _plaster == null:
		return _flat(Color(0.870, 0.840, 0.740))
	return _plaster


## The same plaster, double-sided: gables and spandrels are thin plates and must not vanish when
## seen from the inside of the roof. One shared copy, so the static batcher merges all of them
## into a single draw call.
static func _cream_double() -> StandardMaterial3D:
	if _plaster_double == null:
		_plaster_double = _cream().duplicate() as StandardMaterial3D
		_plaster_double.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _plaster_double


## The village's round clay tiles, repeated along the slope so the rows stay about a metre
## apart instead of stretching over the whole roof.
static func _tile_material() -> StandardMaterial3D:
	if _tiles == null:
		_tiles = ModelLibrary.material_for_texture(
			ModelLibrary.village("roof_6x8"), "T_RoundTiles_BaseColor.png"
		)
		if _tiles == null:
			_tiles = WorldBuildingKit.flat_material(Color(0.560, 0.295, 0.205))
		else:
			_tiles.uv1_scale = Vector3(1.0, 2.6, 1.0)
			_tiles.roughness = 0.88
	if _tiles == null:
		return _flat(Color(0.560, 0.295, 0.205))
	return _tiles


static func _glass_material() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = GLASS
		_glass.roughness = 0.28
		_glass.metallic = 0.30
		_glass.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


static func _bronze_material() -> StandardMaterial3D:
	if _bronze == null:
		_bronze = StandardMaterial3D.new()
		_bronze.albedo_color = BRONZE
		_bronze.metallic = 0.55
		_bronze.roughness = 0.38
	return _bronze
