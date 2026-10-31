class_name GirlSkirt
extends Node3D
## Girl-only 3D school skirt layer, attached to the Kenney rig's Hips bone by Player3D.
## The skirt is a separate low-poly mesh that adds a pleated school skirt to the girl
## character while the boy keeps the original Kenney mesh with no extra geometry.
##
## Geometry is deliberately authored in the Hips bone's local units. The imported
## Kenney skeleton carries an internal scale (measured 45x uniform on this rig), and a
## BoneAttachment3D inherits it, so every world-metre number below is divided by that
## verified 45x scale exactly once, in `_l()`. There is no second scale compensation.
##
## Fit provenance (measured 2026-10-29 on the real production Girl avatar through
## `VillageWorld.configure_avatar`, bind-pose, arm-excluded, Skin-bind-translated): the
## Hips bone sits at world y=+0.559 m; the natural waist is +0.110 m above it with a body
## radius of 0.107 m; the pelvis widens to 0.177 m at -0.050 m; the mid-thigh cross
## section is 0.153 m at -0.091 m (mid-thigh = midpoint of the hip joint and knee); the
## knee is at -0.208 m. The design was approved in the isolated preview documented in
## `build/_inspect/school_skirt_final/` (18 screenshots, studio + real village at the
## shipped production camera).
##
## Design: 12 real geometric pleats (24-sector triangle wave) with flat per-face normals
## so each facet is a clean light/dark step under any scene light; a smooth waistband
## with a closed top annulus (the inner edge stays inside the torso, so the high-angle
## gameplay camera never sees through the waist); a gentle A-line whose hem is never
## narrower than the hips and adds at most ~15% beyond them; a small folded hem lip; and
## one consistent matte navy driven by scene lighting, with vertex colours used only as
## subtle per-facet multipliers (never a vertical gradient).
##
## Every ring sits at a constant height and nothing is parameterised by angle, so there
## is no spiral seam, no jagged edge and no broken triangle.

## --- Scale convention -----------------------------------------------------------
## Verified uniform scale of the Hips BoneAttachment3D on this rig: Hips-bone-local
## units per world metre. Measured, never assumed; do not "correct" it again.
const SCALE_BONE_UNITS: float = 45.0

## --- Pleat structure ------------------------------------------------------------
const PLEATS: int = 12
## Two angular sectors per pleat: one peak column, one valley column.
const SECTORS: int = PLEATS * 2

## --- Measured fit (world metres; heights are signed metres above the Hips bone) ---
const WAIST_H: float = 0.110
const WAIST_R: float = 0.107
const HIP_H: float = -0.050
const HIP_R: float = 0.177
const MID_H: float = -0.070
const MID_R: float = 0.177
const HEM_H: float = -0.091
const HEM_R: float = 0.153

## --- Waistband (world metres) ---------------------------------------------------
## Height of the band above the natural waist (~3.2 cm: a few px at gameplay distance,
## clearly readable in close views).
const BAND_HEIGHT: float = 0.032
## How far the band stands proud of the stitched pleat tops so it reads as a belt over
## the fabric instead of z-fighting with it.
const BAND_PROUD: float = 0.003
## The band tapers very slightly inward as it rises (a fitted waist, not a pipe).
const BAND_TAPER: float = 0.002
## The top annulus closes the skirt at the axis (buried inside the torso) so the
## high-angle gameplay camera never sees through the waist opening.
const BAND_TOP_INSET: float = 0.80
const BAND_TOP_LIFT: float = 0.0015

## --- Fit clearances (world metres) ----------------------------------------------
## Distance kept between the body surface and the closest (valley) fabric at each ring.
## Small at the waist (fabric follows the blouse), a touch larger lower down.
const EASE_WAIST: float = 0.007
const EASE_HIP: float = 0.009
const EASE_MID: float = 0.011
const EASE_HEM: float = 0.012

## --- Silhouette -----------------------------------------------------------------
## Guaranteed hem-peak / waist-peak ratio: a gentle A-line the eye can read, nowhere
## near a cone. Real flare may be slightly larger when hip or thigh clearance demands it.
const FLARE_RATIO: float = 1.35
## The hem may never be narrower than the hips (keeps the A-line through the hip zone).
const HIP_TO_HEM_MIN: float = 1.02

## --- Pleat depth (world metres, half peak-to-valley) ----------------------------
## Pleats are stitched flat under the band (2 mm), then open: ~1.1 cm over the hips,
## ~1.5 cm mid-skirt, ~1.9 cm at the hem - steep enough for a readable light/dark step,
## wide enough that each facet stays several pixels across at gameplay distance.
const DEPTH_TOP: float = 0.002
const DEPTH_HIP: float = 0.011
const DEPTH_MID: float = 0.015
const DEPTH_HEM: float = 0.019

## --- Hem lip (world metres) ------------------------------------------------------
const HEM_LIP: float = 0.004
const HEM_LIP_INSET: float = 0.86

