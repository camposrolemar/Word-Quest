class_name GymnasiumInterior
extends RefCounted
## Procedural basketball dressing for the production Gymnasium.
##
## The building shell, walls, roof, doors, plinth, marker and fence are built and verified
## elsewhere. This builder only adds the interior: court paint, two hoops, basketballs, modest
## bleachers, court lighting, exposed roof trusses and a scoreboard. Everything is low-poly
## primitives with the village's flat materials. Only fixed furniture carries collision;
## markings, goals, balls and fixtures are decorative.
##
## The court runs along the building's long X axis (the long axis is X, the short axis is Z), so
## the two endlines are planes of constant x and the two sidelines run along X. Both rings sit
## BASKET_X = 6.461 m either side of the centre; the double-door entrance stays at the south
## (z = centre.z + 6).

## Compact FIBA-proportional court: every FIBA dimension multiplied by 0.52.
##
##   FIBA                            x 0.52          built
##   court 28.00 x 15.00 m        -> 14.56 x 7.80 m   COURT_LENGTH / COURT_WIDTH
##   centre circle r 1.80 m       -> r 0.936 m        CENTRE_CIRCLE_RADIUS
##   key 4.90 x 5.80 m            -> 2.548 x 3.016 m  KEY_WIDTH / KEY_DEPTH
##   free-throw circle r 1.80 m   -> r 0.936 m        FREE_THROW_RADIUS
##   three-point r 6.75 m         -> r 3.510 m        THREE_POINT_RADIUS
##   corner line 0.90 m in        -> 0.468 m          CORNER_OFFSET
##   basket 1.575 m in            -> 0.819 m          BASKET_FROM_ENDLINE
##
## Every marking and both goals are derived from these constants. The two ends are built by the
## same code with `side = -1` (west) and `side = +1` (east), so nothing mirrors a coordinate by
## hand and the court cannot come out asymmetric.
const FIBA_COURT_LENGTH: float = 28.0
const FIBA_COURT_WIDTH: float = 15.0
const COURT_SCALE: float = 0.52
const COURT_LENGTH: float = FIBA_COURT_LENGTH * COURT_SCALE          # 14.56
const COURT_WIDTH: float = FIBA_COURT_WIDTH * COURT_SCALE            # 7.80
const COURT_HALF_X: float = COURT_LENGTH * 0.5                       # 7.28
const COURT_HALF_Z: float = COURT_WIDTH * 0.5                        # 3.90
## FIBA court lines are 5 cm. This is an absolute readable width, not scaled further.
const LINE_WIDTH: float = 0.05
const LINE_Y: float = 0.022
const CENTRE_CIRCLE_RADIUS: float = 1.8 * COURT_SCALE                # 0.936
const KEY_WIDTH: float = 4.9 * COURT_SCALE                           # 2.548
const KEY_DEPTH: float = 5.8 * COURT_SCALE                           # 3.016
const FREE_THROW_RADIUS: float = CENTRE_CIRCLE_RADIUS                # 0.936
const THREE_POINT_RADIUS: float = 6.75 * COURT_SCALE                 # 3.510
const CORNER_OFFSET: float = 0.9 * COURT_SCALE                       # 0.468
const BASKET_FROM_ENDLINE: float = 1.575 * COURT_SCALE               # 0.819
## X offset of the free-throw line from the court centre (the key is this deep).
const KEY_LINE_X: float = COURT_HALF_X - KEY_DEPTH                   # 4.264
## X offset of the ring centre from the court centre.
const BASKET_X: float = COURT_HALF_X - BASKET_FROM_ENDLINE           # 6.461
## Z offset of the three-point corner lines from the court centre.
const CORNER_Z: float = COURT_HALF_Z - CORNER_OFFSET                 # 3.432
## Distance from the court-facing board plane to the rim centre.
const RIM_TO_BOARD_FACE: float = 0.195
const BOARD_THICKNESS: float = 0.10
## The board hangs behind the ring, toward its own endline, so it is placed from its face.
const BOARD_FACE_X: float = BASKET_X + RIM_TO_BOARD_FACE             # 6.656
const BOARD_X: float = BOARD_FACE_X + BOARD_THICKNESS * 0.5          # 6.706
## Freestanding goal frame, outboard of the endline (COURT_HALF_X = 7.28).
const GOAL_POLE_X: float = 7.9
const LINE_COLOUR: Color = Color(0.94, 0.94, 0.86)
const PAINT_COLOUR: Color = Color(0.34, 0.55, 0.73)
const WOOD: Color = Color(0.60, 0.41, 0.22)
const DARK_WOOD: Color = Color(0.30, 0.18, 0.09)
const STEEL: Color = Color(0.62, 0.66, 0.68)
const BOARD: Color = Color(0.93, 0.92, 0.84)
const ORANGE: Color = Color(0.92, 0.45, 0.12)
const SEAM: Color = Color(0.24, 0.15, 0.08)
const LAMP: Color = Color(1.0, 0.96, 0.78)
const ROOF_SHEET: Color = Color(0.52, 0.60, 0.62)
const ROOF_RIB: Color = Color(0.43, 0.50, 0.52)
## Barrel-vault profile spanning the court's short (Z) axis, ridge along the long X axis.
const ROOF_HALF_SPAN: float = 6.6
const ROOF_HALF_LENGTH: float = 8.6
const ROOF_EAVE_Y: float = 4.70
const ROOF_RISE: float = 2.10


