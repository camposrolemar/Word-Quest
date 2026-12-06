class_name RoadBlockFallenTree
extends RefCounted
## Builds the Road's fallen tree: one windthrown trunk lying across the asphalt.
##
## The shape is defined the way a real windthrow reads, not the way a prop is usually faked:
##
##   * the trunk is tapered, bowed and lobed rather than lathed, it sinks a hand's width into the
##     road so the contact is a flat sole rather than a tangent line, and its bark is geometry --
##     ridges, knots, a long split -- instead of rods laid on top of a tube;
##   * the west end carries the torn-out root mass -- one dark, torn crown of soil that the trunk
##     runs into, with roots laid out around it and broken stubs at its lower rim -- the way a tree
##     that came down in a storm actually ends;
##   * the east end is snapped, not sawn: an irregular rim, a recessed face of lighter inner wood
##     and a few splinters;
##   * five limbs leave the trunk low, under its flank, and drift down and out; one lies on the
##     road, the others end broken a hand's width above it, with twigs and small leaf clusters;
##     nothing points at the sky like a standing tree;
##   * contact shadows, leaves, bark chips and twigs sit under and around it.
##
## Geometry is procedural low-poly with per-vertex colours and one matte material, which is what
## the rest of the village's nature props use and what GL Compatibility needs. `build()` returns
## every collision shape it made, so the world's progression gate can disable them together.
##
## Collision is deliberately coarser than the art: the trunk is one cylinder, the root plate is
## one box, and only the three thick limbs collide, each over its proximal section only. Thin
## decorative branches, twigs, foliage and debris never collide, so a learner cannot snag on them.

## Radial segments around the trunk. Low enough to read as faceted low-poly, high enough that the
## cross-section lobes and the flattened sole are visible.
const TRUNK_SEGMENTS: int = 16
## Stations along the trunk. Twenty over 9.4 m is a ring every 0.47 m.
const TRUNK_RINGS: int = 20
## How far the trunk's sole sinks below the road plane. The trunk is heavy and settled, not
## balanced on a tangent, and the sink is what gives it a contact patch instead of a line.
const SOLE_DROP: float = 0.04
## How far above the bottom of the round cross-section the flat sole is cut, in metres. This is
## what turns the trunk's ground contact from a tangent line into a patch about a metre wide.
const SOLE_CUT: float = 0.12
## Radius as a fraction of the trunk radius at the root and at the snapped end. A real trunk
## tapers noticeably over nine metres.
const ROOT_TAPER: float = 0.92
const TIP_TAPER: float = 0.64
## The trunk's axis bows away from a straight line: sideways by this much at mid-span, and it
## sags by `AXIS_SAG`. Kept deliberately small: the cylinder collider is centred on `line_z`
## with radius `radius`, so a bow larger than a few centimetres makes the bark poke through
## the learner's capsule even though the physics is stopping them at the collider face.
const AXIS_BOW: float = 0.02
const AXIS_SAG: float = 0.04
## Side geometry of the root plate: radius at its rim and its thickness along the trunk.
const ROOT_PLATE_RADIUS: float = 1.24
const ROOT_PLATE_THICKNESS: float = 0.28
## Bark, inner wood, exposed root and leaf colours. All of them go through the same matte
## material as vertex colours, so one material covers the whole tree.
const BARK_SHADES: Array[Color] = [
	Color(0.395, 0.260, 0.155),
	Color(0.470, 0.320, 0.195),
	Color(0.545, 0.375, 0.225),
	Color(0.605, 0.430, 0.260),
	Color(0.450, 0.295, 0.175),
]
const BARK_GROOVE: Color = Color(0.300, 0.190, 0.110)
const INNER_WOOD: Array[Color] = [
	Color(0.760, 0.590, 0.360),
	Color(0.690, 0.520, 0.305),
	Color(0.815, 0.655, 0.420),
	Color(0.615, 0.450, 0.255),
]
const ROOT_COLOUR: Color = Color(0.400, 0.265, 0.155)
const ROOT_TIP: Color = Color(0.470, 0.330, 0.200)
const LEAF_SHADES: Array[Color] = [
	Color(0.260, 0.520, 0.180),
	Color(0.340, 0.620, 0.220),
	Color(0.420, 0.690, 0.270),
	Color(0.300, 0.560, 0.200),
]
const LITTER_SHADES: Array[Color] = [
	Color(0.215, 0.410, 0.135),
	Color(0.320, 0.500, 0.180),
	Color(0.430, 0.560, 0.225),
	Color(0.470, 0.380, 0.190),
	Color(0.360, 0.290, 0.150),
]
## Contact-shadow tint. Dark and slightly warm, so it reads as shade on warm asphalt rather than
## as a hole cut in the road.
const SHADOW_TINT: Color = Color(0.085, 0.070, 0.055)


## Builds the whole obstacle under `root`, parents its collision shapes to `body`, and returns the
## shapes in creation order so the caller can gate them on progression.
static func build(
	root: Node3D,
	body: StaticBody3D,
	line_z: float,
	length: float,
	radius: float,
	rng: RandomNumberGenerator
) -> Array[CollisionShape3D]:
	var shapes: Array[CollisionShape3D] = []
	if root == null or body == null:
		return shapes
	var matte: StandardMaterial3D = _matte_material()
	var half: float = length * 0.5
	var trunk_x0: float = -half + 0.04
	var trunk_x1: float = half - 0.04
	# The axis height is whatever puts the flattened sole `SOLE_DROP` under the road: the sole is
	# cut `SOLE_CUT` above the bottom of the full circle, so the axis has to sit that much lower
	# than the bare radius would imply. Get this wrong and the trunk hovers.
	var root_axis_y: float = radius * ROOT_TAPER - SOLE_CUT - SOLE_DROP
	var tip_axis_y: float = radius * TIP_TAPER - SOLE_CUT - SOLE_DROP
	# Built after the limbs, so the contact shade can pool under the lengths that lie on the road.
	var rest_points: Array[Vector3] = []
	_build_trunk(root, line_z, trunk_x0, trunk_x1, root_axis_y, tip_axis_y, radius, rng, matte)
	_build_root_plate(root, line_z, trunk_x0, root_axis_y, radius, rng, matte)
	_build_roots(root, line_z, trunk_x0, root_axis_y, rng, matte)
	_build_broken_end(root, line_z, trunk_x1, tip_axis_y, radius, rng, matte)
	_build_branches(root, body, line_z, trunk_x0, trunk_x1, root_axis_y, tip_axis_y, radius, rng, matte, shapes, rest_points)
	_build_shadows(root, line_z, trunk_x0, trunk_x1, radius, rest_points)
	_build_debris(root, line_z, root_axis_y, rng, matte)

	shapes.append_array(_build_trunk_collider(body, line_z, length, radius))
	shapes.append_array(_build_root_plate_collider(body, line_z, trunk_x0, root_axis_y))
	return shapes


# --- trunk -------------------------------------------------------------------

