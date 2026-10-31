class_name ImprovedSchoolSkirt
extends Node3D
## PROPOSED DESIGN (isolated preview only - NOT wired into production).
##
## A polished low-poly pleated school skirt for the shared Kenney characterMedium rig.
## It is a drop-in replacement for `GirlSkirt`: it attaches to the Hips bone through the
## same `BoneAttachment3D` that Player3D already creates, so it inherits the skeleton's
## internal scale exactly the same way and needs NO second scale compensation.
##
## Design goals (see the review task):
##  - Fitted waistband that sits over the top of the pleats at the natural waist.
##  - A gentle, believable A-line: hem slightly wider than the waist, flaring more toward
##    the hem (a mild ease) so it never reads as a straight cone or a boxy curtain.
##  - Real geometric pleats: a triangle-wave cross section gives alternating raised (peak)
##    and recessed (valley) folds, evenly distributed, that open up toward the hem.
##  - Flat, per-face shading so each pleat facet catches the light differently. A subtle
##    baked directional term reinforces the folds; the material stays matte (not glossy).
##  - A small folded hem lip so the bottom edge reads as a finished hem, not paper-thin.
##
## Geometry is authored in the Hips bone's local units (real metres / 45, the measured
## skeleton scale). The base silhouette constants below are the VERIFIED values from the
## previous geometry fix and are deliberately unchanged; only the pleat, band and shading
## treatment is new.

## --- Base silhouette (verified correct, do not change) ------------------------
## Waist radius in Hips-local units; clears the measured pelvis (~0.0034).
const WAIST_RADIUS: float = 0.0042
## Natural-waist height above the Hips bone (~0.078 m world).
const WAIST_HEIGHT: float = 0.0017
## Waist to hem (~0.25 m world) - lands just above the knee.
const SKIRT_LENGTH: float = 0.0055

## --- New pleated treatment ----------------------------------------------------
## Fitted waistband height (~0.027 m world) - a distinct band above the pleats.
const WAISTBAND_HEIGHT: float = 0.0006
## The waistband sits just outside the pleat fabric so it reads as a band over it.
const WAISTBAND_RADIUS: float = WAIST_RADIUS * 1.03
## Gentle A-line: hem base radius / waist base radius. Kept modest on purpose.
const FLARE_RATIO: float = 1.3
## Number of pleats around the skirt. Each pleat is a peak + a valley sector.
const PLEATS: int = 14
## Pleats are stitched nearly flat at the waist and open toward the hem.
const PLEAT_DEPTH_TOP: float = 0.00012
const PLEAT_DEPTH_HEM: float = 0.0005
## Small inward-and-down fold at the hem so the edge has visible thickness.
const HEM_LIP: float = 0.00018
## Angular resolution = two sectors (peak slope + valley slope) per pleat.
const SECTORS: int = PLEATS * 2
## Vertical resolution of the A-line curve (enough for a gentle ease, still low-poly).
const RINGS: int = 5

## --- Matte navy palette with facet light/dark ---------------------------------
const NAVY_FACET_DARK: Color = Color(0.11, 0.16, 0.32)
const NAVY_FACET_LIGHT: Color = Color(0.23, 0.30, 0.50)
const NAVY_BAND: Color = Color(0.13, 0.18, 0.34)
const NAVY_HEM_UNDER: Color = Color(0.09, 0.13, 0.27)
## Fixed light direction used to bake a subtle facet term into the vertex colours so the
## pleats read even under flat ambient light. Matches the studio sun roughly.
const LIGHT_DIR: Vector3 = Vector3(-0.45, 0.62, 0.64)

var _mesh_instance: MeshInstance3D


func _ready() -> void:
	_build()


func _build() -> void:
	if _mesh_instance != null:
		return
	var mesh: ArrayMesh = _build_mesh()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	# The navy comes from `albedo_color` (the same way the production GirlSkirt gets its
	# colour). The light/dark pleat facets come from the FLAT per-face normals: each pleat
	# facet is coplanar and shares one normal, so the directional light steps brightness
	# across the folds. That keeps the material matte and renderer-independent.
	material.albedo_color = Color(0.16, 0.22, 0.42)  # school-uniform navy
	material.roughness = 0.88
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Rely on albedo + flat normals for shading, not on vertex colours as albedo.
	material.vertex_color_use_as_albedo = false
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "ImprovedSkirtMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = material
	add_child(_mesh_instance)


func _build_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()

	_add_pleated_body(verts, norms, cols, idx)
	_add_waistband(verts, norms, cols, idx)
	_add_hem_lip(verts, norms, cols, idx)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Pleated A-line body. t = 0 at the top (just under the waistband), t = 1 at the hem.
func _add_pleated_body(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array
) -> void:
	for ring in range(RINGS - 1):
		var t0: float = float(ring) / float(RINGS - 1)
		var t1: float = float(ring + 1) / float(RINGS - 1)
		for sector in SECTORS:
			var next_sector: int = (sector + 1) % SECTORS
			var p0: Vector3 = _sector_point(t0, sector)
			var p1: Vector3 = _sector_point(t0, next_sector)
			var p2: Vector3 = _sector_point(t1, next_sector)
			var p3: Vector3 = _sector_point(t1, sector)
			var mid_t: float = (t0 + t1) * 0.5
			_add_quad(verts, norms, cols, idx, p0, p1, p2, p3, Color.WHITE, mid_t, true)