## `centre` is SITE_GYMNASIUM. All geometry is parented to the Gymnasium root; colliders are
## added to its existing StaticBody3D, whose transform matches the root's identity transform.
static func build(parent: Node3D, body: StaticBody3D, centre: Vector3) -> Node3D:
	var interior: Node3D = Node3D.new()
	interior.name = "GymInterior"
	parent.add_child(interior)
	_build_court(interior, centre)
	_build_supports(interior, body, centre)
	_build_goals(interior, body, centre)
	_build_single_basketball(interior, centre)
	_build_bleachers(interior, body, centre)
	_build_roof(interior, centre)
	_build_structure_and_lights(interior, centre)
	_build_scoreboard(interior, centre)
	return interior


## Court markings are thin flat strips just above the floor top (y = 0.01). The paint areas
## sit a millimetre lower than the lines so the white markings always read cleanly.
static func _build_court(parent: Node3D, c: Vector3) -> void:
	var court: Node3D = Node3D.new()
	court.name = "CourtMarkings"
	parent.add_child(court)
	var centre: Vector3 = Vector3(c.x, LINE_Y, c.z)
	# Painted keys first, a millimetre below the lines so no white marking is buried by paint.
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		_fill(court, "KeyPaint%s" % tag,
			Vector3(c.x + side * (COURT_HALF_X - KEY_DEPTH * 0.5), 0.016, c.z),
			Vector3(KEY_DEPTH, 0.006, KEY_WIDTH), PAINT_COLOUR)
	# Boundary: the two endlines run along Z, the two sidelines along X.
	_line(court, "BoundaryNorth",
		Vector3(c.x - COURT_HALF_X, LINE_Y, c.z - COURT_HALF_Z),
		Vector3(c.x + COURT_HALF_X, LINE_Y, c.z - COURT_HALF_Z))
	_line(court, "BoundarySouth",
		Vector3(c.x - COURT_HALF_X, LINE_Y, c.z + COURT_HALF_Z),
		Vector3(c.x + COURT_HALF_X, LINE_Y, c.z + COURT_HALF_Z))
	_line(court, "BoundaryWest",
		Vector3(c.x - COURT_HALF_X, LINE_Y, c.z - COURT_HALF_Z),
		Vector3(c.x - COURT_HALF_X, LINE_Y, c.z + COURT_HALF_Z))
	_line(court, "BoundaryEast",
		Vector3(c.x + COURT_HALF_X, LINE_Y, c.z - COURT_HALF_Z),
		Vector3(c.x + COURT_HALF_X, LINE_Y, c.z + COURT_HALF_Z))
	# Centre line and centre circle, both struck from the court centre.
	_line(court, "CentreLine",
		Vector3(c.x, LINE_Y, c.z - COURT_HALF_Z), Vector3(c.x, LINE_Y, c.z + COURT_HALF_Z))
	_arc(court, "CentreCircle", centre, CENTRE_CIRCLE_RADIUS, 0.0, TAU, 48)
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var key_x: float = c.x + side * KEY_LINE_X
		var end_x: float = c.x + side * COURT_HALF_X
		var key_half: float = KEY_WIDTH * 0.5
		_line(court, "KeyEdgeA_%s" % tag, Vector3(key_x, LINE_Y, c.z - key_half),
			Vector3(end_x, LINE_Y, c.z - key_half))
		_line(court, "KeyEdgeB_%s" % tag, Vector3(key_x, LINE_Y, c.z + key_half),
			Vector3(end_x, LINE_Y, c.z + key_half))
		_line(court, "FreeThrow_%s" % tag, Vector3(key_x, LINE_Y, c.z - key_half),
			Vector3(key_x, LINE_Y, c.z + key_half))
		# The free-throw semicircle bulges toward midcourt, away from its own basket.
		var midcourt: float = 0.0 if side < 0.0 else PI
		_arc(court, "FreeThrowArc_%s" % tag, Vector3(key_x, LINE_Y, c.z),
			FREE_THROW_RADIUS, midcourt - PI * 0.5, midcourt + PI * 0.5, 24)
		# Three-point line: two straight corner sections parallel to the sideline, joined by an
		# arc struck from the basket. The arc ends where it meets those straights -- at
		# BASKET_X - sqrt(r^2 - corner_z^2) -- so this is the real FIBA shape rather than a
		# guessed sweep.
		var chord_x: float = three_point_corner_dx()
		var corner_x: float = c.x + side * (BASKET_X - chord_x)
		for z_sign: float in [-1.0, 1.0]:
			_line(court, "ThreePointCorner%s_%s" % [
				"North" if z_sign < 0.0 else "South", tag],
				Vector3(corner_x, LINE_Y, c.z + z_sign * CORNER_Z),
				Vector3(end_x, LINE_Y, c.z + z_sign * CORNER_Z))
		# The arc's connection points sit `chord_x` toward midcourt of its own basket on both
		# ends, so the angle has to follow the side as well as the corner offset.
		var top: float = atan2(CORNER_Z, -side * chord_x)
		var from_angle: float = top if side > 0.0 else -top
		var to_angle: float = TAU - top if side > 0.0 else top
		_arc(court, "ThreePointArc_%s" % tag, Vector3(c.x + side * BASKET_X, LINE_Y, c.z),
			THREE_POINT_RADIUS, from_angle, to_angle, 48)


