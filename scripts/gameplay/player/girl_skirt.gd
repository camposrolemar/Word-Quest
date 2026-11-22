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
## Hips bone sits at world y=+0.559 m; the natural waist is +0.110 m above it; the pelvis
## widens to 0.177 m at -0.050 m; the knee is at -0.208 m.
##
## Coverage provenance (2026-11-09, Proposal C3): the painted navy shorts on the body
## atlas reach -0.1152 m in bind and -0.1674 m during the Jump tuck, so a hem above
## -0.1674 m leaves them visible. This skirt's lowest fabric is -0.1742 m - 6.8 mm below
## the worst shorts texel and still 3.4 cm above the knee, above the white knee socks -
## in Idle, Walk, Run and Jump.
##
## Design history: 10 knife pleats on a monotone A-line were approved as Design B on
## 2026-11-14, and the soft-fold revision below was approved the same day after the
## `scripts/preview/girl_skirt_refine/` before/after comparison:
##
##   * (P4) 8 fold samples per pleat instead of 5 - insets 0 / 0.02 / 0.04 / 0.07 / 0.18 /
##     0.42 / 0.70 / 0.95 - so the depth turns over five facets instead of two. Superseded
##     by the 14-column cross-section below.
##   * (2026-11-15, approved P4) the tuck holds its deepest radius over 10 % of the
##     pleat instead of 4 %, so the return turns over a facet three times as wide: a
##     fold, not a near-vertical wall.
##   * (P4) a half-pleat phase, so the front centre is the middle of a flat panel and
##     the two creases nearest it sit symmetrically at +-18 deg. Before this the sharp
##     return edge landed exactly on the front centre, which is what made the centre
##     read as disconnected from the left and right panels.
##   * (P4) equal pleat depths: the per-pleat depth wave is gone, so all ten pleats are
##     identical and every pleat extension matches across the skirt.
##   * a 3.4 %-of-a-pleat crease sway from waist to hem, so the knife edges lean very
##     slightly instead of running dead parallel.
##   * (P4) the six approved profile anchors are resampled every 15 mm through a
##     shape-preserving cubic (Fritsch-Carlson, so it can never overshoot the approved
##     radii). The six-row linear profile hinged at the hip ring - a 2.6x slope collapse
##     on one facet boundary - and that hinge was the horizontal shading break across
##     the front and sides.
##   * a periodic cosine hem drop: full depth at the crease, minimum at the middle of the
##     panel. The old drop was proportional to the pleat inset and snapped back to zero
##     across each pleat seam - a 3.3 mm cliff, ten times around the skirt, which read as
##     a serrated hemline. The seam step is now 0.06 mm and the largest neighbour step
##     1.86 mm, part of one continuous curve.
##   * a thinner hem roll: 0.6 mm proud lip instead of 1.3 mm, a gentler tuck and a 10 %
##     inward underside, so the edge reads as a rounded hem rather than a bright serration.
##   * the waistband is the skirt's own pleated fabric: no separate raised smooth ring, no
##     second tint, and the top is closed by the pleated row itself. The top centimetre
##     tapers 2 mm inward so it tucks completely under the blouse hem.
##
## 2026-11-15, approved P5 "fuller + softer": the read-only comparison in
## `scripts/preview/girl_skirt_slim/width_options_capture.gd` measured the P4 pleats and
## found the real cause of the angular front/side reading - not the width, which was only
## 1.9x waist to hem, but the fact that two facets carried the whole fold, turning 71 deg
## and 53 deg where the panel facets turn 6-12 deg. The half-pleat phase was measured and
## cleared: the front centre already sits mid-panel with the creases at +-18 deg. Option C
## was approved and is implemented here:
##
##   * 14 fold columns instead of 8, sampled from a shape-preserving cubic through the SAME
##     inset landmarks (0 / 0.02 / 0.04 / 0.07 / 0.18 / 0.42 at 0.72, 0.58 at 0.76, back to
##     0 at the seam), with zero tangent at both ends. The fold therefore closes on a
##     rounded ridge and the return to the peak takes 24 % of the pleat instead of 10 %.
##     Facet turn: worst 73.7 -> 49.8 deg, mean 16.7 -> 7.7 deg, facets over 30 deg 370 ->
##     160. Cost: 2x the skirt triangles (the body is the only thing that changed).
##   * +7 % A-line width below the band: every anchor peak except the waistband one grows
##     7 %, so the hem widens 2.4 cm and the waist tuck keeps its fitted radius. Hem to
##     waist width ratio 1.88 -> 2.01, still a balanced A-line, not a bell.
##   * the pleat DEPTH constants are unchanged; `FOLD_DEPTH_SCALE` below only re-normalises
##     them for the smoothed curve, which no longer reaches inset 1.0, so the fold depth and
##     the valley radii are the approved P4 ones and not a deeper, darker fold.
##   * the half-pleat phase, the equal pleat depths, the crease sway, the cosine hem drop,
##     the rolled hem and the 2 mm band-top taper are all unchanged.
##
## Silhouette is the approved P5 A-line with the 2026-11-15 side-bulge fix (Option B,
## gently curved): the peak profile is a smooth concave A-line whose slopes decrease
## monotonically (0.580 -> 0.446 -> 0.353 -> 0.283 -> 0.150 m/m), so there is no
## localized kink at the hip/hand level. Peaks 0.1170 -> 0.1692 -> 0.2004 -> 0.2163 ->
## 0.2276 -> 0.2321 m, widest at the hem. The anchors, depths, shifts, pleats, length,
## material, waistband and hem roll are unchanged; only the five body peaks were reshaped.
## The rows between the anchors are the cubic, so the surface is smooth and every anchor
## keeps its exact approved radius and height.
##
## Every point is a pure function of (ring height, pleat column) - the only angle
## dependence is the documented sway, the depth wave and the hem drop - and facets are
## flat-shaded, so each facet is one clean light/dark step under any scene light.