## One tapered, lobed, bowed trunk with geometry bark: ridges, two knots and a long split.
static func _build_trunk(
	root: Node3D,
	line_z: float,
	x0: float,
	x1: float,
	root_axis_y: float,
	tip_axis_y: float,
	radius: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D
) -> void:
	var tool: SurfaceTool = _begin()
	var rings: Array[PackedVector3Array] = []
	var axis_points: Array[Vector3] = []
	var colours: Array[PackedColorArray] = []
	var phase: float = rng.randf_range(0.0, TAU)
	for ring: int in range(TRUNK_RINGS + 1):
		var t: float = float(ring) / float(TRUNK_RINGS)
		var axis: Vector3 = Vector3(
			lerpf(x0, x1, t),
			lerpf(root_axis_y, tip_axis_y, t) - AXIS_SAG * sin(PI * t)
				+ 0.012 * sin(TAU * t * 1.2 + 0.4),
			line_z + AXIS_BOW * sin(PI * t) + 0.006 * sin(2.0 * PI * t + 0.7)
		)
		axis_points.append(axis)
		# Long-wave swelling only. A fallen trunk tapers and swells gently where the limbs
		# pulled at it; stacking several short waves turned the silhouette into a string of
		# bulges and, worse, pushed the bark outside the collider. Two slow waves plus a
		# root buttress keep the log natural without breaking the gameplay footprint.
		var swell: float = (
			1.0
			+ 0.042 * sin(t * 3.2 + 1.05)
			+ 0.018 * sin(t * 2.1 - 0.4)
			+ 0.030 * exp(-t * 5.5)
		)
		var base_radius: float = radius * lerpf(ROOT_TAPER, TIP_TAPER, t) * swell
		# The sole is a flat plane just under the road, whatever the ring's radius is. Without it
		# the trunk touches the asphalt along one line and reads as a pipe balanced on the ground.
		var sole: float = -base_radius + SOLE_CUT
		var points: PackedVector3Array = PackedVector3Array()
		var vertex_colours: PackedColorArray = PackedColorArray()
		for segment: int in TRUNK_SEGMENTS:
			var angle: float = TAU * float(segment) / float(TRUNK_SEGMENTS)
			# A pear-shaped section: the three-lobe term is the strong one, so the cross-section is
			# wide on one flank and pinched on the other all the way along, instead of staying a
			# machined circle.
			var lobes: float = (
				1.0
				+ 0.028 * sin(3.0 * angle + 1.1 + 1.4 * t + phase)
				+ 0.012 * sin(5.0 * angle - 2.0 * t)
			)
			# Bark plates: a shallow ridge every fifth of the circumference and a finer set
			# between them. They stay well under a centimetre so the low-poly facets read as
			# bark without turning the log into a fluted column or exceeding the collider.
			var ridge: float = maxf(0.0, sin(5.0 * angle + 7.0 * t + phase))
			lobes += 0.018 * ridge * ridge * ridge
			var plate: float = maxf(0.0, sin(9.0 * angle - 3.0 * t + 1.9 + phase * 0.4))
			lobes += 0.007 * plate * plate
			# Two knots: a local swelling on one side, with the bark around it pushed out.
			for knot: Dictionary in KNOTS:
				var d_t: float = absf(t - float(knot["t"]))
				if d_t < 0.09:
					var d_a: float = absf(_angle_delta(angle, float(knot["angle"])))
					if d_a < 0.62:
						var falloff: float = (1.0 - d_t / 0.09) * (1.0 - d_a / 0.62)
						lobes += float(knot["height"]) * falloff * falloff / maxf(base_radius, 0.01)
			# One long split along the top where the trunk cracked as it came down. Its ends
			# and sides fade out instead of stopping on a ring/segment boundary, which is what
			# made the crease read as a pasted rectangle.
			var top_distance: float = absf(_angle_delta(angle, 1.35))
			var split_fade: float = (
				(1.0 - smoothstep(0.18, 0.34, top_distance))
				* smoothstep(0.14, 0.24, t)
				* (1.0 - smoothstep(0.66, 0.80, t))
			)
			# A shallow crease, not a slot: a deep one shows its near-black interior from a low
			# camera and reads as a hole through the trunk.
			lobes -= (0.006 / maxf(base_radius, 0.01)) * split_fade
			var r: float = maxf(base_radius * lobes, 0.12)
			var y_local: float = cos(angle) * r
			var z_local: float = sin(angle) * r
			y_local = maxf(y_local, sole)
			points.append(axis + Vector3(0.0, y_local, z_local))
			# Bark tone drifts slowly around the trunk and along it. One low-frequency wave
			# gives natural variation without the alternating rectangles an index-based wave
			# produced once every quad was flat shaded.
			var tone: float = 0.5 + 0.5 * sin(angle + t * 2.2 + phase)
			var shade: Color = BARK_SHADES[1].lerp(BARK_SHADES[3], tone * 0.55)
			# Continuous dry crown / damp flank gradient rather than hard value steps.
			var crown: float = smoothstep(base_radius * 0.12, base_radius * 0.55, y_local)
			var flank: float = 1.0 - smoothstep(-base_radius * 0.55, -base_radius * 0.12, y_local)
			shade = shade.lerp(BARK_SHADES[3], 0.10 * crown)
			shade = shade.lerp(BARK_GROOVE, 0.14 * flank)
			# Fissures run *along* the log, and their shading fades with them instead of ending
			# abruptly at a facet edge.
			var fissure: float = 0.5 + 0.5 * sin(angle * 4.0 + 0.7 + t * 2.0)
			shade = shade.lerp(BARK_GROOVE, 0.12 * fissure)
			shade = shade.lerp(BARK_GROOVE, 0.16 * split_fade)
			shade = shade.lerp(BARK_GROOVE, 0.18 * (1.0 - smoothstep(0.04, 0.32, ridge)))
			vertex_colours.append(shade)
		rings.append(points)
		colours.append(vertex_colours)
	for ring: int in TRUNK_RINGS:
		for segment: int in TRUNK_SEGMENTS:
			var next: int = (segment + 1) % TRUNK_SEGMENTS
			var a: Vector3 = rings[ring][segment]
			var b: Vector3 = rings[ring][next]
			var c: Vector3 = rings[ring + 1][segment]
			var d: Vector3 = rings[ring + 1][next]
			var axis_mid: Vector3 = (axis_points[ring] + axis_points[ring + 1]) * 0.5
			# One flat tone per quad. Interpolating between neighbouring ring and segment tones
			# smooths the bark into a single soft gradient, and a nine-metre log shaded that way
			# reads as a painted plank rather than a faceted low-poly trunk.
			var shade: Color = colours[ring][segment]
			_add_face(tool, a, b, c, axis_mid, shade, shade, shade)
			_add_face(tool, b, d, c, axis_mid, shade, shade, shade)
	# The root end is swallowed by the root plate; the snapped end is closed by its own mesh.
	var trunk: MeshInstance3D = MeshInstance3D.new()
	trunk.name = "FallenTreeTrunk"
	trunk.mesh = _commit(tool)
	trunk.material_override = material
	root.add_child(trunk)


## A subtle per-face tint jitter, so the bark does not band into visible stripes.
## Where the trunk carries a knot, as (station, angle, extra radius).
## Knots spread over several rings and segments, so each reads as a dome in the bark rather than as
## one displaced vertex, which is a hexagonal bump stuck on the side of the trunk.
const KNOTS: Array[Dictionary] = [
	{"t": 0.26, "angle": 1.9, "height": 0.016},
	{"t": 0.63, "angle": 4.4, "height": 0.014},
]
const BARK_GROOVES: Array[Color] = [
	Color(0.300, 0.190, 0.110),
	Color(0.340, 0.220, 0.130),
	Color(0.270, 0.170, 0.100),
	Color(0.320, 0.210, 0.120),
]


# --- root plate and roots ----------------------------------------------------