## Half-chord where the three-point arc meets its straight corner section.
static func three_point_corner_dx() -> float:
	return sqrt(THREE_POINT_RADIUS * THREE_POINT_RADIUS - CORNER_Z * CORNER_Z)


## The open court's roof is carried by grounded steel posts around the perimeter. Posts sit
## outside the court boundary and the south entrance lane (x = 11..15) stays clear.
static func _build_supports(parent: Node3D, body: StaticBody3D, c: Vector3) -> void:
	var supports: Node3D = Node3D.new()
	supports.name = "CourtSupports"
	parent.add_child(supports)
	var height: float = 4.85
	var post_positions: Array[Vector3] = []
	for x_offset: float in [-7.7, 7.7]:
		for z_offset: float in [-5.7, -2.0, 2.0, 5.7]:
			post_positions.append(Vector3(c.x + x_offset, 0.0, c.z + z_offset))
	# Two extra south posts straddle the entrance without standing in it.
	for x_offset: float in [-4.0, 4.0]:
		post_positions.append(Vector3(c.x + x_offset, 0.0, c.z + 5.7))
	for index: int in post_positions.size():
		var position: Vector3 = post_positions[index]
		_box(supports, "CourtPost%02d" % index,
			Vector3(position.x, height * 0.5, position.z),
			Vector3(0.30, height, 0.30), STEEL)
		GymnasiumInterior.add_box_collider(body, "GymCourtPost%02d" % index,
			Vector3(position.x, height * 0.5, position.z), Vector3(0.30, height, 0.30))
	# Header beams tie the posts together and give the roof a visible bearing line.
	for z_offset: float in [-5.7, 5.7]:
		_box(supports, "HeaderBeam%+.1f" % z_offset,
			Vector3(c.x, 4.55, c.z + z_offset), Vector3(15.7, 0.18, 0.22), DARK_WOOD)
	for x_offset: float in [-7.7, 7.7]:
		_box(supports, "SideBeam%+.1f" % x_offset,
			Vector3(c.x + x_offset, 4.55, c.z), Vector3(0.22, 0.18, 11.6), DARK_WOOD)
	# A lower beam over the south entrance carries the gym sign.
	_box(supports, "EntranceHeader", Vector3(c.x, 3.82, c.z + 5.72),
		Vector3(9.0, 0.16, 0.20), DARK_WOOD)