## --- Scale convention -----------------------------------------------------------
## Verified uniform scale of the Hips BoneAttachment3D on this rig: Hips-bone-local
## units per world metre. Measured, never assumed; do not "correct" it again.
const SCALE_BONE_UNITS: float = 45.0

## --- Pleat structure (10 knife pleats) ------------------------------------------
## Each pleat is sampled at fourteen angular fractions. x = fraction of the pleat,
## y = inset toward the valley (0 = peak radius, 1 = full pleat depth), z = hem drop
## weight (1 at the crease, 0 in the middle of the panel).
##
## P5 provenance: these are the shipped P4 landmarks read as the knots of a shape-preserving
## cubic (0 / 0.02 / 0.04 / 0.07 / 0.18 / 0.42 / 0.58 / 0.00 at pleat fractions 0 / 0.18 /
## 0.36 / 0.52 / 0.64 / 0.72 / 0.76 / 1.00 - the last two pulled in from 0.75/0.84/0.90 so the
## return spans 24 % of the pleat), evaluated at f = index / 14. The cubic's tangents are
## zero at both ends, so f = 0 is a rounded ridge rather than the corner of a piecewise
## table, and no inset ever reaches 1.0: the deepest sample is 0.5615 (`SOFT_MAX_INSET`).
## The hem weight column is 0.5 * (1 + cos(TAU * f)), i.e. the same periodic cosine the P4
## hem drop used, so the hemline is still one continuous curve across the pleat seam.
const PLEATS: int = 10
const KNIFE_SAMPLES: Array[Vector3] = [
	Vector3(0.0000000, 0.0000, 1.0000),
	Vector3(0.0714286, 0.0050, 0.9505),
	Vector3(0.1428571, 0.0152, 0.8117),
	Vector3(0.2142857, 0.0236, 0.6113),
	Vector3(0.2857143, 0.0308, 0.3887),
	Vector3(0.3571429, 0.0396, 0.1883),
	Vector3(0.4285714, 0.0459, 0.0495),
	Vector3(0.5000000, 0.0606, 0.0000),
	Vector3(0.5714286, 0.0979, 0.0495),
	Vector3(0.6428571, 0.1858, 0.1883),
	Vector3(0.7142857, 0.4000, 0.3887),
	Vector3(0.7857143, 0.5615, 0.6113),
	Vector3(0.8571429, 0.3719, 0.8117),
	Vector3(0.9285714, 0.1235, 0.9505),
]
## Deepest inset of the smoothed cross-section, in pleat-depth units. The 14-column table
## above peaks at this value at f = 11/14, so scaling the approved depth constants by
## 1 / SOFT_MAX_INSET reproduces the approved P4 peak-to-valley depth exactly instead of
## flattening it by 44 %.
const SOFT_MAX_INSET: float = 0.5615
const FOLD_DEPTH_SCALE: float = 1.0 / SOFT_MAX_INSET
## Half a pleat: the front centre sits in the middle of a flat panel, with creases at
## +-18 deg, instead of exactly on a crease. Added to every ring's crease sway below.
const PLEAT_PHASE: float = 0.5