## The torn-out root mass at the west end: a dark crown of soil, clods fused into its lower rim,
## broken root stubs, and the bark collar that joins it to the trunk.
static func _build_root_plate(
	root: Node3D,
	line_z: float,
	trunk_x0: float,
	axis_y: float,
	radius: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D
) -> void:
	var tool: SurfaceTool = _begin()
	var centre: Vector3 = Vector3(trunk_x0 - 0.02, axis_y * 0.86, line_z)
	var back: float = trunk_x0 + 0.04
	# The torn-out root mass is one compact crown of soil that the trunk runs into, with clods around
	# its lower rim. A single turned dome reads as a boulder or a shield; a scatter of separate clods
	# reads as stacked blocks. One wide, low crown with a few lumps fused into it reads as the base
	# of a tree that was pulled out of the ground.
	var ball: float = ROOT_PLATE_RADIUS * 0.78
	# A dark backing disc seals the open west ring of the trunk behind the clods, so no gap can show
	# between the crown and the bark.
	var backing_rim: int = 12
	var backing: Array[Vector3] = []
	for side: int in backing_rim:
		var angle: float = TAU * float(side) / float(backing_rim)
		backing.append(Vector3(
			trunk_x0 + 0.12 + cos(angle) * 0.04,
			axis_y + cos(angle) * radius * 1.0,
			line_z + sin(angle) * radius * 1.0
		))
	var backing_tip: Vector3 = Vector3(trunk_x0 + 0.14, axis_y, line_z)
	for side: int in backing_rim:
		var next: int = (side + 1) % backing_rim
		var shade: Color = ROOT_COLOUR.darkened(0.38)
		_add_face_outward(tool, backing[side], backing[next], backing_tip, Vector3.RIGHT,
			shade, shade, shade.darkened(0.06))
	# The crown, plus three lumps fused into its lower rim so the silhouette is torn rather than egg
	# shaped. Soil is darker than the bark: an earth-toned mass mixed as light as the log reads as
	# another wooden prop lying at the end of it.
	var clods: Array[Dictionary] = [
		{"offset": Vector3(0.00, 0.00, 0.00), "size": Vector3(0.40, 0.48, 0.88), "tone": 0},
		{"offset": Vector3(-0.10, -0.26, 0.32), "size": Vector3(0.30, 0.20, 0.26), "tone": 1},
		{"offset": Vector3(0.02, -0.24, -0.36), "size": Vector3(0.26, 0.18, 0.24), "tone": 1},
		{"offset": Vector3(-0.06, 0.20, 0.26), "size": Vector3(0.22, 0.16, 0.22), "tone": 2},
		{"offset": Vector3(-0.04, -0.12, -0.08), "size": Vector3(0.34, 0.24, 0.40), "tone": 1},
	]
	for clod: Dictionary in clods:
		var offset: Vector3 = clod["offset"] as Vector3
		var size: Vector3 = clod["size"] as Vector3
		var tone: float = float(clod["tone"])
		# Earth, clearly darker than the bark. A mass mixed as light as the log reads as another
		# wooden prop lying at the end of it rather than as the soil the roots came out of.
		var soil: Color = ROOT_COLOUR.darkened(0.28 + 0.04 * tone)
		soil = soil.darkened(0.06 * clampf(-offset.y, 0.0, 1.0))
		# Nine sides and four rings: the leaf blobs' seven-by-three lathe is chunky enough that a
		# metre-wide clod turns into a cube with rounded corners.
		_add_blob(tool, centre + offset * ball, size * ball, soil, 9, 4)
	# Broken root tips levered out of the crown's lower half, growing outward and downward: what is
	# left when the rest of the root tore away.
	for torn: int in 3:
		var angle: float = 2.45 + float(torn) * 0.72
		var root_in: Vector3 = centre + Vector3(
			-0.04, cos(angle) * ball * 0.40, sin(angle) * ball * 0.50
		)
		var root_out: Vector3 = root_in + Vector3(
			-rng.randf_range(0.16, 0.26),
			-rng.randf_range(0.10, 0.16),
			sin(angle) * rng.randf_range(0.08, 0.15)
		)
		_add_tube(
			tool,
			PackedVector3Array([root_in, root_in.lerp(root_out, 0.5), root_out]),
			PackedFloat32Array([0.140, 0.095, 0.045]),
			6, ROOT_COLOUR.darkened(0.10), ROOT_TIP, torn, false, true
		)
	# Bark collar where the trunk leaves the plate: the trunk swells into the root mass so the two
	# read as one prop. Centred on the trunk's axis, not the plate's.
	var collar_sides: int = 14
	var collar_y: float = axis_y
	var collar_near: Array[Vector3] = []
	var collar_far: Array[Vector3] = []
	for side: int in collar_sides:
		var angle: float = TAU * float(side) / float(collar_sides)
		var wide: float = radius * (1.04 + 0.05 * sin(angle * 3.0 + 1.2))
		var narrow: float = radius * 0.94
		collar_near.append(Vector3(back + 0.01, collar_y + cos(angle) * wide, centre.z + sin(angle) * wide))
		collar_far.append(Vector3(back + 0.34, collar_y + 0.02 + cos(angle) * narrow, centre.z + sin(angle) * narrow))
	for side: int in collar_sides:
		var next: int = (side + 1) % collar_sides
		var shade: Color = BARK_SHADES[(side + 2) % BARK_SHADES.size()]
		var shade_next: Color = BARK_SHADES[(next + 2) % BARK_SHADES.size()]
		_add_face(tool, collar_near[side], collar_near[next], collar_far[next], centre,
			shade, shade_next, shade_next.darkened(0.12))
		_add_face(tool, collar_near[side], collar_far[next], collar_far[side], centre,
			shade, shade_next.darkened(0.12), shade.darkened(0.08))
	var plate: MeshInstance3D = MeshInstance3D.new()
	plate.name = "FallenTreeRootPlate"
	plate.mesh = _commit(tool)
	plate.material_override = material
	root.add_child(plate)



## Roots leaving the torn crown and lying on the ground, the way a shallow-rooted tree tears up:
## a short, uneven fan of thick roots, most of them half buried, plus the torn stubs on the plate.
static func _build_roots(
	root: Node3D,
	line_z: float,
	trunk_x0: float,
	axis_y: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D
) -> void:
	var tool: SurfaceTool = _begin()
	# Six unevenly spaced roots: a few thick structural ones and three shorter ones between
	# them. Even angular spacing made a symmetric spider; varied reach and angle read as a root
	# system that tore apart in the soil. They leave the crown low, drop onto the ground within
	# the first fifth and then creep along it, mostly buried.
	var specs: Array[Dictionary] = [
		{"angle": 1.85, "reach": 0.86, "width": 0.26},
		{"angle": 2.35, "reach": 1.12, "width": 0.30},
		{"angle": 2.80, "reach": 0.72, "width": 0.22},
		{"angle": 3.25, "reach": 1.04, "width": 0.27},
		{"angle": 3.85, "reach": 0.66, "width": 0.20},
		{"angle": 4.45, "reach": 0.90, "width": 0.24},
	]
	var index: int = 0
	for spec: Dictionary in specs:
		var angle: float = float(spec["angle"])
		var reach: float = float(spec["reach"])
		var width: float = float(spec["width"])
		# Start inside the lower half of the crown so each root visibly grows out of it rather
		# than being a stick laid beside it.
		var start: Vector3 = Vector3(
			trunk_x0 - 0.10,
			axis_y * 0.62 + cos(angle) * ROOT_PLATE_RADIUS * 0.32,
			line_z + sin(angle) * ROOT_PLATE_RADIUS * 0.46
		)
		var outward: Vector3 = Vector3(-0.92, 0.0, sin(angle) * 0.38).normalized()
		# A little sideways drift keeps the roots from reading as a fan of straight rays.
		var lateral: Vector3 = Vector3(0.0, 0.0, cos(angle) * 0.55 + 0.25).normalized()
		# The drop happens over the first fifth of the reach, so the root leaves the plate
		# downward and then lies along the ground instead of hanging as a fin.
		var shoulder: Vector3 = start + outward * (reach * 0.18) + Vector3(0.0, -0.18, 0.0)
		# Half-buried: only the upper third of the section shows above the soil.
		var ground: Vector3 = start + outward * (reach * 0.42) + lateral * (reach * 0.10)
		ground.y = width * 0.30
		var creep: Vector3 = ground + outward * (reach * 0.30) + lateral * (reach * 0.12)
		creep.y = width * 0.18
		# The tip sinks into the soil rather than ending as a raised spike.
		var tip: Vector3 = creep + outward * (reach * 0.18) + lateral * rng.randf_range(0.02, 0.07)
		tip.y = -0.07
		# Sampled on a curve like the limbs: a root that turns at four straight joints kinks into a
		# folded blade instead of creeping over the soil. Radius tapers hard from a thick butt.
		var curved: Array = _smooth_path(
			PackedVector3Array([start, shoulder, ground, creep, tip]),
			PackedFloat32Array([width, width * 0.86, width * 0.62, width * 0.38, width * 0.16]),
			2, -0.06
		)
		_add_tube(
			tool,
			curved[0] as PackedVector3Array,
			curved[1] as PackedFloat32Array,
			7, ROOT_COLOUR, ROOT_TIP, index, false, true, 0.58
		)
		index += 1
	var roots: MeshInstance3D = MeshInstance3D.new()
	roots.name = "FallenTreeRoots"
	roots.mesh = _commit(tool)
	roots.material_override = material
	root.add_child(roots)



