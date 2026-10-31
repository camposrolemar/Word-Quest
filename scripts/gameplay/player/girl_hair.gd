class_name GirlHair
extends Node3D
## Girl-only 3D hair layer, attached to the Kenney rig's Head bone by Player3D.
##
## The Kenney pack ships one neutral mesh and four painted skins. The female skin has
## short painted hair, so it never reads as the Girl the brief asks for. This node builds
## a separate low-poly hair mesh in Head-bone space and is added only when
## CharacterProfiles gives the avatar the `girl_long` hair style. The Boy keeps the
## original Kenney mesh with no extra geometry.
##
## Geometry is deliberately authored in the Head bone's local units. The imported
## Kenney skeleton carries an internal scale, and a BoneAttachment3D inherits it, so the
## numbers below are the measured head radius divided by that skeleton scale. The result
## is a cap that clears the skull, a fringe above the eyes, and a back curtain that falls
## to the upper back. One sheet is used for the curtain and the material is double-sided,
## which is the usual low-cost hair-sheet treatment and keeps the triangle count small on
## Android.

const HAIR_DARK: Color = Color(0.155, 0.085, 0.055)
const HAIR_LIGHT: Color = Color(0.300, 0.170, 0.090)
const CAP_AZIMUTHS: int = 28
const CAP_RINGS: int = 7
const CURTAIN_COLUMNS: int = 21
const CURTAIN_ROWS: int = 8
const CURTAIN_LOCKS: int = 5
const FRINGE_COLUMNS: int = 9

## Ellipsoid fitted just outside the measured head bounds. Head bone local units.
## The first pass wrapped the whole measured head volume, which made a mushroom-shaped
## helmet. These radii clear the skull by roughly one centimetre instead.
const CAP_CENTRE: Vector3 = Vector3(0.0, 0.00445, 0.00015)
const CAP_RADII: Vector3 = Vector3(0.00495, 0.00655, 0.00600)
const FRONT_EDGE: float = 1.02
const SIDE_EDGE: float = 1.95
const BACK_EDGE: float = 2.30
const CURTAIN_BOTTOM: float = -0.0070

var _mesh_instance: MeshInstance3D


func _ready() -> void:
	_build()


func _build() -> void:
	if _mesh_instance != null:
		return
	var mesh: ArrayMesh = _build_mesh()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.96
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "HairMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = material
	add_child(_mesh_instance)


func _build_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	_add_cap(vertices, normals, colours, indices)
	_add_curtain(vertices, normals, colours, indices)
	_add_fringe(vertices, normals, colours, indices)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add_cap(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array
) -> void:
	var top: int = vertices.size()
	vertices.append(CAP_CENTRE + Vector3(0.0, CAP_RADII.y + 0.00015, 0.0))
	normals.append(Vector3.UP)
	colours.append(HAIR_LIGHT)

	var rings: Array[PackedInt32Array] = []
	for ring: int in CAP_RINGS:
		var row: PackedInt32Array = PackedInt32Array()
		var t: float = float(ring + 1) / float(CAP_RINGS)
		for segment: int in CAP_AZIMUTHS:
			var azimuth: float = TAU * float(segment) / float(CAP_AZIMUTHS)
			var edge: float = _cap_edge(azimuth)
			var theta: float = edge * t
			var point: Vector3 = CAP_CENTRE + Vector3(
				CAP_RADII.x * sin(theta) * sin(azimuth),
				CAP_RADII.y * cos(theta),
				CAP_RADII.z * sin(theta) * cos(azimuth)
			)
			row.append(vertices.size())
			vertices.append(point)
			normals.append(_ellipsoid_normal(point))
			colours.append(_hair_colour(t))
		rings.append(row)

	for segment: int in CAP_AZIMUTHS:
		var next: int = (segment + 1) % CAP_AZIMUTHS
		indices.append(top)
		indices.append(rings[0][next])
		indices.append(rings[0][segment])
	for ring: int in range(CAP_RINGS - 1):
		var upper: PackedInt32Array = rings[ring]
		var lower: PackedInt32Array = rings[ring + 1]
		for segment: int in CAP_AZIMUTHS:
			var next: int = (segment + 1) % CAP_AZIMUTHS
			indices.append(upper[segment])
			indices.append(upper[next])
			indices.append(lower[next])
			indices.append(upper[segment])
			indices.append(lower[next])
			indices.append(lower[segment])