## --- Profile anchors (world metres; heights signed above the Hips bone) --------
## Six approved anchor rings, top to bottom. `*_PEAK` is the radius at a pleat peak,
## `*_DEPTH` the half peak-to-valley depth (valley radius = PEAK - 2 * DEPTH), and
## `*_SHIFT` the crease sway in fractions of a pleat. Peak and valley radius both grow
## monotonically downwards: the approved A-line, widest at the hem. These six pairs
## are the anchors the cubic profile is fitted through.
## P5 (2026-11-15): the five body peaks below the band are the approved P4 peaks times 1.07;
## the waistband peak stays at 0.1170 because the blouse tuck is fitted to it.
const WAIST_H: float = 0.110
const WAIST_PEAK: float = 0.1170
const WAIST_DEPTH: float = 0.0008
const WAIST_SHIFT: float = 0.020
const UPPER_H: float = 0.020
const UPPER_PEAK: float = 0.1692
const UPPER_DEPTH: float = 0.0045
const UPPER_SHIFT: float = 0.016
const HIP_H: float = -0.050
const HIP_PEAK: float = 0.2004
const HIP_DEPTH: float = 0.0052
const HIP_SHIFT: float = 0.008
const MID_H: float = -0.095
const MID_PEAK: float = 0.2163
const MID_DEPTH: float = 0.0065
const MID_SHIFT: float = 0.0
const LOWER_H: float = -0.135
const LOWER_PEAK: float = 0.2276
const LOWER_DEPTH: float = 0.0075
const LOWER_SHIFT: float = -0.008
## The approved hem peak is the P4 0.2180 x 1.07 = 0.2333; 0.2321 is what the read-only
## harness printed at h -0.165, which is the scalloped hem ROW read-back (it collapses the
## depth to 0.0008 because the dip moves those vertices), so 0.2321 is used as approved and
## the hem is 1.2 mm narrower than the previewed mockup - invisible at 0.5 % of the width.
const HEM_H: float = -0.165
const HEM_PEAK: float = 0.2321
const HEM_DEPTH: float = 0.0090
const HEM_SHIFT: float = -0.014

## The same six anchors as tables, in top-to-bottom order, for the profile interpolation.
const ANCHOR_HEIGHTS: Array[float] = [WAIST_H, UPPER_H, HIP_H, MID_H, LOWER_H, HEM_H]
const ANCHOR_PEAKS: Array[float] = [WAIST_PEAK, UPPER_PEAK, HIP_PEAK, MID_PEAK, LOWER_PEAK, HEM_PEAK]
const ANCHOR_DEPTHS: Array[float] = [WAIST_DEPTH, UPPER_DEPTH, HIP_DEPTH, MID_DEPTH, LOWER_DEPTH, HEM_DEPTH]
const ANCHOR_SHIFTS: Array[float] = [WAIST_SHIFT, UPPER_SHIFT, HIP_SHIFT, MID_SHIFT, LOWER_SHIFT, HEM_SHIFT]

## --- Profile resampling (P4) -----------------------------------------------------
## Row spacing between the anchors, in metres. The anchors are always emitted as rows of
## their own, so their radii and heights stay exact and the verification harness can read
## them off the mesh.
const PROFILE_STEP: float = 0.015

## --- Hemline --------------------------------------------------------------------
## Deepest hem drop, in metres, at a crease (the column's z weight scales it). The curve
## is periodic, so it returns smoothly to the same value across the pleat seam.
const HEM_DIP: float = 0.0035

## Rolled hem: a 0.6 mm proud lip, a gentle tuck under, then a 10 % inward underside that
## folds back up above the tuck, so no open edge ever faces the camera. All three steps
## are absolute drops from the hem ring, and the deepest one keeps the approved hem depth.
const HEM_ROLL_BULGE_DROP: float = 0.0024
const HEM_ROLL_BULGE_SCALE: float = 1.006
const HEM_ROLL_TUCK_DROP: float = 0.0058
const HEM_ROLL_TUCK_SCALE: float = 0.994
const HEM_ROLL_HIDE_DROP: float = 0.0050
const HEM_ROLL_HIDE_SCALE: float = 0.90