# --- snapped end -------------------------------------------------------------

## The snapped east end: an irregular rim, a recessed face of lighter inner wood, protruding
## splinters. Nothing here is a flat disc.
static func _build_broken_end(
	root: Node3D,
	line_z: float,
	x_end: float,
	axis_y: float,
	radius: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D
) -> void:
	var tool: SurfaceTool = _begin()
	var centre: Vector3 = Vector3(x_end, axis_y, line_z)
	var sides: int = 14
	var face_radius: float = radius * TIP_TAPER
	# Ragged rim: alternating in and out, with a little length jitter, so no two rim edges line up
	# and the silhouette of the break is chipped rather than round.
	var rim: Array[Vector3] = []
	for side: int in sides:
		var angle: float = TAU * float(side) / float(sides)
		var jag: float = 0.86 + 0.11 * sin(angle * 3.0 + 0.9) + 0.06 * sin(angle * 7.0 + 2.1)
		rim.append(Vector3(
			x_end + rng.randf_range(-0.03, 0.06),
			centre.y + cos(angle) * face_radius * jag,
			centre.z + sin(angle) * face_radius * jag
		))
	# Torn bark collar from the trunk's last ring out to the rim.
	var collar: Array[Vector3] = []
	for side: int in sides:
		var angle: float = TAU * float(side) / float(sides)
		collar.append(Vector3(
			x_end - 0.24,
			centre.y + cos(angle) * face_radius * 1.02,
			centre.z + sin(angle) * face_radius * 1.02
		))
	for side: int in sides:
		var next: int = (side + 1) % sides
		var bark: Color = BARK_GROOVES[side % BARK_GROOVES.size()]
		var bark_next: Color = BARK_GROOVES[next % BARK_GROOVES.size()]
		_add_face(tool, collar[side], collar[next], rim[next], centre, bark, bark_next, bark_next)
		_add_face(tool, collar[side], rim[next], rim[side], centre, bark, bark_next, bark)
	# The broken face: a shallow, uneven plane of splintered wood, 8-16 cm deep. A snapped trunk is
	# a rough plane, not a cone; a deep fan is what made the old end read as a beak.
	var face_colours: Array[Color] = [
		INNER_WOOD[0],
		INNER_WOOD[0].lerp(INNER_WOOD[2], 0.35),
		INNER_WOOD[1],
		INNER_WOOD[0].lerp(INNER_WOOD[1], 0.55),
		INNER_WOOD[2].lerp(INNER_WOOD[1], 0.40),
	]
	# The face is one shallow, uneven plane of splintered wood: rings of facets step back toward the
	# centre, but each ring is twisted and its radii varied independently. Rings that inherit the
	# rim's angular breaks all line up radially, and the break then reads as a pale starburst --
	# the one thing a snapped trunk never looks like.
	var bands: Array = [rim]
	var ring_radii: Array[float] = [0.64, 0.31]
	var ring_depths: Array[float] = [0.014, 0.024]
	var ring_twists: Array[float] = [0.23, -0.17]
	# Each inner ring is also shifted off the axis. Rings that share a centre produce long radial
	# wedges converging on one point -- a pale starburst -- however their angles are twisted.
	var ring_offsets: Array[Vector2] = [Vector2(0.06, -0.05), Vector2(-0.05, 0.07)]
	for band: int in ring_radii.size():
		var fraction: float = ring_radii[band]
		var twist: float = ring_twists[band]
		var offset: Vector2 = ring_offsets[band]
		var points: Array[Vector3] = []
		for side: int in sides:
			var angle: float = TAU * float(side) / float(sides) + twist
			var wobble: float = (
				0.90
				+ 0.11 * sin(angle * 3.0 + float(band) * 2.3)
				+ 0.06 * sin(angle * 5.0 - float(band) * 1.1)
			)
			points.append(Vector3(
				x_end - ring_depths[band] + 0.022 * sin(angle * 2.0 + float(band) * 2.7),
				centre.y + offset.y * face_radius + cos(angle) * face_radius * fraction * wobble,
				centre.z + offset.x * face_radius + sin(angle) * face_radius * fraction * wobble
			))
		bands.append(points)
	for band: int in bands.size() - 1:
		var outer_band: Array = bands[band]
		var inner_band: Array = bands[band + 1]
		for side: int in sides:
			var next: int = (side + 1) % sides
			var shade: Color = face_colours[(side + band * 3) % face_colours.size()]
			if band == 0:
				# The outermost band is the torn bark still clinging to the break. Without it the
				# pale wood runs straight out to the silhouette and the end reads as a cut sunflower.
				shade = BARK_GROOVES[side % BARK_GROOVES.size()].lerp(shade, 0.34)
			# Two restrained dark fissures keep the exposed wood from reading as one smooth
			# disc. They stay bark-toned: near-black sectors made the break look like a hole.
			if side == 3 or side == 10:
				shade = shade.lerp(BARK_GROOVE, 0.32)
			# One flat tone per facet. Interpolating a lighter and a darker corner across a big
			# triangle smooths the break into a dome; flat facets read as split wood.
			_add_face(tool, outer_band[side], outer_band[next], inner_band[next], centre,
				shade, shade, shade)
			_add_face(tool, outer_band[side], inner_band[next], inner_band[side], centre,
				shade, shade, shade.darkened(0.06))
	# The heart of the break stands slightly proud of the hollow rings around it, the way a trunk
	# that tore apart leaves its last holding fibres in the middle. A core that recedes instead
	# reads as a funnel, and a funnel is exactly what a sunburst looks like.
	var core: Vector3 = Vector3(x_end - 0.006, centre.y + 0.012, centre.z + 0.008)
	var innermost: Array = bands[bands.size() - 1]
	for side: int in sides:
		var next: int = (side + 1) % sides
		var shade: Color = INNER_WOOD[3].lerp(face_colours[(side + 1) % face_colours.size()], 0.55)
		_add_face(tool, innermost[side], innermost[next], core, centre,
			shade, shade.lightened(0.06), shade.darkened(0.05))
	# Splinters: short shards levered up off the break, each anchored between two rim points, so they
	# belong to the break instead of looking like blades stuck onto it. Few and short: long ones
	# read as a starfish around the rim.
	for splinter: int in 2:
		var at: int = (splinter * 6 + 3) % sides
		var next: int = (at + 1) % sides
		var anchor: Vector3 = rim[at].lerp(rim[next], 0.5)
		var outward: Vector3 = anchor - centre
		outward.x = 0.0
		if outward.length_squared() < 1e-5:
			outward = Vector3(0.0, 0.0, 1.0)
		var tip: Vector3 = anchor + outward.normalized() * rng.randf_range(0.02, 0.06) \
			+ Vector3(rng.randf_range(0.02, 0.07), 0.0, 0.0)
		var left: Vector3 = rim[at].lerp(anchor, 0.35)
		var right: Vector3 = rim[next].lerp(anchor, 0.35)
		_add_triangle(tool, left, tip, right,
			INNER_WOOD[0], INNER_WOOD[2], INNER_WOOD[1])
		_add_triangle(tool, right, tip, left,
			INNER_WOOD[3], INNER_WOOD[1], INNER_WOOD[0])
	var broken: MeshInstance3D = MeshInstance3D.new()
	broken.name = "FallenTreeBrokenEnd"
	broken.mesh = _commit(tool)
	broken.material_override = material
	root.add_child(broken)



# --- branches ----------------------------------------------------------------