## A school-gym goal: backboard on its own braced support, rim, mounting plate and net.
static func _build_goals(parent: Node3D, body: StaticBody3D, c: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		var tag: String = "East" if side > 0.0 else "West"
		var goal: Node3D = Node3D.new()
		goal.name = "BasketballGoal%s" % tag
		parent.add_child(goal)
		# Both rings and boards hang off BASKET_X, so the two ends are built by one expression
		# with opposite signs rather than two hand-mirrored sets of coordinates.
		var rim_x: float = c.x + side * BASKET_X
		var board_x: float = c.x + side * BOARD_X
		var board_face_x: float = c.x + side * BOARD_FACE_X
		# Freestanding braced frame, outboard of the endline.
		for z_side: float in [-1.0, 1.0]:
			var pole_x: float = c.x + side * GOAL_POLE_X
			var pole_z: float = c.z + z_side * 0.85
			_box(goal, "GoalPost%s%s" % [tag, "A" if z_side < 0.0 else "B"],
				Vector3(pole_x, 1.85, pole_z), Vector3(0.20, 3.70, 0.20), STEEL)
			# The brace lands on the board's own back face, so its length follows the board
			# rather than a fixed offset from the goal post.
			_strut(goal, "GoalBrace%s%s" % [tag, "A" if z_side < 0.0 else "B"],
				Vector3(pole_x, 3.45, pole_z),
				Vector3(board_x + side * BOARD_THICKNESS * 0.5, 3.05, c.z), 0.10, STEEL)
			GymnasiumInterior.add_box_collider(body, "GymGoalPost%s%s" % [tag, "A" if z_side < 0.0 else "B"],
				Vector3(pole_x, 1.85, pole_z), Vector3(0.20, 3.70, 0.20))
		# The board's wide axis is world Z (across the court) and its thin axis is world X
		# (along the court), so it faces the midpoint from either end without a yaw. It is
		# placed from its court-facing plane, which is what the ring's 0.195 m offset is
		# measured to.
		_box(goal, "Backboard",
			Vector3(board_x, 3.25, c.z), Vector3(BOARD_THICKNESS, 1.05, 1.85), BOARD)
		_box(goal, "BackboardRimFrame", Vector3(board_face_x, 2.98, c.z),
			Vector3(0.07, 0.10, 0.62), ORANGE)
		for z_offset: float in [-0.62, 0.62]:
			_box(goal, "BackboardBrace%s" % ("A" if z_offset < 0.0 else "B"),
				Vector3(board_x + side * 0.16, 3.25, c.z + z_offset),
				Vector3(0.36, 0.10, 0.10), STEEL)
		# At this spacing the ring's rear tube sits inside the board's 0.10 m thickness, so the
		# connection is a mounting plate on the face instead of a long arm across a gap that
		# no longer exists. The plate keeps the ring visibly attached, not floating.
		_box(goal, "RimMount", Vector3(board_face_x - side * 0.02, 2.84, c.z),
			Vector3(0.05, 0.16, 0.09), STEEL)
		# A TorusMesh lies in the world X-Z plane with its axis along Y. Measured on this
		# build: `rings` is the CIRCUMFERENCE segment count and `ring_segments` is the tube
		# cross-section count. The earlier fix raised the wrong field, leaving a 12-gon.
		var rim: MeshInstance3D = _torus(goal, "Rim",
			Vector3(rim_x, 2.82, c.z), 0.215, 0.265, ORANGE, 8, 96)
		rim.rotation.y = 0.0
		# Net strands start just inside the opening so they hang below the ring rather than
		# cutting across its tube or the mounting plate.
		for index: int in 12:
			var angle: float = TAU * float(index) / 12.0
			var top: Vector3 = Vector3(
				rim_x + cos(angle) * 0.205, 2.79, c.z + sin(angle) * 0.205)
			var bottom: Vector3 = Vector3(
				rim_x + cos(angle) * 0.125, 2.55, c.z + sin(angle) * 0.125)
			_strut(goal, "NetStrand%02d" % index, top, bottom, 0.016, BOARD)
		_torus(goal, "NetBottom", Vector3(rim_x, 2.55, c.z), 0.115, 0.140, BOARD, 6, 48)


## One traditional basketball resting on the court sideline, where the old rack stood.
## No collision is needed: it is a decorative static object and should never block play.
static func _build_single_basketball(parent: Node3D, c: Vector3) -> void:
	var ball: Node3D = Node3D.new()
	ball.name = "Basketball"
	# Court centre is (c.x, 0.0, c.z); the ball rests on the floor top at y = 0.01 with a
	# 0.18 m radius, so its centre sits at y = 0.19. Keep the existing ball mesh/material.
	# Keep the ball near the centre circle but off its painted ring and off the centre line.
	# Relative to the court centre this is about 2.0 m east and 0.6 m north of centre, a clear
	# wooden-floor patch rather than a line or key boundary.
	ball.position = Vector3(c.x + 2.0, 0.19, c.z + 0.6)
	parent.add_child(ball)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.name = "BasketballBody"
	var mesh: SphereMesh = SphereMesh.new()
	mesh.radius = 0.18
	mesh.height = 0.36
	mesh.radial_segments = 24
	mesh.rings = 12
	body.mesh = mesh
	body.material_override = _basketball_material()
	ball.add_child(body)


static func _basketball_material() -> StandardMaterial3D:
	# A UV-mapped procedural texture gives a continuous curved basketball seam pattern
	# without relying on low-poly torus segments or simple perpendicular rings.
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_texture = _basketball_texture()
	material.albedo_color = Color.WHITE
	material.roughness = 0.82
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


static func _basketball_texture() -> Texture2D:
	var size: int = 256
	var image: Image = Image.create(size, size, false, Image.FORMAT_RGB8)
	var orange: Color = Color(0.82, 0.42, 0.12)
	var dark_orange: Color = Color(0.76, 0.36, 0.10)
	var seam: Color = Color(0.08, 0.05, 0.03)
	image.fill(orange)
	for y: int in size:
		for x: int in size:
			var u: float = float(x) / float(size - 1)
			var v: float = float(y) / float(size - 1)
			# Gentle orange variation keeps the leather from reading as flat plastic.
			var tone: float = 0.94 + 0.08 * sin(u * 11.0 + v * 7.0)
			var base: Color = orange.lerp(dark_orange, (1.0 - tone) * 0.45)
			image.set_pixel(x, y, base)
	# Curved left and right C-seams plus the equator: together they form the familiar
	# eight-panel basketball layout rather than three simple perpendicular rings.
	for index: int in size:
		var u: float = float(index) / float(size - 1)
		_draw_seam(image, u, 0.5, seam, 2)
		var x_left: float = 0.5 - 0.44 * sin(PI * u)
		var x_right: float = 0.5 + 0.44 * sin(PI * u)
		_draw_seam(image, x_left, u, seam, 2)
		_draw_seam(image, x_right, u, seam, 2)
	var texture: ImageTexture = ImageTexture.create_from_image(image)
	return texture


static func _draw_seam(image: Image, u: float, v: float, colour: Color, radius: int) -> void:
	var size: int = image.get_width()
	var x: int = int(round(u * float(size - 1)))
	var y: int = int(round(v * float(size - 1)))
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			if dx * dx + dy * dy > radius * radius:
				continue
			var px: int = clampi(x + dx, 0, size - 1)
			var py: int = clampi(y + dy, 0, size - 1)
			image.set_pixel(px, py, colour)


## Straight stepped bleachers on the two opposite sidelines. Each run is three parallel
## tiers, rising away from the court; the south run is split around the entrance lane.
static func _build_bleachers(parent: Node3D, body: StaticBody3D, c: Vector3) -> void:
	var stands: Node3D = Node3D.new()
	stands.name = "Bleachers"
	parent.add_child(stands)
	var depth: float = 0.50
	var run_specs: Array[Dictionary] = [
		{"tag": "North", "side": -1.0, "x": c.x, "length": 12.0},
		{"tag": "SouthWest", "side": 1.0, "x": c.x - 4.8, "length": 4.6},
		{"tag": "SouthEast", "side": 1.0, "x": c.x + 4.8, "length": 4.6},
	]
	for spec: Dictionary in run_specs:
		var tag: String = str(spec["tag"])
		var side: float = float(spec["side"])
		var x: float = float(spec["x"])
		var length: float = float(spec["length"])
		for tier: int in 3:
			var z: float = c.z + side * (4.35 + float(tier) * depth)
			var height: float = 0.40 + float(tier) * 0.35
			_box(stands, "%sRiser%02d" % [tag, tier],
				Vector3(x, height * 0.5, z), Vector3(length, height, depth),
				PAINT_COLOUR if tier % 2 == 0 else WOOD)
			_box(stands, "%sSeat%02d" % [tag, tier],
				Vector3(x, height + 0.03, z), Vector3(length, 0.06, depth), WOOD)
			GymnasiumInterior.add_box_collider(
				body, "GymBleacher%sTier%d" % [tag, tier],
				Vector3(x, height * 0.5, z), Vector3(length, height, depth)
			)


## Barrel-arch height at a given Z offset from the court centre. The ridge runs along X.
static func _roof_y(z_offset: float) -> float:
	var t: float = clampf(z_offset / ROOF_HALF_SPAN, -1.0, 1.0)
	return ROOF_EAVE_Y + ROOF_RISE * cos(t * PI * 0.5)


## One continuous curved metal canopy with ribbed purlins and curved cross ribs.
static func _build_roof(parent: Node3D, c: Vector3) -> void:
	var roof: Node3D = Node3D.new()
	roof.name = "ArchedRoof"
	parent.add_child(roof)
	var steps_x: int = 16
	var steps_z: int = 28
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Shared, indexed vertices let generate_normals() average across neighbouring faces.
	# Adding three independent vertices per triangle made every facet shade flat, which is
	# what produced the visible grid on an otherwise continuous curved sheet.
	for ix: int in steps_x + 1:
		var x: float = -ROOF_HALF_LENGTH + 2.0 * ROOF_HALF_LENGTH * float(ix) / float(steps_x)
		for iz: int in steps_z + 1:
			var z: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(iz) / float(steps_z)
			tool.add_vertex(Vector3(c.x + x, _roof_y(z), c.z + z))
	for ix: int in steps_x:
		for iz: int in steps_z:
			var a: int = ix * (steps_z + 1) + iz
			var b: int = (ix + 1) * (steps_z + 1) + iz
			tool.add_index(a)
			tool.add_index(b + 1)
			tool.add_index(b)
			tool.add_index(a)
			tool.add_index(a + 1)
			tool.add_index(b + 1)
	tool.generate_normals()
	var surface: MeshInstance3D = MeshInstance3D.new()
	surface.name = "ArchedRoofSurface"
	surface.mesh = tool.commit()
	surface.material_override = _sheet_material()
	roof.add_child(surface)
	# Longitudinal purlins follow the arch height; cross ribs repeat along the court length.
	for z_offset: float in [-5.4, -3.2, -1.0, 1.0, 3.2, 5.4]:
		_box(roof, "RoofPurlin%+.1f" % z_offset,
			Vector3(c.x, _roof_y(z_offset) + 0.02, c.z + z_offset),
			Vector3(ROOF_HALF_LENGTH * 2.0, 0.035, 0.045), ROOF_RIB)
	for x_offset: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		for index: int in 16:
			var z0: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index) / 16.0
			var z1: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index + 1) / 16.0
			_strut(roof, "RoofRib%+.1f_%02d" % [x_offset, index],
				Vector3(c.x + x_offset, _roof_y(z0) + 0.02, c.z + z0),
				Vector3(c.x + x_offset, _roof_y(z1) + 0.02, c.z + z1), 0.028, ROOF_RIB)
	for side: float in [-1.0, 1.0]:
		_box(roof, "EaveFascia%s" % ("South" if side > 0.0 else "North"),
			Vector3(c.x, ROOF_EAVE_Y, c.z + side * ROOF_HALF_SPAN),
			Vector3(ROOF_HALF_LENGTH * 2.0, 0.10, 0.09), ROOF_RIB)
	# Curved end fascia traces the barrel profile, so the arch reads from exterior end views.
	for x_side: float in [-1.0, 1.0]:
		for index: int in 28:
			var z0: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index) / 28.0
			var z1: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index + 1) / 28.0
			_strut(roof, "EndFascia%s_%02d" % ["East" if x_side > 0.0 else "West", index],
				Vector3(c.x + x_side * ROOF_HALF_LENGTH, _roof_y(z0), c.z + z0),
				Vector3(c.x + x_side * ROOF_HALF_LENGTH, _roof_y(z1), c.z + z1), 0.07, ROOF_RIB)