## --- Waistband (world metres) ---------------------------------------------------
## The band is the skirt's own pleated fabric, three centimetres tall. Its top centimetre
## tapers 2 mm inward so the edge hides under the blouse hem at every angle, and the top
## is closed by an annulus whose outer edge IS the pleated top row - no open ring.
const BAND_HEIGHT: float = 0.030
const BAND_TAPER_HEIGHT: float = 0.010
const BAND_TOP_TAPER: float = 0.002
const BAND_TOP_INSET: float = 0.80
const BAND_TOP_LIFT: float = 0.0015
## The top centimetre keeps the pleat wave almost flat (a stitched waistband edge).
const BAND_TOP_DEPTH_SCALE: float = 0.25

## --- Material --------------------------------------------------------------------
const NAVY: Color = Color(0.15, 0.21, 0.41)
## Subtle per-facet multipliers (multiply the navy; never a vertical gradient). The valley
## multiplier is close to neutral on purpose: heavy darkening is what made older pleats
## read as black grooves.
const TINT_PEAK: Color = Color(1.0, 1.0, 1.0)
const TINT_VALLEY: Color = Color(0.965, 0.97, 0.98)
## The stitched top centimetre of the band is plain fabric, not a second band colour.
const TINT_BAND: Color = Color(1.0, 1.0, 1.0)
## The rolled hem stays nearly the fabric's own tone, so it reads as a rounded edge.
const TINT_ROLL: Color = Color(0.985, 0.988, 0.992)
const TINT_CAP: Color = Color(0.98, 0.985, 0.99)

## --- Degenerate-quad guard (Squared length in Hips-LOCAL units) -----------------
## Geometry here is in bone-local units (~1e-3 m per unit after the 45x division), so a
## legitimate SMALL quad - the 3.0 cm waistband, the 1.5 mm cap lift, the 0.8 mm waist
## pleat - has a squared cross-product length of only ~1e-13. An absolute epsilon of
## 1e-12 (tuned for world-metre geometry) silently swallowed most of them. True
## zero-area quads produce squared lengths near 0 or ~1e-30, so 1e-24 rejects exactly
## those and nothing else.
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
	# Vertex colours are only subtle facet multipliers on top of the navy albedo.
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

	var rings: Array = _rings()
	var count: int = PLEATS * KNIFE_SAMPLES.size()
	# One shared grid of surface points: every quad reuses its four corners, so the pleat
	# columns line up from the waist to the hem roll and nothing can tear.
	var grid: Array = []
	for ring: Dictionary in rings:
		var row: Array = []
		for column: int in count:
			row.append(_point(ring, column))
		grid.append(row)

	_add_pleated_body(vertices, normals, colours, indices, grid, count, rings)
	_add_band_cap(vertices, normals, colours, indices, grid, count)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Rows top to bottom: the tapered band top, the band shoulder, the resampled profile
## (the six anchors plus a row every PROFILE_STEP metres), then the three rings of the
## rolled hem. `zone` names the strip that BEGINS at a row, and only the hem row and the
## roll rows carry the hem drop.
func _rings() -> Array:
	var rings: Array = [
		{
			"h": WAIST_H + BAND_HEIGHT,
			"peak": WAIST_PEAK - BAND_TOP_TAPER,
			"depth": WAIST_DEPTH * BAND_TOP_DEPTH_SCALE,
			"shift": WAIST_SHIFT + PLEAT_PHASE,
			"zone": "band",
			"dip": false,
		},
		{
			"h": WAIST_H + BAND_HEIGHT - BAND_TAPER_HEIGHT,
			"peak": WAIST_PEAK,
			"depth": WAIST_DEPTH,
			"shift": WAIST_SHIFT + PLEAT_PHASE,
			"zone": "body",
			"dip": false,
		},
	]
	rings.append_array(_profile_rows())
	var steps: Array = [
		{"drop": HEM_ROLL_BULGE_DROP, "scale": HEM_ROLL_BULGE_SCALE},
		{"drop": HEM_ROLL_TUCK_DROP, "scale": HEM_ROLL_TUCK_SCALE},
		{"drop": HEM_ROLL_HIDE_DROP, "scale": HEM_ROLL_HIDE_SCALE},
	]
	for step: Dictionary in steps:
		rings.append({
			"h": HEM_H - float(step["drop"]),
			"peak": HEM_PEAK,
			"depth": HEM_DEPTH,
			"shift": HEM_SHIFT + PLEAT_PHASE,
			"zone": "roll",
			"dip": true,
			"scale": float(step["scale"]),
		})
	return rings