## Five limbs leaving low on the trunk's flank and drooping gently outward. One lies on the road,
## the rest end snapped off above it, so none of them reads as a strut holding the log up. Only
## the three thick ones collide, and only over their proximal section.
static func _build_branches(
	root: Node3D,
	body: StaticBody3D,
	line_z: float,
	x0: float,
	x1: float,
	root_axis_y: float,
	tip_axis_y: float,
	radius: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D,
	shapes: Array[CollisionShape3D],
	rest_points: Array[Vector3]
) -> void:
	var specs: Array[Dictionary] = [
		{
			"name": "LimbNear",
			"x": -2.45, "side": 1.0, "lift": 0.08, "length": 2.35, "width": 0.21,
			"foliage": 0, "collide": true, "bend": 0.55, "rest": true, "sweep": 1.0,
		},
		{
			"name": "LimbHigh",
			"x": -0.55, "side": -1.0, "lift": 0.12, "length": 2.30, "width": 0.20,
			"foliage": 1, "foliage_extra": true, "collide": true, "bend": 0.35,
			"broken": true, "sweep": -1.0,
		},
		{
			"name": "LimbFar",
			"x": 1.15, "side": 1.0, "lift": 0.10, "length": 2.45, "width": 0.22,
			"foliage": 0, "collide": true, "bend": 0.42, "broken": true, "sweep": 1.0,
		},
		{
			"name": "LimbRoad",
			"x": 2.55, "side": -1.0, "lift": 0.08, "length": 1.95, "width": 0.17,
			"foliage": 0, "collide": false, "bend": 0.30, "broken": true, "sweep": -1.0,
		},
		{
			"name": "LimbStub",
			"x": 3.60, "side": 1.0, "lift": 0.10, "length": 0.95, "width": 0.16,
			"foliage": 0, "collide": false, "bend": 0.40, "broken": true, "sweep": 1.0,
		},
	]
	var index: int = 0
	for spec: Dictionary in specs:
		var x: float = float(spec["x"])
		var t: float = clampf((x - x0) / maxf(x1 - x0, 0.01), 0.0, 1.0)
		var axis_y: float = lerpf(root_axis_y, tip_axis_y, t)
		var radius_here: float = radius * lerpf(ROOT_TAPER, TIP_TAPER, t)
		var side: float = float(spec["side"])
		var length: float = float(spec["length"])
		var width: float = float(spec["width"])
		var lift: float = float(spec["lift"])
		var rests: bool = bool(spec.get("rest", false))
		var broken: bool = bool(spec.get("broken", false))
		# Every limb leaves under the trunk's flank, not near its crest. They then sweep ALONG
		# the trunk (`sweep`) as they drift outward: a limb that mainly drops in Y reads from the
		# follow camera as a strut holding the log up. Alternating the sweep direction makes the
		# broken branches diverge instead of forming a row of legs.
		var sweep: float = float(spec.get("sweep", -side))
		var base_height: float = radius_here * (-0.35 if rests else -0.05)
		var base: Vector3 = Vector3(
			x, axis_y + base_height, line_z + side * radius_here * 0.62
		)
		# Out and along, barely down. `bend` only curves the last third, so the branch keeps a
		# shallow, broken silhouette instead of kinking toward the asphalt.
		var bend: float = float(spec["bend"])
		var elbow: Vector3 = base + Vector3(
			sweep * length * 0.20,
			0.02 + lift * 0.04,
			side * length * 0.20
		)
		var knee: Vector3 = elbow + Vector3(
			sweep * length * 0.22,
			-(0.05 + lift * 0.04),
			side * length * 0.16
		)
		var tip: Vector3 = knee + Vector3(
			sweep * length * (0.18 + bend * 0.06),
			-0.04,
			side * length * 0.10
		)
		# One limb lies on the road. The others end snapped off just above it: a tip pulled all
		# the way down puts a second strut under the log, and a high tip reads as a prop.
		if rests:
			tip.y = width * 0.28
		elif broken:
			tip.y = maxf(tip.y, 0.22)
		else:
			tip.y = maxf(tip.y, width * 0.24)
		# A flared butt where the limb meets the bark: the limb swells out of the trunk instead of
		# being plugged into it, and the flare breaks the straight-stick silhouette.
		var out_dir: Vector3 = (elbow - base).normalized()
		# The flare is small and sits well inside the bark. A wide one reaches the trunk's surface
		# at the thinner stations, and its open end shows as a bright triangular fin on the log.
		var flare: Vector3 = base - out_dir * width * 0.70
		var path: PackedVector3Array = PackedVector3Array([flare, base, elbow, knee, tip])
		var radii: PackedFloat32Array = PackedFloat32Array([
			width * 1.05, width * 1.00, width * 0.80, width * 0.56, width * 0.30
		])
		if rests:
			# An extra joint on the asphalt, so the last third of the limb is lying down rather than
			# hanging from its own tip.
			var lying: Vector3 = knee.lerp(tip, 0.55)
			lying.y = width * 0.30
			path.insert(4, lying)
			radii.insert(4, width * 0.42)
			# Where the limbed tree touches the asphalt, for the contact shade built afterwards.
			rest_points.append(Vector3(lying.x, 0.0, lying.z))
			rest_points.append(Vector3(tip.x, 0.0, tip.z))
		# One mesh per limb, so the obstacle stays inspectable (and the road-gate test can count
		# the limbs) without one draw call per twig.
		var tool: SurfaceTool = _begin()
		var curved: Array = _smooth_path(path, radii, 2)
		# A snapped limb ends in pale torn wood; a limb that came down whole keeps its bark colour.
		var end_shade: Color = BARK_SHADES[0].lerp(INNER_WOOD[1], 0.45) if broken else ROOT_TIP
		_add_tube(tool, curved[0] as PackedVector3Array, curved[1] as PackedFloat32Array,
			6, BARK_SHADES[1], end_shade, index, false)
		# Two twigs per limb, branching at the elbow and the knee, short and chunky: a needle-thin
		# twig at this distance renders as a wire drawn across the road.
		for branchlet: int in 2:
			var from: Vector3 = elbow if branchlet == 0 else knee
			var along: Vector3 = (tip - from).normalized()
			# A twig grows on *along* its limb, with a modest splay. Pointing one off in a random
			# direction from a joint in mid-air turns it into a pale blade stuck into the branch.
			var splay: Vector3 = Vector3(
				rng.randf_range(-0.30, 0.30),
				rng.randf_range(-0.18, 0.16),
				side * rng.randf_range(0.10, 0.45)
			)
			var direction: Vector3 = (along * 0.90 + splay).normalized()
			var twig_length: float = rng.randf_range(0.14, 0.22)
			# A twig that would run into the asphalt is turned upward instead of being clamped to it.
			# Clamping left a twig pointing straight down from the knee as a long thin needle hanging
			# under the log, which is the one silhouette in the whole obstacle that reads as an error.
			if from.y + direction.y * twig_length < 0.20:
				direction.y = absf(direction.y) + 0.20
				direction = direction.normalized()
			var twig_end: Vector3 = from + direction * twig_length
			_add_tube(
				tool,
				PackedVector3Array([
					from,
					from.lerp(twig_end, 0.5) + Vector3(0.0, -0.02, 0.0),
					twig_end,
				]),
				PackedFloat32Array([width * 0.46, width * 0.37, width * 0.27]),
				5, BARK_SHADES[0], BARK_SHADES[0].darkened(0.06), index + branchlet, false
			)
		# Foliage: a small crown at the tip of the limbs that carry it, plus, on the far-side limb, a
		# second tuft at the fork. A cluster sitting at a near-side tip hangs over the road, where it
		# reads as loose green blocks on the asphalt rather than as leaves on a branch.
		if int(spec["foliage"]) > 0:
			_build_leaf_cluster(root, tip + Vector3(0.0, 0.04, 0.0), 0.34, index, _leaf_seed(index), material)
			if bool(spec.get("foliage_extra", false)):
				_build_leaf_cluster(root, knee, 0.26, index + 50, _leaf_seed(index + 50), material)
		if bool(spec["collide"]):
			var collider: CylinderShape3D = CylinderShape3D.new()
			collider.radius = width * 0.78
			collider.height = base.distance_to(elbow) * 0.95
			shapes.append(_add_limb_collider(body, base.lerp(elbow, 0.5), elbow - base, collider))
		var limb: MeshInstance3D = MeshInstance3D.new()
		limb.name = "FallenTreeBranch%02d" % index
		limb.mesh = _commit(tool)
		limb.material_override = material
		root.add_child(limb)
		index += 1