## Curved steel trusses follow the same arch, with diagonal web members between their upper
## and lower chords. Fixtures hang from the roof instead of floating at a fixed height.
static func _build_structure_and_lights(parent: Node3D, c: Vector3) -> void:
	var structure: Node3D = Node3D.new()
	structure.name = "RoofStructure"
	parent.add_child(structure)
	for x_offset: float in [-6.0, -3.0, 0.0, 3.0, 6.0]:
		_box(structure, "TrussLower%+.1f" % x_offset,
			Vector3(c.x + x_offset, 4.55, c.z),
			Vector3(0.10, 0.10, ROOF_HALF_SPAN * 2.0 - 0.8), STEEL)
		for index: int in 16:
			var z0: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index) / 16.0
			var z1: float = -ROOF_HALF_SPAN + 2.0 * ROOF_HALF_SPAN * float(index + 1) / 16.0
			_strut(structure, "TrussUpper%+.1f_%02d" % [x_offset, index],
				Vector3(c.x + x_offset, _roof_y(z0) - 0.12, c.z + z0),
				Vector3(c.x + x_offset, _roof_y(z1) - 0.12, c.z + z1), 0.06, STEEL)
			if index % 2 == 0:
				_strut(structure, "TrussWeb%+.1f_%02d" % [x_offset, index],
					Vector3(c.x + x_offset, 4.58, c.z + z0),
					Vector3(c.x + x_offset, _roof_y(z1) - 0.16, c.z + z1), 0.045, STEEL)
	for x_offset: float in [-5.2, 0.0, 5.2]:
		for z_offset: float in [-2.6, 2.6]:
			var roof_y: float = _roof_y(z_offset)
			var fixture_y: float = roof_y - 0.34
			_strut(structure, "LightHanger%+.1f_%+.1f" % [x_offset, z_offset],
				Vector3(c.x + x_offset, roof_y - 0.06, c.z + z_offset),
				Vector3(c.x + x_offset, fixture_y + 0.05, c.z + z_offset), 0.02, STEEL)
			var fixture: MeshInstance3D = _box(structure, "CourtLight%+.1f_%+.1f" % [x_offset, z_offset],
				Vector3(c.x + x_offset, fixture_y, c.z + z_offset), Vector3(1.30, 0.10, 0.30), STEEL)
			fixture.material_override = WorldBuildingKit.flat_material(LAMP)