## Every row from the waist anchor to the hem anchor: the six approved anchors plus a row
## every PROFILE_STEP metres between them, top to bottom. The anchors are always present
## so each approved radius and height survives exactly, and the rows between them follow
## the shape-preserving cubic instead of the straight line the old six-row table used.
func _profile_rows() -> Array:
	var heights: Array[float] = [WAIST_H]
	var cursor: float = WAIST_H
	while cursor > HEM_H + 0.00001:
		cursor = maxf(HEM_H, cursor - PROFILE_STEP)
		heights.append(cursor)
	for anchor: float in [UPPER_H, HIP_H, MID_H, LOWER_H]:
		var present: bool = false
		for height: float in heights:
			if absf(height - anchor) < 0.0001:
				present = true
				break
		if not present:
			heights.append(anchor)
	heights.sort()
	heights.reverse()
	var rows: Array = []
	for height: float in heights:
		var is_hem: bool = absf(height - HEM_H) < 0.0001
		rows.append({
			"h": height,
			"peak": _profile(ANCHOR_PEAKS, height),
			"depth": _profile(ANCHOR_DEPTHS, height),
			"shift": _profile(ANCHOR_SHIFTS, height) + PLEAT_PHASE,
			"zone": "roll" if is_hem else "body",
			"dip": is_hem,
		})
	return rows


## Shape-preserving (monotone) cubic Hermite through the six anchors, in the style of
## Fritsch-Carlson: the tangents are central differences, zeroed where the data turns,
## and clamped to three times the local slope. The curve therefore passes through every
## approved radius and cannot overshoot between them, so the approved width is a hard
## bound, not an approximation.
func _profile(values: Array[float], height: float) -> float:
	var count: int = ANCHOR_HEIGHTS.size()
	if height >= ANCHOR_HEIGHTS[0]:
		return values[0]
	if height <= ANCHOR_HEIGHTS[count - 1]:
		return values[count - 1]
	var segment: int = 0
	for index: int in count - 1:
		if height <= ANCHOR_HEIGHTS[index] and height >= ANCHOR_HEIGHTS[index + 1]:
			segment = index
			break
	var h0: float = ANCHOR_HEIGHTS[segment]
	var h1: float = ANCHOR_HEIGHTS[segment + 1]
	var y0: float = values[segment]
	var y1: float = values[segment + 1]
	var limit: float = 3.0 * absf((y1 - y0) / (h1 - h0))
	var m0: float = clampf(_anchor_slope(values, segment), -limit, limit)
	var m1: float = clampf(_anchor_slope(values, segment + 1), -limit, limit)
	var t: float = (height - h0) / (h1 - h0)
	var t2: float = t * t
	var t3: float = t2 * t
	return (2.0 * t3 - 3.0 * t2 + 1.0) * y0 + (t3 - 2.0 * t2 + t) * (h1 - h0) * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * y1 + (t3 - t2) * (h1 - h0) * m1


## Central-difference tangent at an anchor, zeroed where the profile turns, which is the
## Fritsch-Carlson condition that keeps the resampled curve monotone.
func _anchor_slope(values: Array[float], index: int) -> float:
	var count: int = ANCHOR_HEIGHTS.size()
	if index == 0:
		return (values[1] - values[0]) / (ANCHOR_HEIGHTS[1] - ANCHOR_HEIGHTS[0])
	if index == count - 1:
		return (values[count - 1] - values[count - 2]) / (ANCHOR_HEIGHTS[count - 1] - ANCHOR_HEIGHTS[count - 2])
	var left: float = (values[index] - values[index - 1]) / (ANCHOR_HEIGHTS[index] - ANCHOR_HEIGHTS[index - 1])
	var right: float = (values[index + 1] - values[index]) / (ANCHOR_HEIGHTS[index + 1] - ANCHOR_HEIGHTS[index])
	if left * right <= 0.0:
		return 0.0
	return (left + right) * 0.5