## Catmull-Rom sampling of a path and its radii. A limb that turns at its joints kinks like wire;
## the same five control points sampled on a curve bend through them instead.
static func _smooth_path(
	path: PackedVector3Array, radii: PackedFloat32Array, per_span: int, floor: float = 0.02
) -> Array:
	var points: PackedVector3Array = PackedVector3Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	if path.size() < 2 or path.size() != radii.size() or per_span < 1:
		return [path, radii]
	for span: int in path.size() - 1:
		var p0: Vector3 = path[maxi(span - 1, 0)]
		var p1: Vector3 = path[span]
		var p2: Vector3 = path[span + 1]
		var p3: Vector3 = path[mini(span + 2, path.size() - 1)]
		for step: int in per_span:
			var u: float = float(step) / float(per_span)
			var point: Vector3 = p1.cubic_interpolate(p2, p0, p3, u)
			# A curve can overshoot below its control points; nothing of the tree may sit under the
			# road, so every limb sample stays on top of it. Roots pass a negative floor so their
			# tips can finish buried, where a cap cannot show through the grass.
			point.y = maxf(point.y, floor)
			points.append(point)
			widths.append(lerpf(radii[span], radii[span + 1], u))
	points.append(path[path.size() - 1])
	widths.append(radii[radii.size() - 1])
	return [points, widths]


## A low-poly leaf cluster: small round blobs in three greens, sized so it reads as a small crown
## at a limb tip rather than a bush stuck on a pole.
static func _build_leaf_cluster(
	root: Node3D,
	centre: Vector3,
	spread: float,
	index: int,
	seed_value: int,
	material: StandardMaterial3D
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4801 + seed_value * 97
	var tool: SurfaceTool = _begin()
	# Eight small, round blobs packed loosely, in three shades that sit close together. Few big
	# flattened blobs leave large flat facets and hard value jumps, and the cluster then reads as a
	# pile of green rocks rather than leaves.
	for blob: int in 8:
		# A cluster that hangs under the limb tip reads as foliage; one that sits on top of it as a
		# bush glued to the wood. A downward bias and a slightly smaller size fix the second case.
		var offset: Vector3 = Vector3(
			rng.randf_range(-spread, spread) * 0.92,
			rng.randf_range(-spread, spread) * 0.20 - spread * 0.20,
			rng.randf_range(-spread, spread) * 0.92
		)
		var size: float = spread * rng.randf_range(0.16, 0.27)
		# Lower blobs take the darker shade, which is the ambient occlusion the cluster would get.
		var low: float = clampf(0.5 + offset.y / maxf(spread, 0.01), 0.0, 1.0)
		var shade: Color = LEAF_SHADES[2].lerp(LEAF_SHADES[0], 0.25 + 0.60 * (1.0 - low))
		shade = shade.lerp(LEAF_SHADES[1], rng.randf_range(0.0, 0.35))
		_add_blob(tool, centre + offset, Vector3(size, size * 0.80, size), shade)
	var leaves: MeshInstance3D = MeshInstance3D.new()
	leaves.name = "FallenTreeLeafCluster%02d" % index
	leaves.mesh = _commit(tool)
	leaves.material_override = material
	root.add_child(leaves)


# --- ground contact and debris ----------------------------------------------

## Contact shade under the trunk, plus soft pools under the root plate and the two limbs that
## rest on the road. A flat, unshaded, alpha-blended blob: GL Compatibility safe, no shadow map,
## and it is what stops the obstacle looking pasted onto the asphalt.
static func _build_shadows(
	root: Node3D,
	line_z: float,
	x0: float,
	x1: float,
	radius: float,
	rest_points: Array[Vector3]
) -> void:
	var tool: SurfaceTool = _begin()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# Three bands from the trunk's footprint outwards, so the shade dissolves instead of ending on
	# a hard silhouette. Kept light: a dark pool on the asphalt reads as a hole in the road.
	var bands: Array[float] = [0.0, 0.42, 0.66, 0.85, 1.0]
	var alphas: Array[float] = [0.30, 0.21, 0.13, 0.06, 0.0]
	var steps: int = 20
	var centre: Vector3 = Vector3((x0 + x1) * 0.5, 0.018, line_z)
	for band: int in range(bands.size() - 1):
		var inner: Color = SHADOW_TINT
		inner.a = alphas[band]
		var outer: Color = SHADOW_TINT
		outer.a = alphas[band + 1]
		for step: int in steps:
			var next: int = (step + 1) % steps
			var a0: float = TAU * float(step) / float(steps)
			var a1: float = TAU * float(next) / float(steps)
			var p0: Vector3 = centre + Vector3(
				cos(a0) * (x1 - x0) * 0.52 * bands[band + 1], 0.0,
				sin(a0) * radius * 0.88 * bands[band + 1]
			)
			var p1: Vector3 = centre + Vector3(
				cos(a1) * (x1 - x0) * 0.52 * bands[band + 1], 0.0,
				sin(a1) * radius * 0.88 * bands[band + 1]
			)
			var q0: Vector3 = centre + Vector3(
				cos(a0) * (x1 - x0) * 0.52 * bands[band], 0.0,
				sin(a0) * radius * 0.88 * bands[band]
			)
			var q1: Vector3 = centre + Vector3(
				cos(a1) * (x1 - x0) * 0.52 * bands[band], 0.0,
				sin(a1) * radius * 0.88 * bands[band]
			)
			_add_shadow_quad(tool, q0, q1, p1, p0, inner, inner, outer, outer)
	# The torn-up patch at the root plate, the same three-band falloff.
	var plate: Vector3 = Vector3(x0 - 0.45, 0.02, line_z)
	var plate_alphas: Array[float] = [0.20, 0.14, 0.09, 0.04, 0.0]
	for band: int in range(bands.size() - 1):
		var inner: Color = SHADOW_TINT
		inner.a = plate_alphas[band]
		var outer: Color = SHADOW_TINT
		outer.a = plate_alphas[band + 1]
		for step: int in steps:
			var next: int = (step + 1) % steps
			var a0: float = TAU * float(step) / float(steps)
			var a1: float = TAU * float(next) / float(steps)
			_add_shadow_quad(
				tool,
				plate + Vector3(cos(a0) * ROOT_PLATE_RADIUS * bands[band], 0.0,
					sin(a0) * ROOT_PLATE_RADIUS * bands[band]),
				plate + Vector3(cos(a1) * ROOT_PLATE_RADIUS * bands[band], 0.0,
					sin(a1) * ROOT_PLATE_RADIUS * bands[band]),
				plate + Vector3(cos(a1) * ROOT_PLATE_RADIUS * bands[band + 1], 0.0,
					sin(a1) * ROOT_PLATE_RADIUS * bands[band + 1]),
				plate + Vector3(cos(a0) * ROOT_PLATE_RADIUS * bands[band + 1], 0.0,
					sin(a0) * ROOT_PLATE_RADIUS * bands[band + 1]),
				inner, inner, outer, outer
			)
	# A soft pool under every length of limb that lies on the asphalt. Without it a branch whose tip
	# touches the road still hovers, and its own thin shadow reads as a wire drawn across the road.
	for point: Vector3 in rest_points:
		var pool: Vector3 = Vector3(point.x, 0.017, point.z)
		var pool_alphas: Array[float] = [0.13, 0.09, 0.05, 0.02, 0.0]
		var pool_radius: float = 0.68
		for band: int in range(bands.size() - 1):
			var inner: Color = SHADOW_TINT
			inner.a = pool_alphas[band]
			var outer: Color = SHADOW_TINT
			outer.a = pool_alphas[band + 1]
			for step: int in steps:
				var next: int = (step + 1) % steps
				var a0: float = TAU * float(step) / float(steps)
				var a1: float = TAU * float(next) / float(steps)
				_add_shadow_quad(
					tool,
					pool + Vector3(cos(a0) * pool_radius * bands[band], 0.0,
						sin(a0) * pool_radius * 1.5 * bands[band]),
					pool + Vector3(cos(a1) * pool_radius * bands[band], 0.0,
						sin(a1) * pool_radius * 1.5 * bands[band]),
					pool + Vector3(cos(a1) * pool_radius * bands[band + 1], 0.0,
						sin(a1) * pool_radius * 1.5 * bands[band + 1]),
					pool + Vector3(cos(a0) * pool_radius * bands[band + 1], 0.0,
						sin(a0) * pool_radius * 1.5 * bands[band + 1]),
					inner, inner, outer, outer
				)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.name = "FallenTreeContactShadow"
	mesh.mesh = _commit(tool)
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)



