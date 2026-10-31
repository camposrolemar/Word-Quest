class_name FinalSchoolSkirt
extends Node3D
## PROPOSED FINAL DESIGN - isolated preview only, NOT wired into production.
##
## A polished low-poly pleated school skirt for the shared Kenney characterMedium rig,
## replacing `GirlSkirt` on the very same Hips BoneAttachment3D so it inherits the
## skeleton's internal scale exactly like the production skirt and needs NO second scale
## compensation.
##
## What this design fixes relative to the previous passes:
##   * FIT IS MEASURED, not assumed. `configure()` receives the natural-waist, pelvis,
##     mid-thigh heights and body cross-section radii measured from the real avatar by
##     SkirtFitMeasure, in world metres, plus the live attachment scale. Every clearance
##     below is derived from those numbers.
##   * Real geometric pleats: 12 pleats (24 facets) as a triangle-wave cross-section with
##     alternating raised (peak) and recessed (valley) folds, stitched nearly flat under
##     the waistband and opening toward the hem. Per-face flat normals make each facet a
##     clean light/dark step under any scene light - readable at gameplay distance.
##   * Waistband: a smooth continuous band over the stitched pleat tops, with a closed top
##     annulus so a camera looking down from the gameplay angle can never see inside the
##     skirt. Slightly darker tint keeps it visually distinct from the pleated fabric.
##   * Hem: a small inset lip for a finished edge, even all the way around (all rings sit
##     at constant heights; nothing is parameterised by angle).
##   * Material: one consistent matte school-uniform navy driven by `albedo_color`.
##     Vertex colours act only as subtle per-facet multipliers (peak/valley/band/lip),
##     never as a vertical gradient.
##
## Geometry is authored in Hips-bone-local units: every world-metre input is divided by
## the measured attachment scale inside this script (`bone_scale`). Nothing here applies a
## global correction or hard-coded 45x factor - the scale comes from the live rig.

## --- Pleat structure -----------------------------------------------------------
const PLEATS: int = 12
## Two angular sectors per pleat: one peak column, one valley column.
const SECTORS: int = PLEATS * 2

## --- Waistband (world metres) --------------------------------------------------
## Height of the band above the natural waist (~3.2 cm: 3-4 px at gameplay distance,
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

## --- Fit clearances (world metres) ---------------------------------------------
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
## ~1.5 cm mid-skirt, ~1.9 cm at the hem. At the hem that is roughly a 38 degree facet
## slope - the same fold steepness that read well up close, but with fewer, wider pleats
## so each facet stays several pixels wide at gameplay distance.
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

## Fallback fit used only when configure() was never called: the previously verified
## proportions restated in world metres at the measured rig scale. The preview harness
## always calls configure() with live measurements, so this path is defensive only.
const FALLBACK_WAIST_H: float = 0.078
const FALLBACK_WAIST_R: float = 0.155
const FALLBACK_HIP_R: float = 0.168
const FALLBACK_MID_H: float = -0.050
const FALLBACK_MID_R: float = 0.160
const FALLBACK_HEM_H: float = -0.100
const FALLBACK_HEM_R: float = 0.150
const FALLBACK_BONE_SCALE: float = 45.0

## Measured fit, world metres (heights are signed metres above the Hips bone).
var _fit: Dictionary = {}
## The resolved design numbers of the last build, in world metres, for the harness report.
var last_design: Dictionary = {}
var _mesh_instance: MeshInstance3D


## Must be called BEFORE the node enters the tree (before _ready builds the mesh).
## All lengths are world metres; bone_scale is the measured Hips attachment scale.
func configure(
	waist_h: float,
	waist_r: float,
	hip_h: float,
	hip_r: float,
	mid_h: float,
	mid_r: float,
	hem_h: float,
	hem_r: float,
	bone_scale: float
) -> void:
	if _mesh_instance != null:
		push_warning("FinalSchoolSkirt: configure() after build is ignored.")
		return
	if bone_scale <= 0.001:
		push_error("FinalSchoolSkirt: refusing degenerate bone scale %.4f" % bone_scale)
		return
	_fit = {
		"waist_h": waist_h,
		"waist_r": waist_r,
		"hip_h": hip_h,
		"hip_r": hip_r,
		"mid_h": mid_h,
		"mid_r": mid_r,
		"hem_h": hem_h,
		"hem_r": hem_r,
		"bone_scale": bone_scale,
	}