func _add_curtain(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array
) -> void:
	var rows: Array[PackedInt32Array] = []
	for row_index: int in CURTAIN_ROWS:
		var row: PackedInt32Array = PackedInt32Array()
		var t: float = float(row_index) / float(CURTAIN_ROWS - 1)
		for column: int in CURTAIN_COLUMNS:
			var u: float = float(column) / float(CURTAIN_COLUMNS - 1)
			var angle: float = deg_to_rad(lerpf(-101.0, 101.0, u))
			var side: float = absf(sin(angle))
			var lock_phase: float = u * PI * float(CURTAIN_LOCKS)

			# Start exactly on the cap's lower edge. The first pass started at a guessed
			# nape point, which left a step and made the long hair look like a cape laid
			# over the back. Matching the edge makes the cap and curtain one surface.
			var cap_azimuth: float = PI - absf(angle)
			var edge: float = _cap_edge(cap_azimuth)
			var top_x: float = CAP_RADII.x * sin(edge) * sin(angle)
			var top_y: float = CAP_CENTRE.y + CAP_RADII.y * cos(edge)
			var top_z: float = CAP_CENTRE.z - CAP_RADII.z * sin(edge) * cos(angle)

			# Fall close to the back of the head, then taper inward at the shoulders.
			# Scalloped lock tips and a shallow ridge keep the silhouette reading as hair
			# instead of one flat black rectangle.
			var bottom_x: float = sin(angle) * 0.00500
			var bottom_z: float = -0.00445 + 0.00355 * side
			var scallop: float = 0.00085 * (1.0 - absf(sin(lock_phase)))
			var bottom_y: float = CURTAIN_BOTTOM + 0.00155 * side + scallop
			var bulge: float = sin(t * PI) * 0.00022
			var ridge: float = sin(lock_phase + 0.8) * 0.00018 * t
			# A shallow centre part, aligned with the middle lock gap, breaks the flat
			# back panel into two readable curtains of hair.
			var part: float = exp(-pow((u - 0.5) / 0.030, 2.0)) * smoothstep(0.0, 0.18, t)
			var point: Vector3 = Vector3(
				lerpf(top_x, bottom_x, t),
				lerpf(top_y, bottom_y, t),
				lerpf(top_z, bottom_z, t) - bulge + ridge + 0.00036 * part
			)
			# The cap is a low-poly shell, so its flat faces sit slightly inside the
			# mathematical ellipsoid. Tuck the top of the curtain under the edge to
			# close the dotted hairline gap the faceting otherwise leaves.
			var seam_normal: Vector3 = _ellipsoid_normal(Vector3(top_x, top_y, top_z))
			point -= seam_normal * 0.00030 * (1.0 - smoothstep(0.0, 0.20, t))
			row.append(vertices.size())
			vertices.append(point)
			var outward: Vector3 = Vector3(sin(angle), 0.10, -cos(angle)).normalized()
			normals.append(outward)
			# Match the cap's dark edge at the seam and keep the curtain dark brown, so
			# the back reads as one head of hair instead of a cap with a light cape.
			var shade: float = clampf(
				0.97 - 0.03 * t + 0.03 * (0.5 + 0.5 * cos(lock_phase)) + 0.10 * part,
				0.0,
				1.0
			)
			colours.append(_hair_colour(shade))
		rows.append(row)

	for row: int in range(CURTAIN_ROWS - 1):
		for column: int in range(CURTAIN_COLUMNS - 1):
			var a: int = rows[row][column]
			var b: int = rows[row][column + 1]
			var c: int = rows[row + 1][column + 1]
			var d: int = rows[row + 1][column]
			indices.append(a)
			indices.append(b)
			indices.append(c)
			indices.append(a)
			indices.append(c)
			indices.append(d)


func _add_fringe(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array
) -> void:
	var top_row: PackedInt32Array = PackedInt32Array()
	var bottom_row: PackedInt32Array = PackedInt32Array()
	for column: int in FRINGE_COLUMNS:
		var u: float = float(column) / float(FRINGE_COLUMNS - 1)
		var angle: float = deg_to_rad(lerpf(-58.0, 58.0, u))
		var edge: float = _cap_edge(angle)
		var top_theta: float = edge * 0.97
		var top: Vector3 = CAP_CENTRE + Vector3(
			CAP_RADII.x * sin(top_theta) * sin(angle),
			CAP_RADII.y * cos(top_theta),
			CAP_RADII.z * sin(top_theta) * cos(angle)
		)
		top += _ellipsoid_normal(top) * 0.00006
		top_row.append(vertices.size())
		vertices.append(top)
		normals.append(Vector3(sin(angle) * 0.35, 0.55, 0.85).normalized())
		colours.append(HAIR_LIGHT)

		# A soft side-swept edge: lowest just left of centre, higher at the temples so
		# the eyes and brows stay clear.
		var sweep: float = float(column) / float(FRINGE_COLUMNS - 1)
		var length: float = lerpf(0.00115, 0.00050, sweep)
		var bottom: Vector3 = top + Vector3(
			sin(angle) * 0.00020,
			-length,
			0.00028
		)
		bottom_row.append(vertices.size())
		vertices.append(bottom)
		normals.append(Vector3(sin(angle) * 0.25, 0.35, 0.90).normalized())
		colours.append(HAIR_DARK)

	for column: int in range(FRINGE_COLUMNS - 1):
		var a: int = top_row[column]
		var b: int = top_row[column + 1]
		var c: int = bottom_row[column + 1]
		var d: int = bottom_row[column]
		indices.append(a)
		indices.append(b)
		indices.append(c)
		indices.append(a)
		indices.append(c)
		indices.append(d)


func _cap_edge(azimuth: float) -> float:
	var facing: float = cos(azimuth)
	# Keep the hairline high across the whole front quadrant. The earlier cosine blend
	# dropped the cap edge to eyebrow height only 45 degrees off centre, so the cap
	# visually covered one eye even after the painted fringe was removed.
	if facing >= 0.342:
		return FRONT_EDGE
	if facing >= 0.0:
		return lerpf(SIDE_EDGE, FRONT_EDGE, facing / 0.342)
	return lerpf(SIDE_EDGE, BACK_EDGE, -facing)


func _ellipsoid_normal(point: Vector3) -> Vector3:
	var offset: Vector3 = point - CAP_CENTRE
	return Vector3(
		offset.x / (CAP_RADII.x * CAP_RADII.x),
		offset.y / (CAP_RADII.y * CAP_RADII.y),
		offset.z / (CAP_RADII.z * CAP_RADII.z)
	).normalized()


func _hair_colour(t: float) -> Color:
	return HAIR_LIGHT.lerp(HAIR_DARK, clampf(t, 0.0, 1.0))