## Leaves, bark chips and twigs around the impact area, one merged mesh. Kept close to the trunk
## so the road's dashes stay readable, and every piece lies flat on the asphalt: litter that
## stands up or floats reads as debris from a different object.
static func _build_debris(
	root: Node3D,
	line_z: float,
	axis_y: float,
	rng: RandomNumberGenerator,
	material: StandardMaterial3D
) -> void:
	var tool: SurfaceTool = _begin()
	# Fallen leaves: flat, slightly cupped quads.
	for leaf: int in 46:
		var centre: Vector3 = Vector3(
			rng.randf_range(-4.9, 4.6),
			0.014 + rng.randf_range(0.0, 0.006),
			line_z + rng.randf_range(-1.35, 1.25)
		)
		var size: float = rng.randf_range(0.075, 0.145)
		var shade: Color = LITTER_SHADES[leaf % LITTER_SHADES.size()]
		var yaw: float = rng.randf_range(0.0, TAU)
		var right: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw)) * size
		var forward: Vector3 = Vector3(-sin(yaw), 0.0, cos(yaw)) * size * 0.62
		var lift: Vector3 = Vector3(0.0, size * 0.22, 0.0)
		_add_triangle(tool, centre - right, centre + forward + lift, centre + right, shade, shade.lightened(0.10), shade)
		_add_triangle(tool, centre - right, centre - forward + lift * 0.4, centre + forward + lift, shade, shade.darkened(0.10), shade.lightened(0.10))
	# Bark chips: small wedges with a paler broken face, clustered where the trunk is.
	for chip: int in 16:
		var centre: Vector3 = Vector3(
			rng.randf_range(-4.4, 4.3), 0.03,
			line_z + rng.randf_range(-1.05, 1.05)
		)
		var size: float = rng.randf_range(0.055, 0.115)
		var yaw: float = rng.randf_range(0.0, TAU)
		var right: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw)) * size
		var forward: Vector3 = Vector3(-sin(yaw), 0.0, cos(yaw)) * size * 0.7
		_add_blob(
			tool, centre + Vector3(0.0, size * 0.35, 0.0),
			Vector3(size, size * 0.55, size * 0.8),
			BARK_SHADES[chip % BARK_SHADES.size()].lerp(INNER_WOOD[3], 0.30)
		)
		_add_triangle(tool, centre - right, centre + forward, centre + right,
			BARK_SHADES[(chip + 1) % BARK_SHADES.size()], INNER_WOOD[3], BARK_SHADES[chip % BARK_SHADES.size()])
	# Twigs: thin sticks lying where they fell.
	for twig: int in 9:
		var centre: Vector3 = Vector3(
			rng.randf_range(-4.6, 4.4), 0.035,
			line_z + rng.randf_range(-1.45, 1.35)
		)
		var yaw: float = rng.randf_range(0.0, TAU)
		# Short and a good 6 cm thick at the base: hair-thin twigs on wet asphalt project as long
		# dark wires across the road, and that reads as a rendering artifact rather than debris.
		var length: float = rng.randf_range(0.18, 0.42)
		var direction: Vector3 = Vector3(cos(yaw), 0.0, sin(yaw))
		_add_tube(
			tool,
			PackedVector3Array([
				centre - direction * length * 0.5,
				centre + Vector3(0.0, 0.012, 0.0),
				centre + direction * length * 0.5,
			]),
			PackedFloat32Array([0.030, 0.036, 0.018]),
			5, BARK_SHADES[1], BARK_SHADES[0], twig
		)
	var debris: MeshInstance3D = MeshInstance3D.new()
	debris.name = "FallenTreeDebris"
	debris.mesh = _commit(tool)
	debris.material_override = material
	root.add_child(debris)


# --- collision ---------------------------------------------------------------

## One cylinder for the trunk. Its radius is the visible trunk's root radius: the trunk tapers
## inside it, so the shape hugs the bark at the root end and stands a few centimetres proud at
## the snapped end, which is what keeps the camera and the avatar out of the mesh.
static func _build_trunk_collider(
	body: StaticBody3D, line_z: float, length: float, radius: float
) -> Array[CollisionShape3D]:
	var trunk: CylinderShape3D = CylinderShape3D.new()
	trunk.radius = radius
	trunk.height = length
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = "FallenTreeTrunkCollider"
	collider.shape = trunk
	# Axis along X, resting on the road: the cylinder's centre is its radius above the asphalt.
	collider.position = Vector3(0.0, radius * 0.98 - SOLE_CUT + 0.04, line_z)
	collider.rotation.z = PI * 0.5
	collider.set_meta("road_block_part", "trunk")
	body.add_child(collider)
	var shapes: Array[CollisionShape3D] = [collider]
	return shapes


## One box for the root plate. It stands off the road on the verge, so it is not part of the
## barrier's width, but a learner who walks around the end should still meet the plate.
static func _build_root_plate_collider(
	body: StaticBody3D, line_z: float, x0: float, axis_y: float
) -> Array[CollisionShape3D]:
	var plate: BoxShape3D = BoxShape3D.new()
	plate.size = Vector3(ROOT_PLATE_THICKNESS, ROOT_PLATE_RADIUS * 1.7, ROOT_PLATE_RADIUS * 1.7)
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = "FallenTreeRootPlateCollider"
	collider.shape = plate
	collider.position = Vector3(x0, axis_y * 0.85, line_z)
	collider.set_meta("road_block_part", "root")
	body.add_child(collider)
	var shapes: Array[CollisionShape3D] = [collider]
	return shapes


## A cylinder aligned with a limb segment, over its thick proximal half only.
static func _add_limb_collider(
	body: StaticBody3D, centre: Vector3, axis: Vector3, shape: CylinderShape3D
) -> CollisionShape3D:
	var direction: Vector3 = axis.normalized()
	var collider: CollisionShape3D = CollisionShape3D.new()
	collider.name = "FallenTreeLimbCollider"
	collider.shape = shape
	collider.transform = Transform3D(_basis_from_up(direction), centre)
	collider.set_meta("road_block_part", "branch")
	body.add_child(collider)
	return collider


## A basis whose +Y is `direction`, for pointing a Y-aligned primitive along a limb.
static func _basis_from_up(direction: Vector3) -> Basis:
	var up: Vector3 = direction.normalized()
	if up.cross(Vector3.UP).length_squared() < 1e-6 and up.dot(Vector3.UP) > 0.0:
		return Basis()
	var axis: Vector3 = Vector3.UP.cross(up)
	if axis.length_squared() < 1e-8:
		return Basis(Vector3.RIGHT, PI)
	return Basis(axis.normalized(), acos(clampf(Vector3.UP.dot(up), -1.0, 1.0)))


# --- mesh helpers ------------------------------------------------------------

static func _begin() -> SurfaceTool:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	return tool


static func _commit(tool: SurfaceTool) -> ArrayMesh:
	tool.generate_normals()
	return tool.commit() as ArrayMesh


static func _matte_material() -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.94
	material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return material