static func _sheet_material() -> StandardMaterial3D:
	# Duplicated: flat_material is shared across builders, and the cull change is this
	# sheet's own variant.
	var material: StandardMaterial3D = WorldBuildingKit.flat_material(ROOF_SHEET).duplicate() as StandardMaterial3D
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


## A small scoreboard on the north wall above the bleachers.
static func _build_scoreboard(parent: Node3D, c: Vector3) -> void:
	var board: MeshInstance3D = _box(parent, "GymScoreboard",
		Vector3(c.x, 3.95, c.z - 5.68), Vector3(2.60, 0.85, 0.10), DARK_WOOD)
	board.name = "GymScoreboard"
	var face: MeshInstance3D = _box(parent, "GymScoreboardFace",
		Vector3(c.x, 3.95, c.z - 5.58), Vector3(2.40, 0.68, 0.06), BOARD)
	face.name = "GymScoreboardFace"
	var label: Label3D = Label3D.new()
	label.name = "GymScoreboardLabel"
	label.text = "00 : 00"
	label.font_size = 30
	label.pixel_size = 0.0026
	label.modulate = ORANGE
	label.position = Vector3(c.x, 3.95, c.z - 5.52)
	parent.add_child(label)


static func add_box_collider(
	body: StaticBody3D, name: String, centre: Vector3, size: Vector3, yaw: float = 0.0
) -> void:
	if body == null:
		return
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = name
	collider.shape = box
	collider.position = centre
	collider.rotation.y = yaw
	body.add_child(collider)