## --- Material --------------------------------------------------------------------
const NAVY: Color = Color(0.15, 0.21, 0.41)
## Subtle per-facet multipliers (multiply the navy; never a vertical gradient).
const TINT_PEAK: Color = Color(1.0, 1.0, 1.0)
const TINT_VALLEY: Color = Color(0.84, 0.85, 0.89)
const TINT_BAND: Color = Color(0.90, 0.91, 0.95)
const TINT_CAP: Color = Color(0.87, 0.88, 0.92)
const TINT_LIP: Color = Color(0.78, 0.79, 0.84)

## --- Degenerate-quad guard (Squared length in Hips-LOCAL units) -----------------
## Geometry here is in bone-local units (~1e-3 m per unit after the 45x division), so a
## legitimate SMALL quad - the 3.2 cm waistband, the 1.5 mm cap lift, the 4 mm lip
## fold - has a squared cross-product length of only ~1e-13. An absolute epsilon of
## 1e-12 (tuned for world-metre geometry) silently swallowed every one of them, leaving
## only the tallest waist-to-hip band on the mesh. True zero-area quads produce squared
## lengths near 0 or ~1e-30, so 1e-24 rejects exactly those and nothing else.
const DEGENERATE_EPSILON_SQ: float = 1e-24

var _mesh_instance: MeshInstance3D

func _ready() -> void:
	_build()

func _build() -> void:
	if _mesh_instance != null:
		return
	var mesh: ArrayMesh = _build_mesh()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = NAVY
	# Vertex colours are only subtle facet/band multipliers on top of the navy albedo.
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "SkirtMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = material
	add_child(_mesh_instance)

## World metres -> Hips-local units via the verified 45x scale. The ONE conversion in
## this file; every constant above stays in metres so the fit remains readable.
func _l(metres: float) -> float:
	return metres / SCALE_BONE_UNITS

func _build_mesh() -> ArrayMesh:
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	# --- Resolve the four pleated rings in world metres --------------------------
	var waist_valley: float = WAIST_R + EASE_WAIST
	var hip_valley: float = HIP_R + EASE_HIP
	var mid_valley: float = MID_R + EASE_MID
	var hem_valley: float = HEM_R + EASE_HEM
	var waist_peak: float = waist_valley + 2.0 * DEPTH_TOP
	var hip_peak: float = hip_valley + 2.0 * DEPTH_HIP
	var mid_peak: float = mid_valley + 2.0 * DEPTH_MID
	var hem_peak: float = hem_valley + 2.0 * DEPTH_HEM

	# Gentle A-line: the hem silhouette is visibly wider than the waist and never
	# narrower than the hips, while thigh clearance still wins if the body is wider.
	hem_peak = maxf(hem_peak, waist_peak * FLARE_RATIO)
	hem_peak = maxf(hem_peak, hip_peak * HIP_TO_HEM_MIN)
	hem_valley = hem_peak - 2.0 * DEPTH_HEM
	if hem_valley < HEM_R + EASE_HEM:
		hem_valley = HEM_R + EASE_HEM
		hem_peak = hem_valley + 2.0 * DEPTH_HEM

	var rings: Array = [
		{"h": WAIST_H, "v": waist_valley, "p": waist_peak},
		{"h": HIP_H, "v": hip_valley, "p": hip_peak},
		{"h": MID_H, "v": mid_valley, "p": mid_peak},
		{"h": HEM_H, "v": hem_valley, "p": hem_peak},
	]

	_add_pleated_body(vertices, normals, colours, indices, rings)
	_add_waistband(vertices, normals, colours, indices, waist_peak + BAND_PROUD)
	_add_band_cap(vertices, normals, colours, indices, waist_peak + BAND_PROUD)
	_add_hem_lip(vertices, normals, colours, indices, hem_valley, hem_peak)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Pleated A-line body between the four rings. Each column of sectors is either a peak
## (even sector) or a valley (odd sector), so the triangle wave is even around the full
## circumference and nothing varies with height except the ring radii - no spiralling.
func _add_pleated_body(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	rings: Array
) -> void:
	for ring: int in range(rings.size() - 1):
		var top: Dictionary = rings[ring]
		var bottom: Dictionary = rings[ring + 1]
		for sector: int in SECTORS:
			var next: int = (sector + 1) % SECTORS
			var p0: Vector3 = _ring_point(float(top["h"]), float(top["v"]), float(top["p"]), sector)
			var p1: Vector3 = _ring_point(float(top["h"]), float(top["v"]), float(top["p"]), next)
			var p2: Vector3 = _ring_point(float(bottom["h"]), float(bottom["v"]), float(bottom["p"]), next)
			var p3: Vector3 = _ring_point(float(bottom["h"]), float(bottom["v"]), float(bottom["p"]), sector)
			var c0: Color = TINT_PEAK if sector % 2 == 0 else TINT_VALLEY
			var c1: Color = TINT_PEAK if next % 2 == 0 else TINT_VALLEY
			_quad(vertices, normals, colours, indices, p0, p1, p2, p3, c0, c1, c1, c0, _radial_hint(p0, p1, p2, p3))