## Adds one triangle, swapping its winding if the face points at `inward` rather than away from
## it. Every primitive here is built from raw triangles so the shading stays flat and faceted,
## which is the village's low-poly look; a wrong winding would make the surface invisible from
## outside under back-face culling.
static func _add_face(
	tool: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	inward: Vector3,
	ca: Color, cb: Color, cc: Color
) -> void:
	var centre: Vector3 = (a + b + c) / 3.0
	_add_face_outward(tool, a, b, c, centre - inward, ca, cb, cc)


## Adds one triangle whose front side faces `outward`.
##
## The root-end dome is the one part of the tree whose facets cannot use `_add_face`'s
## "away from this point" reference: each facet spans a large part of the end, so its Y/Z offset
## from the plate centre can outweigh the shallow X offset and flip the top and bottom facets the
## wrong way. That culled the entire face, and the open trunk showing through the rim is what read
## as a shield with a hole in it. A direction has no such ambiguity.
static func _add_face_outward(
	tool: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3,
	outward: Vector3,
	ca: Color, cb: Color, cc: Color
) -> void:
	var normal: Vector3 = (b - a).cross(c - a)
	if normal.dot(outward) > 0.0:
		var swap_point: Vector3 = b
		b = c
		c = swap_point
		var swap_colour: Color = cb
		cb = cc
		cc = swap_colour
	tool.set_color(ca)
	tool.add_vertex(a)
	tool.set_color(cb)
	tool.add_vertex(b)
	tool.set_color(cc)
	tool.add_vertex(c)
	tool.set_color(Color.WHITE)


static func _add_triangle(
	tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color
) -> void:
	tool.set_color(ca)
	tool.add_vertex(a)
	tool.set_color(cb)
	tool.add_vertex(b)
	tool.set_color(cc)
	tool.add_vertex(c)
	tool.set_color(Color.WHITE)


static func _add_shadow_quad(
	tool: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	ca: Color, cb: Color, cc: Color, cd: Color
) -> void:
	# Shadow quads face down the +Y axis, so they are added with a winding that survives
	# `CULL_DISABLED` whichever way the road is viewed.
	_add_triangle(tool, a, b, c, ca, cb, cc)
	_add_triangle(tool, a, c, d, ca, cc, cd)


## A tapered tube through `path`, flat-shaded, capped at the ends the caller asks for. A limb or a
## root starts inside the trunk or the plate, and capping that buried end puts a bright disc a
## couple of centimetres under the bark, which pokes through it as a pale hexagon patch.
static func _add_tube(
	tool: SurfaceTool,
	path: PackedVector3Array,
	radii: PackedFloat32Array,
	sides: int,
	base_colour: Color,
	tip_colour: Color,
	seed_value: int,
	cap_start: bool = true,
	cap_end: bool = true,
	flatten: float = 1.0
) -> void:
	if path.size() < 2 or path.size() != radii.size():
		return
	var rings: Array[PackedVector3Array] = []
	for index: int in path.size():
		var direction: Vector3
		if index == 0:
			direction = (path[1] - path[0]).normalized()
		elif index == path.size() - 1:
			direction = (path[index] - path[index - 1]).normalized()
		else:
			direction = (
				(path[index] - path[index - 1]).normalized()
				+ (path[index + 1] - path[index]).normalized()
			).normalized()
		var side: Vector3 = direction.cross(Vector3.UP)
		if side.length_squared() < 1e-5:
			side = direction.cross(Vector3.RIGHT)
		side = side.normalized()
		var up: Vector3 = side.cross(direction).normalized()
		var ring: PackedVector3Array = PackedVector3Array()
		for segment: int in sides:
			var angle: float = TAU * float(segment) / float(sides)
			# Slight per-joint irregularity, so a limb is not a perfect cone.
			var wobble: float = 1.0 + 0.10 * sin(angle * 3.0 + float(index) * 1.7 + float(seed_value))
			ring.append(
				path[index]
				+ (side * cos(angle) + up * sin(angle) * flatten) * radii[index] * wobble
			)
		rings.append(ring)
	for index: int in path.size() - 1:
		# The tip colour only takes over in the last third. Blending it across the whole tube turned
		# every limb into a pale cream branch with a brown base, because most of a limb's length was
		# halfway to the broken-wood tone.
		var shade0: Color = base_colour.lerp(
			tip_colour, clampf((float(index) / float(path.size() - 1) - 0.7) / 0.3, 0.0, 1.0)
		)
		var shade1: Color = base_colour.lerp(
			tip_colour, clampf((float(index + 1) / float(path.size() - 1) - 0.7) / 0.3, 0.0, 1.0)
		)
		for segment: int in sides:
			var next: int = (segment + 1) % sides
			_add_face(
				tool, rings[index][segment], rings[index][next], rings[index + 1][next],
				path[index], shade0, shade0, shade1
			)
			_add_face(
				tool, rings[index][segment], rings[index + 1][next], rings[index + 1][segment],
				path[index], shade0, shade1, shade1
			)
	# Caps: a fan at each end, so a limb tip is solid rather than a hole.
	var axis_forward: Vector3 = (path[path.size() - 1] - path[0]).normalized()
	for cap: int in 2:
		if (cap == 0 and not cap_start) or (cap == 1 and not cap_end):
			continue
		var index: int = 0 if cap == 0 else path.size() - 1
		var shade: Color = base_colour if cap == 0 else tip_colour
		var centre: Vector3 = path[index]
		# The cap has to face out of the tube: `_add_face` turns a face away from `inward`, so the
		# reference point is a step *into* the tube from that cap.
		var inward: Vector3 = centre + axis_forward * (1.0 if cap == 0 else -1.0)
		for segment: int in sides:
			var next: int = (segment + 1) % sides
			_add_face(
				tool, rings[index][segment], rings[index][next], centre,
				inward, shade, shade, shade.darkened(0.12)
			)


## A low-poly blob: an eight-sided, three-ring ellipsoid with flat faces.
static func _add_blob(
	tool: SurfaceTool, centre: Vector3, size: Vector3, shade: Color,
	sides: int = 7, rings: int = 3
) -> void:
	# A lathed blob with real pole fans. Building the top and bottom rings as collapsed copies
	# instead (which is what this used to do) leaves degenerate triangles and open poles, and the
	# cluster then reads as flat green paper.
	var points: Array[PackedVector3Array] = []
	for ring: int in range(1, rings):
		var theta: float = PI * float(ring) / float(rings)
		var ring_points: PackedVector3Array = PackedVector3Array()
		for side: int in sides:
			var u: float = TAU * float(side) / float(sides)
			ring_points.append(centre + Vector3(
				sin(theta) * cos(u) * size.x,
				cos(theta) * size.y,
				sin(theta) * sin(u) * size.z
			))
		points.append(ring_points)
	var top: Vector3 = centre + Vector3(0.0, size.y, 0.0)
	var bottom: Vector3 = centre - Vector3(0.0, size.y, 0.0)
	var top_shade: Color = shade.lightened(0.10)
	for side: int in sides:
		var next: int = (side + 1) % sides
		_add_face(tool, top, points[0][next], points[0][side], centre,
			top_shade, top_shade, shade)
		_add_face(tool, bottom, points[points.size() - 1][side],
			points[points.size() - 1][next], centre,
			shade.darkened(0.18), shade.darkened(0.10), shade.darkened(0.10))
	for ring: int in points.size() - 1:
		var upper: Color = shade.lerp(top_shade, 1.0 - float(ring) / float(rings))
		var lower: Color = shade.lerp(top_shade, 1.0 - float(ring + 1) / float(rings))
		for side: int in sides:
			var next: int = (side + 1) % sides
			_add_face(tool, points[ring][side], points[ring][next], points[ring + 1][next],
				centre, upper, upper, lower)
			_add_face(tool, points[ring][side], points[ring + 1][next], points[ring + 1][side],
				centre, upper, lower, lower)



## Deterministic small integer derived from a limb index, used to seed decoration variety.
static func _leaf_seed(index: int) -> int:
	return index * 17 + 3


## Shortest signed angle between two angles, in radians.
static func _angle_delta(a: float, b: float) -> float:
	return fposmod(a - b + PI, TAU) - PI