func _ready() -> void:
	_build()


func _build() -> void:
	if _mesh_instance != null:
		return
	if _fit.is_empty():
		_fit = _fallback_fit()
	var mesh: ArrayMesh = _build_mesh()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = NAVY
	# Vertex colours are only subtle facet/band multipliers on top of the navy albedo.
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.92
	material.metallic = 0.0
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "FinalSkirtMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.material_override = material
	add_child(_mesh_instance)


func _fallback_fit() -> Dictionary:
	return {
		"waist_h": FALLBACK_WAIST_H,
		"waist_r": FALLBACK_WAIST_R,
		"hip_h": 0.0,
		"hip_r": FALLBACK_HIP_R,
		"mid_h": FALLBACK_MID_H,
		"mid_r": FALLBACK_MID_R,
		"hem_h": FALLBACK_HEM_H,
		"hem_r": FALLBACK_HEM_R,
		"bone_scale": FALLBACK_BONE_SCALE,
	}


## World metres -> Hips-local units using the measured attachment scale.
func _l(metres: float) -> float:
	return metres / float(_fit["bone_scale"])


func _build_mesh() -> ArrayMesh:
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()
	var cols: PackedColorArray = PackedColorArray()
	var idx: PackedInt32Array = PackedInt32Array()

	# --- Resolve the four pleated rings in world metres -------------------------
	var waist_valley: float = float(_fit["waist_r"]) + EASE_WAIST
	var hip_valley: float = float(_fit["hip_r"]) + EASE_HIP
	var mid_valley: float = float(_fit["mid_r"]) + EASE_MID
	var hem_valley: float = float(_fit["hem_r"]) + EASE_HEM
	var waist_peak: float = waist_valley + 2.0 * DEPTH_TOP
	var hip_peak: float = hip_valley + 2.0 * DEPTH_HIP
	var mid_peak: float = mid_valley + 2.0 * DEPTH_MID
	var hem_peak: float = hem_valley + 2.0 * DEPTH_HEM

	# Gentle A-line: the hem silhouette is visibly wider than the waist and never
	# narrower than the hips, while thigh clearance still wins if the body is wider.
	hem_peak = maxf(hem_peak, waist_peak * FLARE_RATIO)
	hem_peak = maxf(hem_peak, hip_peak * HIP_TO_HEM_MIN)
	hem_valley = hem_peak - 2.0 * DEPTH_HEM
	if hem_valley < float(_fit["hem_r"]) + EASE_HEM:
		hem_valley = float(_fit["hem_r"]) + EASE_HEM
		hem_peak = hem_valley + 2.0 * DEPTH_HEM

	last_design = {
		"waist_valley": waist_valley,
		"waist_peak": waist_peak,
		"hip_peak": hip_peak,
		"hem_valley": hem_valley,
		"hem_peak": hem_peak,
		"flare": hem_peak / maxf(waist_peak, 0.0001),
		"band_r": waist_peak + BAND_PROUD,
	}

	var rings: Array = [
		{"h": float(_fit["waist_h"]), "v": waist_valley, "p": waist_peak},
		{"h": float(_fit["hip_h"]), "v": hip_valley, "p": hip_peak},
		{"h": float(_fit["mid_h"]), "v": mid_valley, "p": mid_peak},
		{"h": float(_fit["hem_h"]), "v": hem_valley, "p": hem_peak},
	]

	_add_pleated_body(verts, norms, cols, idx, rings)
	_add_waistband(verts, norms, cols, idx, waist_peak + BAND_PROUD)
	_add_band_cap(verts, norms, cols, idx, waist_peak + BAND_PROUD)
	_add_hem_lip(verts, norms, cols, idx, hem_valley, hem_peak)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	print(
		"final_skirt: scale=%.2f  waist r=%.3f m @ %+.3f  hem peak r=%.3f m @ %+.3f  flare=%.2f  band r=%.3f  pleats=%d" % [
			float(_fit["bone_scale"]),
			waist_peak, float(_fit["waist_h"]),
			hem_peak, float(_fit["hem_h"]),
			hem_peak / maxf(waist_peak, 0.0001),
			waist_peak + BAND_PROUD,
			PLEATS,
		]
	)
	return mesh