static func _line(
	parent: Node3D, name: String, a: Vector3, b: Vector3
) -> MeshInstance3D:
	var delta: Vector3 = b - a
	var mesh: MeshInstance3D = _box(parent, name, (a + b) * 0.5,
		Vector3(delta.length(), 0.008, LINE_WIDTH), LINE_COLOUR)
	mesh.rotation.y = atan2(-delta.z, delta.x)
	return mesh


## One circular marking, struck from `centre`, split into `steps` straight strips.
static func _arc(
	parent: Node3D, name: String, centre: Vector3, radius: float,
	from_angle: float, to_angle: float, steps: int
) -> void:
	for index: int in steps:
		var a0: float = lerpf(from_angle, to_angle, float(index) / float(steps))
		var a1: float = lerpf(from_angle, to_angle, float(index + 1) / float(steps))
		_line(parent, "%s_%02d" % [name, index],
			Vector3(centre.x + cos(a0) * radius, LINE_Y, centre.z + sin(a0) * radius),
			Vector3(centre.x + cos(a1) * radius, LINE_Y, centre.z + sin(a1) * radius))


static func _fill(
	parent: Node3D, name: String, centre: Vector3, size: Vector3, colour: Color
) -> void:
	_box(parent, name, centre, size, colour)


static func _strut(
	parent: Node3D, name: String, a: Vector3, b: Vector3, thickness: float, colour: Color
) -> void:
	var delta: Vector3 = b - a
	var strut: MeshInstance3D = _box(parent, name, (a + b) * 0.5,
		Vector3(delta.length(), thickness, thickness), colour)
	strut.rotation.y = atan2(-delta.z, delta.x)
	if absf(delta.y) > 0.001:
		strut.rotation.z = atan2(delta.y, Vector2(delta.x, delta.z).length())


static func _torus(
	parent: Node3D, name: String, centre: Vector3,
	inner_radius: float, outer_radius: float, colour: Color,
	radial_segments: int, rings: int
) -> MeshInstance3D:
	var mesh: TorusMesh = TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.ring_segments = radial_segments
	mesh.rings = rings
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = centre
	parent.add_child(instance)
	return instance


static func _box(
	parent: Node3D, name: String, centre: Vector3, size: Vector3, colour: Color
) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = name
	instance.mesh = mesh
	instance.material_override = WorldBuildingKit.flat_material(colour)
	instance.position = centre
	parent.add_child(instance)
	return instance