## A point on a pleated ring: even sectors sit at the peak radius, odd ones at the
## valley radius (triangle wave). Heights and radii arrive in world metres.
func _ring_point(height: float, valley: float, peak: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var radius: float = peak if sector % 2 == 0 else valley
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))

## Smooth band over the stitched pleat tops: one continuous ring, no zigzag, slightly
## darker than the fabric so it reads as a separate waistband.
func _add_waistband(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	band_r: float
) -> void:
	var bottom_y: float = WAIST_H
	var top_y: float = WAIST_H + BAND_HEIGHT
	var top_r: float = band_r - BAND_TAPER
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _band_point(bottom_y, band_r, sector)
		var p1: Vector3 = _band_point(bottom_y, band_r, next)
		var p2: Vector3 = _band_point(top_y, top_r, next)
		var p3: Vector3 = _band_point(top_y, top_r, sector)
		_quad(vertices, normals, colours, indices, p0, p1, p2, p3, TINT_BAND, TINT_BAND, TINT_BAND, TINT_BAND, _radial_hint(p0, p1, p2, p3))

func _band_point(height: float, radius: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))

## Closed top annulus. The inner edge (80% of the band radius) stays inside the torso,
## so the high-angle gameplay camera sees fabric, never a hole into the skirt interior.
func _add_band_cap(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	band_r: float
) -> void:
	var cap_y: float = WAIST_H + BAND_HEIGHT
	var lift_y: float = cap_y + BAND_TOP_LIFT
	var inner_r: float = (band_r - BAND_TAPER) * BAND_TOP_INSET
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _band_point(cap_y, band_r - BAND_TAPER, sector)
		var p1: Vector3 = _band_point(cap_y, band_r - BAND_TAPER, next)
		var p2: Vector3 = _band_point(lift_y, inner_r, next)
		var p3: Vector3 = _band_point(lift_y, inner_r, sector)
		_quad(vertices, normals, colours, indices, p0, p1, p2, p3, TINT_CAP, TINT_CAP, TINT_CAP, TINT_CAP, Vector3.UP)

## Folded hem: the bottom edge tucks inward and down so the skirt ends on a finished,
## slightly thick edge instead of a paper-thin ring. Follows the pleat wave (inset),
## keeping the hem even all the way around.
func _add_hem_lip(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	hem_valley: float,
	hem_peak: float
) -> void:
	var lip_y: float = HEM_H - HEM_LIP
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _ring_point(HEM_H, hem_valley, hem_peak, sector)
		var p1: Vector3 = _ring_point(HEM_H, hem_valley, hem_peak, next)
		var p2: Vector3 = _inset_lip_point(lip_y, hem_valley, hem_peak, next)
		var p3: Vector3 = _inset_lip_point(lip_y, hem_valley, hem_peak, sector)
		_quad(vertices, normals, colours, indices, p0, p1, p2, p3, TINT_LIP, TINT_LIP, TINT_LIP, TINT_LIP, _radial_hint(p0, p1, p2, p3))

func _inset_lip_point(height: float, valley: float, peak: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var radius: float = peak if sector % 2 == 0 else valley
	var r: float = _l(radius * HEM_LIP_INSET)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))

## Outward radial direction at a quad's centroid; the normal hint so every side wall
## shades outward regardless of vertex order.
func _radial_hint(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> Vector3:
	var centroid: Vector3 = (p0 + p1 + p2 + p3) * 0.25
	var radial: Vector3 = Vector3(centroid.x, 0.0, centroid.z)
	if radial.length_squared() < 1e-12:
		return Vector3.UP
	return radial.normalized()

## Appends one flat-shaded quad. All four corners share ONE face normal (low-poly facet),
## oriented toward `hint` so lighting is consistent around the skirt. Corner colours are
## per-vertex multipliers on the navy albedo (peak/valley ramp across the facet).
func _quad(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	hint: Vector3
) -> void:
	var normal: Vector3 = (p1 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		normal = (p2 - p0).cross(p3 - p0)
	if normal.length_squared() < DEGENERATE_EPSILON_SQ:
		return  # degenerate: skip rather than emit a broken triangle
	normal = normal.normalized()
	if normal.dot(hint) < 0.0:
		normal = -normal

	var base: int = vertices.size()
	vertices.append(p0)
	vertices.append(p1)
	vertices.append(p2)
	vertices.append(p3)
	for slot: int in 4:
		normals.append(normal)
	colours.append(c0)
	colours.append(c1)
	colours.append(c2)
	colours.append(c3)
	indices.append(base + 0)
	indices.append(base + 1)
	indices.append(base + 2)
	indices.append(base + 0)
	indices.append(base + 2)
	indices.append(base + 3)