## Pleated A-line body between the four rings. Each column of sectors is either a peak
## (even sector) or a valley (odd sector), so the triangle wave is even around the full
## circumference and nothing varies with height except the ring radii - no spiralling.
func _add_pleated_body(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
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
			var c_peak: Color = TINT_PEAK
			var c_valley: Color = TINT_VALLEY
			var c0: Color = c_peak if sector % 2 == 0 else c_valley
			var c1: Color = c_peak if next % 2 == 0 else c_valley
			_quad(verts, norms, cols, idx, p0, p1, p2, p3, c0, c1, c1, c0, _radial_hint(p0, p1, p2, p3))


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
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
	band_r: float
) -> void:
	var bottom_y: float = float(_fit["waist_h"])
	var top_y: float = bottom_y + BAND_HEIGHT
	var top_r: float = band_r - BAND_TAPER
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _band_point(bottom_y, band_r, sector)
		var p1: Vector3 = _band_point(bottom_y, band_r, next)
		var p2: Vector3 = _band_point(top_y, top_r, next)
		var p3: Vector3 = _band_point(top_y, top_r, sector)
		_quad(verts, norms, cols, idx, p0, p1, p2, p3, TINT_BAND, TINT_BAND, TINT_BAND, TINT_BAND, _radial_hint(p0, p1, p2, p3))


func _band_point(height: float, radius: float, sector: int) -> Vector3:
	var angle: float = TAU * float(sector) / float(SECTORS)
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))


## Closed top annulus. The inner edge (80% of the band radius) stays inside the torso,
## so the high-angle gameplay camera sees fabric, never a hole into the skirt interior.
func _add_band_cap(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
	band_r: float
) -> void:
	var cap_y: float = float(_fit["waist_h"]) + BAND_HEIGHT
	var lift_y: float = cap_y + BAND_TOP_LIFT
	var inner_r: float = (band_r - BAND_TAPER) * BAND_TOP_INSET
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _band_point(cap_y, band_r - BAND_TAPER, sector)
		var p1: Vector3 = _band_point(cap_y, band_r - BAND_TAPER, next)
		var p2: Vector3 = _band_point(lift_y, inner_r, next)
		var p3: Vector3 = _band_point(lift_y, inner_r, sector)
		_quad(verts, norms, cols, idx, p0, p1, p2, p3, TINT_CAP, TINT_CAP, TINT_CAP, TINT_CAP, Vector3.UP)


## Folded hem: the bottom edge tucks inward and down so the skirt ends on a finished,
## slightly thick edge instead of a paper-thin ring. Follows the pleat wave (inset),
## keeping the hem even all the way around.
func _add_hem_lip(
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
	hem_valley: float,
	hem_peak: float
) -> void:
	var lip_y: float = float(_fit["hem_h"]) - HEM_LIP
	for sector: int in SECTORS:
		var next: int = (sector + 1) % SECTORS
		var p0: Vector3 = _ring_point(float(_fit["hem_h"]), hem_valley, hem_peak, sector)
		var p1: Vector3 = _ring_point(float(_fit["hem_h"]), hem_valley, hem_peak, next)
		var p2: Vector3 = _inset_lip_point(lip_y, hem_valley, hem_peak, next)
		var p3: Vector3 = _inset_lip_point(lip_y, hem_valley, hem_peak, sector)
		_quad(verts, norms, cols, idx, p0, p1, p2, p3, TINT_LIP, TINT_LIP, TINT_LIP, TINT_LIP, _radial_hint(p0, p1, p2, p3))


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
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	cols: PackedColorArray,
	idx: PackedInt32Array,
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
	if normal.length_squared() < 1e-12:
		normal = (p2 - p0).cross(p3 - p0)
	if normal.length_squared() < 1e-12:
		return  # degenerate: skip rather than emit a broken triangle
	normal = normal.normalized()
	if normal.dot(hint) < 0.0:
		normal = -normal

	var base: int = verts.size()
	verts.append(p0)
	verts.append(p1)
	verts.append(p2)
	verts.append(p3)
	for slot: int in 4:
		norms.append(normal)
	cols.append(c0)
	cols.append(c1)
	cols.append(c2)
	cols.append(c3)
	idx.append(base + 0)
	idx.append(base + 1)
	idx.append(base + 2)
	idx.append(base + 0)
	idx.append(base + 2)
	idx.append(base + 3)