## Position of a pleated cross-section point. The triangle-wave radius alternates a peak
## (+depth) and a valley (-depth) per sector, producing even vertical pleats.
func _sector_point(t: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	# Mild ease so the skirt stays fitted near the hip and flares a touch more at the hem.
	var flare_frac: float = pow(t, 1.25)
	var base: float = lerp(WAISTBAND_RADIUS * 0.985, WAISTBAND_RADIUS * FLARE_RATIO, flare_frac)
	var sign: float = 1.0 if (sector % 2 == 0) else -1.0
	var depth: float = lerp(PLEAT_DEPTH_TOP, PLEAT_DEPTH_HEM, t)
	var radius: float = base + sign * depth
	var y: float = WAIST_HEIGHT - SKIRT_LENGTH * t
	return Vector3(radius * sin(angle), y, radius * cos(angle))


## Fitted waistband: a smooth short band that tapers slightly inward as it rises, sitting
## just outside the top of the pleated fabric so the pleats appear to emerge from under it.
func _add_waistband(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array
) -> void:
	for sector in SECTORS:
		var next_sector: int = (sector + 1) % SECTORS
		var p0: Vector3 = _band_point(0.0, sector)
		var p1: Vector3 = _band_point(0.0, next_sector)
		var p2: Vector3 = _band_point(1.0, next_sector)
		var p3: Vector3 = _band_point(1.0, sector)
		_add_quad(verts, norms, cols, idx, p0, p1, p2, p3, NAVY_BAND, 0.0, false)


func _band_point(top: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var radius: float = lerp(WAISTBAND_RADIUS, WAISTBAND_RADIUS * 0.97, top)
	var y: float = WAIST_HEIGHT + WAISTBAND_HEIGHT * top
	return Vector3(radius * sin(angle), y, radius * cos(angle))


## A short hem lip: folds the bottom edge inward and slightly down so the hem reads as a
## finished, slightly thick edge rather than a single paper-thin ring.
func _add_hem_lip(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array
) -> void:
	for sector in SECTORS:
		var next_sector: int = (sector + 1) % SECTORS
		var p0: Vector3 = _sector_point(1.0, sector)
		var p1: Vector3 = _sector_point(1.0, next_sector)
		var p2: Vector3 = _hem_lip_point(next_sector)
		var p3: Vector3 = _hem_lip_point(sector)
		_add_quad(verts, norms, cols, idx, p0, p1, p2, p3, NAVY_HEM_UNDER, 1.0, false)


func _hem_lip_point(sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var base: float = WAISTBAND_RADIUS * FLARE_RATIO
	var sign: float = 1.0 if (sector % 2 == 0) else -1.0
	var radius: float = (base + sign * PLEAT_DEPTH_HEM) * 0.9
	var y: float = WAIST_HEIGHT - SKIRT_LENGTH - HEM_LIP
	return Vector3(radius * sin(angle), y, radius * cos(angle))


## Appends one flat-shaded quad. The face normal is oriented outward (away from the central
## axis) so lighting is consistent. When `use_facet` is true the vertex colour is derived
## from that normal to reveal the pleat facets; otherwise the supplied solid colour is used.
func _add_quad(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	base_col: Color,
	t: float,
	use_facet: bool
) -> void:
	var normal: Vector3 = (p1 - p0).cross(p3 - p0)
	if normal.length_squared() < 1e-12:
		normal = (p2 - p0).cross(p3 - p0)
	normal = normal.normalized()
	var centroid: Vector3 = (p0 + p1 + p2 + p3) * 0.25
	var radial: Vector3 = Vector3(centroid.x, 0.0, centroid.z)
	if radial.length_squared() > 1e-9 and normal.dot(radial) < 0.0:
		normal = -normal

	var col: Color = base_col
	if use_facet:
		col = _facet_color(t, normal)

	var base: int = verts.size()
	verts.append(p0)
	verts.append(p1)
	verts.append(p2)
	verts.append(p3)
	for i in 4:
		norms.append(normal)
		cols.append(col)
	idx.append(base + 0)
	idx.append(base + 1)
	idx.append(base + 2)
	idx.append(base + 0)
	idx.append(base + 2)
	idx.append(base + 3)


## Subtle baked facet shading: blends between the dark and light navy by how much the face
## normal agrees with the fixed light direction, then adds a very slight darkening toward
## the hem. Kept gentle so it reads as light on folds, not a muddy gradient.
func _facet_color(t: float, normal: Vector3) -> Color:
	var lit: float = clamp(0.5 + 0.5 * normal.dot(LIGHT_DIR.normalized()), 0.0, 1.0)
	var col: Color = NAVY_FACET_DARK.lerp(NAVY_FACET_LIGHT, lit)
	var hem_darken: Color = Color(col.r * 0.9, col.g * 0.9, col.b * 0.93)
	return col.lerp(hem_darken, t * 0.3)