## One surface point. The sample picks the column's crease fraction and inset, `shift`
## leans the crease per ring, the depth wave varies the pleats, `scale` shrinks a
## hem-roll ring, and the sample's drop weight lets the hemline curve.
func _point(ring: Dictionary, column: int) -> Vector3:
	var sample: Vector3 = KNIFE_SAMPLES[column % KNIFE_SAMPLES.size()]
	var pleat: float = floorf(float(column) / float(KNIFE_SAMPLES.size()))
	var scale: float = float(ring.get("scale", 1.0))
	# The smoothed cross-section stops at inset 0.5615, so the depth is re-normalised here
	# and the peak-to-valley depth stays the approved one.
	var depth: float = float(ring["depth"]) * scale * FOLD_DEPTH_SCALE
	var radius: float = float(ring["peak"]) * scale - 2.0 * depth * sample.y
	var height: float = float(ring["h"])
	if bool(ring["dip"]):
		height -= HEM_DIP * sample.z
	var angle: float = TAU * (pleat + sample.x + float(ring["shift"])) / float(PLEATS)
	return _ring_point(height, radius, angle)

func _ring_point(height: float, radius: float, angle: float) -> Vector3:
	var r: float = _l(radius)
	return Vector3(r * sin(angle), _l(height), r * cos(angle))

## Pleated A-line body and the rolled hem. Corner colours ramp from peak to valley across
## each pleat, except on the stitched top centimetre (plain fabric) and the hem roll (one
## flat tint, so it reads as an edge rather than a stripe).
func _add_pleated_body(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	grid: Array,
	count: int,
	rings: Array
) -> void:
	for row: int in rings.size() - 1:
		var zone: String = String((rings[row] as Dictionary)["zone"])
		for column: int in count:
			var next: int = (column + 1) % count
			var p0: Vector3 = grid[row][column]
			var p1: Vector3 = grid[row][next]
			var p2: Vector3 = grid[row + 1][next]
			var p3: Vector3 = grid[row + 1][column]
			var c0: Color = TINT_PEAK.lerp(TINT_VALLEY, KNIFE_SAMPLES[column % KNIFE_SAMPLES.size()].y)
			var c1: Color = TINT_PEAK.lerp(TINT_VALLEY, KNIFE_SAMPLES[next % KNIFE_SAMPLES.size()].y)
			match zone:
				"band":
					c0 = TINT_BAND
					c1 = TINT_BAND
				"roll":
					c0 = TINT_ROLL
					c1 = TINT_ROLL
			_quad(vertices, normals, colours, indices, p0, p1, p2, p3, c0, c1, c1, c0, _radial_hint(p0, p1, p2, p3))

## Closed top: the annulus starts at the tapered pleated band row, so the skirt has no open
## ring facing the sky and no smooth circle standing outside the pleats. The inner edge
## stays inside the torso, hidden from the high-angle gameplay camera.
func _add_band_cap(
	vertices: PackedVector3Array,
	normals: PackedVector3Array,
	colours: PackedColorArray,
	indices: PackedInt32Array,
	grid: Array,
	count: int
) -> void:
	var top_h: float = WAIST_H + BAND_HEIGHT
	var lift_h: float = top_h + BAND_TOP_LIFT
	for column: int in count:
		var next: int = (column + 1) % count
		var p0: Vector3 = grid[0][column]
		var p1: Vector3 = grid[0][next]
		var p2: Vector3 = _inward_point(grid[0][next], lift_h)
		var p3: Vector3 = _inward_point(grid[0][column], lift_h)
		_quad(vertices, normals, colours, indices, p0, p1, p2, p3,
			TINT_CAP, TINT_CAP, TINT_CAP, TINT_CAP, Vector3.UP)

func _inward_point(point: Vector3, height: float) -> Vector3:
	return Vector3(point.x * BAND_TOP_INSET, _l(height), point.z * BAND_TOP_INSET)

## Outward radial direction at a quad's centroid; the normal hint so every side wall shades
## outward regardless of vertex order.
func _radial_hint(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> Vector3:
	var centroid: Vector3 = (p0 + p1 + p2 + p3) * 0.25
	var radial: Vector3 = Vector3(centroid.x, 0.0, centroid.z)
	if radial.length_squared() < 1e-12:
		return Vector3.UP
	return radial.normalized()

## Appends one flat-shaded quad. All four corners share ONE face normal (low-poly facet),
## oriented toward `hint` so lighting is consistent around the skirt. Corner colours are
## per-vertex multipliers on the navy albedo.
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
