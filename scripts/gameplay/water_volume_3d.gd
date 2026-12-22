class_name WaterVolume3D
extends Area3D
## A basin of water the learner can walk into, wade through, swim in and climb out of.
##
## WHAT THIS IS
##   The Libuacan Cold Spring is an irregular natural basin cut into the ground. Its shoreline is
##   an angular radius function (`shore_radius_at`) rather than a circle, its deepest pocket is
##   offset toward the underground source, and a narrow stream leaves the basin on the west side.
##   `bed_height_local()` is the single source of truth for that profile, so the basin mesh, its
##   collision shape and the avatar's depth reading are all the same surface rather than three
##   numbers that can drift apart.
##
## WHY AN ANALYTIC PROFILE RATHER THAN AN OVERLAP TEST
##   A boolean "the avatar is inside the water area" cannot express *wading*: the avatar has to be
##   ankle-deep at the beach, waist-deep on the shelf and floating over the drop-off. The area still
##   exists and is monitorable, so a future system can find it, but the avatar reads the depth at
##   its own feet from `depth_at()` every physics step.
##
## All heights are in metres. The site's ground plane is y = 0 in the village, so "depth" is
## measured from the water sheet, never from the grass. Local XZ coordinates are relative to the
## spring centre, with +x toward the street (east) and +z toward the south.

## Group every water volume joins, so an avatar can find one without a scene reference.
const GROUP: StringName = &"water_volume"

## --- legacy circular profile constants (kept for the preview tooling) -------------------------
## Radius of the old circular water sheet, kept so `bed_height(distance)` and `depth_profile()`
## still answer the documented circular profile for older diagnostics.
const POOL_RADIUS: float = 4.0
const SHORE_RADIUS: float = 4.30
const DEEP_RADIUS: float = 1.45
const SHELF_RADIUS: float = 2.95

## --- basin profile ---------------------------------------------------------------------------
## Bed height at the centre of the basin, relative to the site's ground plane.
const BED_DEPTH: float = 1.55
## Deepest point of the source pocket, relative to the ground plane.
const SOURCE_DEPTH: float = 3.35
## Bed height where the steep drop-off meets the walkable beach.
const SHELF_DEPTH: float = 0.55
## The water sheet's height above the ground plane: the spring sits 6 cm proud of the grass.
const SURFACE_HEIGHT: float = 0.06
## Depth at which the avatar stops standing on the bed and floats. It is also the depth the feet
## ride at while swimming, so the walk-to-swim hand-off has no step in it.
const SWIM_DEPTH: float = 1.0

## --- irregular basin shape -------------------------------------------------------------------
## Shoreline radius function: R(theta) = BASE + EAST_OFFSET*cos(theta) + NS_ELONGATION*cos(2theta)
##   + two low harmonics. The east side is pulled in so the basin never reaches the paved walk,
##   while the west, north and south sides open out into a larger natural pool.
const SHORE_BASE: float = 6.7
const SHORE_EAST_OFFSET: float = -1.2
const SHORE_NS_ELONGATION: float = -1.15
const SHORE_HARMONIC_A: float = 0.36
const SHORE_HARMONIC_B: float = 0.22
const SHORE_HARMONIC_A_PHASE: float = 0.25
const SHORE_HARMONIC_B_PHASE: float = 0.40
## Maximum shore radius any direction may have (used for the water volume shape).
const SHORE_RADIUS_MAX: float = 8.6
## Water sheet extent as a fraction of the shore radius; the exposed wet beach is the rest.
const WATER_RADIUS_SCALE: float = 0.85
## Normalised radial bands of the bed profile.
const DEEP_T: float = 0.34
const SHELF_T: float = 0.69
## The underground source sits north-west of the geometric centre and deepens the floor there.
const SOURCE_LOCAL: Vector2 = Vector2(-2.9, -2.9)
const SOURCE_EXTRA_DEPTH: float = 2.40
const SOURCE_SIGMA: float = 1.65
## Local centre of the submerged rock overhang and dark spring mouth.
const CAVE_LOCAL: Vector2 = Vector2(-3.55, -3.35)

## --- sloping forest banks -------------------------------------------------------------------
## Height of the forest floor around the lower spring. The spring water sheet stays at
## SURFACE_HEIGHT, so the banks rise well above the basin instead of sharing its level.
const FOREST_HILL_HEIGHT: float = 3.0

## --- outflow stream --------------------------------------------------------------------------
## Stream centreline in local XZ, starting inside the west lobe of the basin and running west.
const STREAM_POINTS: Array[Vector2] = [
	Vector2(-5.1, 0.4), Vector2(-7.6, 0.2), Vector2(-9.6, 0.7),
	Vector2(-11.6, 1.4), Vector2(-13.6, 2.2), Vector2(-15.4, 2.9),
]
const STREAM_WIDTH_START: float = 2.0
const STREAM_WIDTH_END: float = 1.3
const STREAM_DEPTH_START: float = 0.36
const STREAM_DEPTH_END: float = 0.08

## --- rectangular ground cut ------------------------------------------------------------------
## Local XZ bounds of the square of ground removed under the spring, the stream and the apron.
## The village ground is carved inside this rectangle and the apron mesh fills it. It now covers
## the whole sloping forest bowl around the spring, not just the water and a thin dry apron.
const CARVE_MIN: Vector2 = Vector2(-26.5, -19.5)
const CARVE_MAX: Vector2 = Vector2(6.05, 18.5)
## Extra apron margin outside the carve rectangle, hidden under the ground where it is still drawn.
const APRON_MARGIN: float = 2.4

## Centre of the basin in the village, at the site's ground plane.
@export var center: Vector3 = Vector3.ZERO
## World height of the water sheet.
@export var surface_y: float = SURFACE_HEIGHT


## Shoreline radius at an angle in radians (0 = east, PI/2 = south, PI = west).
static func shore_radius_at(angle: float) -> float:
	return (
		SHORE_BASE
		+ SHORE_EAST_OFFSET * cos(angle)
		+ SHORE_NS_ELONGATION * cos(2.0 * angle)
		+ SHORE_HARMONIC_A * sin(3.0 * angle + SHORE_HARMONIC_A_PHASE)
		+ SHORE_HARMONIC_B * sin(5.0 * angle + SHORE_HARMONIC_B_PHASE)
	)


## Normalised bed profile: t = 0 at the centre, 1 at the shoreline. Returns bed height relative
## to the ground plane (negative under the water, 0 at the bank).
static func profile_bed_height(t: float) -> float:
	if t <= 0.0:
		return -BED_DEPTH
	if t >= 1.0:
		return 0.0
	if t <= DEEP_T:
		return -BED_DEPTH
	if t <= SHELF_T:
		return lerpf(-BED_DEPTH, -SHELF_DEPTH, (t - DEEP_T) / (SHELF_T - DEEP_T))
	return lerpf(-SHELF_DEPTH, 0.0, (t - SHELF_T) / (1.0 - SHELF_T))


## Distance to the outflow stream centreline as a multiple of the local channel half-width
## (0 on the centreline, 1 at the channel edge, >1 outside).
static func stream_distance_local(x: float, z: float) -> float:
	var point: Vector2 = Vector2(x, z)
	var best_ratio: float = INF
	var best_along: float = 0.0
	var segments: int = STREAM_POINTS.size() - 1
	for index: int in segments:
		var a: Vector2 = STREAM_POINTS[index]
		var b: Vector2 = STREAM_POINTS[index + 1]
		var span: Vector2 = b - a
		var length_squared: float = span.length_squared()
		var t: float = 0.0
		if length_squared > 0.000001:
			t = clampf((point - a).dot(span) / length_squared, 0.0, 1.0)
		var closest: Vector2 = a + span * t
		var along: float = (float(index) + t) / float(segments)
		var half_width: float = 0.5 * lerpf(STREAM_WIDTH_START, STREAM_WIDTH_END, along)
		var ratio: float = point.distance_to(closest) / maxf(half_width, 0.001)
		if ratio < best_ratio:
			best_ratio = ratio
			best_along = along
	return best_ratio if best_ratio < 1.0 else 1.0 + (best_ratio - 1.0)


## Sample the outflow stream at a local point. Returns Vector3(depth, edge01, along01):
##   depth   - channel water depth at the point (0 outside the channel)
##   edge01  - 0 at the centreline, 1 at the channel edge
##   along01 - 0 at the spring mouth, 1 at the far end of the stream
static func stream_at(x: float, z: float) -> Vector3:
	var point: Vector2 = Vector2(x, z)
	var best_distance: float = INF
	var best_along: float = 0.0
	var segments: int = STREAM_POINTS.size() - 1
	for index: int in segments:
		var a: Vector2 = STREAM_POINTS[index]
		var b: Vector2 = STREAM_POINTS[index + 1]
		var span: Vector2 = b - a
		var length_squared: float = span.length_squared()
		var t: float = 0.0
		if length_squared > 0.000001:
			t = clampf((point - a).dot(span) / length_squared, 0.0, 1.0)
		var closest: Vector2 = a + span * t
		var distance: float = point.distance_to(closest)
		if distance < best_distance:
			best_distance = distance
			best_along = (float(index) + t) / float(segments)
	var half_width: float = 0.5 * lerpf(STREAM_WIDTH_START, STREAM_WIDTH_END, best_along)
	var edge: float = best_distance / maxf(half_width, 0.001)
	if edge >= 1.0:
		return Vector3(0.0, 1.0, best_along)
	var depth: float = lerpf(STREAM_DEPTH_START, STREAM_DEPTH_END, best_along)
	var profile: float = 1.0 - edge * edge
	return Vector3(depth * profile, edge, best_along)


## Blend a raised, flat terrace into the slope. `half` is the rectangle half-size; the target
## height takes over inside the rectangle and blends out over `blend` metres outside it.
static func _terrace_height(
	x: float, z: float, height: float, centre: Vector2, half: Vector2, target: float, blend: float
) -> float:
	var dx: float = maxf(absf(x - centre.x) - half.x, 0.0)
	var dz: float = maxf(absf(z - centre.y) - half.y, 0.0)
	var outside: float = sqrt(dx * dx + dz * dz)
	var weight: float = 1.0 - smoothstep(0.0, maxf(blend, 0.001), outside)
	return lerpf(height, target, weight)


## Natural sloping terrain around the lower spring, in metres above the ground plane.
## The basin sits at the bottom of an uneven bowl: the ground rises steeply behind the shore
## into a high forest floor with ridges, then fades back to the flat village meadow at the
## carve boundary so the apron mesh always meets the ground cleanly. The east walk/steps
## corridor, the outflow stream ravine and the built terraces stay low. Used by the apron
## mesh, terrain collision and every planting/scatter placement, so everything sits on the
## surface that is drawn.
static func ground_relief_local(x: float, z: float) -> float:
	var distance: float = sqrt(x * x + z * z)
	var shore: float = shore_radius_at(atan2(z, x))
	var t: float = distance / maxf(shore, 0.001)
	if t <= 1.0:
		return 0.0
	var shore_gap: float = maxf(0.0, (t - 1.0) * shore)
	# The bank climbs out of the waterline into a high, undulating forest floor.
	var rise: float = smoothstep(0.15, 8.8, shore_gap)
	var wave: float = 0.80 + 0.20 * sin(x * 0.31 + 0.8) + 0.16 * sin(z * 0.27 - 1.1) \
		+ 0.12 * sin((x - z) * 0.43 + 2.0)
	wave = clampf(wave, 0.50, 1.18)
	var height: float = rise * FOREST_HILL_HEIGHT * wave
	# A second, higher ridge behind the first slope, broken up by broad lobes.
	var ridge: float = smoothstep(4.5, 12.5, shore_gap)
	var lobe: float = 0.55 + 0.45 * sin((x + z) * 0.19 + 1.4) * sin(x * 0.13 - 0.5)
	height += ridge * 0.85 * maxf(lobe, 0.15)
	# Keep the east access corridor (paved walk and concrete steps) low and usable.
	var corridor_x: float = smoothstep(2.4, 4.0, x)
	var corridor_z: float = 1.0 - smoothstep(9.4, 12.2, absf(z - 0.8))
	var corridor: float = corridor_x * corridor_z
	height = lerpf(height, minf(height, 0.07 + 0.025 * sin(x * 1.3 + z * 0.7)), corridor)
	# The outflow stream cuts a low ravine through the western forest bank.
	var stream_w: float = 1.0 - smoothstep(1.0, 2.7, stream_distance_local(x, z))
	height = lerpf(height, minf(height, 0.09 + 0.035 * sin(x * 0.8 - z * 0.6)), stream_w)
	# Level pads for the reference-supported facilities and the bridge ramps.
	height = _terrace_height(x, z, height, Vector2(-1.4, 12.1), Vector2(6.1, 3.7), 0.55, 1.9)
	height = _terrace_height(x, z, height, Vector2(-7.5, -7.0), Vector2(3.2, 2.4), 1.10, 1.8)
	height = _terrace_height(x, z, height, Vector2(-10.8, 1.1), Vector2(2.5, 4.1), 0.06, 1.6)
	# Meet the flat village ground at the carve boundary.
	var edge_distance: float = minf(
		minf(x - CARVE_MIN.x, CARVE_MAX.x - x),
		minf(z - CARVE_MIN.y, CARVE_MAX.y - z)
	)
	var edge_fade: float = smoothstep(0.0, 4.8, edge_distance)
	return maxf(0.0, height * edge_fade)


## Bed height relative to the ground plane at a local point: the basin bowl, the deeper source
## pocket and the outflow stream, whichever is lowest.
static func bed_height_local(x: float, z: float) -> float:
	var distance: float = sqrt(x * x + z * z)
	var angle: float = atan2(z, x)
	var shore: float = shore_radius_at(angle)
	var t: float = distance / maxf(shore, 0.001)
	var basin: float = profile_bed_height(t)
	if basin < 0.0:
		var dx: float = x - SOURCE_LOCAL.x
		var dz: float = z - SOURCE_LOCAL.y
		var source_gauss: float = exp(-(dx * dx + dz * dz) / (2.0 * SOURCE_SIGMA * SOURCE_SIGMA))
		var source_fade: float = 1.0 - smoothstep(0.55, 0.94, t)
		basin -= SOURCE_EXTRA_DEPTH * source_gauss * source_fade
	var stream: Vector3 = stream_at(x, z)
	var stream_bed: float = -stream.x
	return minf(basin, stream_bed)


## Bed height relative to the ground plane at a world point.
func bed_height_at(point: Vector3) -> float:
	return bed_height_local(point.x - center.x, point.z - center.z)


## Legacy circular bed profile, kept for preview tooling that reports the old round pool.
static func bed_height(distance: float) -> float:
	if distance <= DEEP_RADIUS:
		return -BED_DEPTH
	if distance >= SHORE_RADIUS:
		return 0.0
	if distance <= SHELF_RADIUS:
		return lerpf(-BED_DEPTH, -SHELF_DEPTH, (distance - DEEP_RADIUS) / (SHELF_RADIUS - DEEP_RADIUS))
	return lerpf(-SHELF_DEPTH, 0.0, (distance - SHELF_RADIUS) / (SHORE_RADIUS - SHELF_RADIUS))


## Legacy circular water depth profile, kept for preview tooling.
static func depth_profile(distance: float) -> float:
	return maxf(0.0, SURFACE_HEIGHT - bed_height(distance))


func distance_xz(point: Vector3) -> float:
	return Vector2(point.x - center.x, point.z - center.z).length()


## World height of the bed under `point`.
func bed_at(point: Vector3) -> float:
	return center.y + bed_height_at(point)


## Water depth under `point`. Zero outside the basin and the stream.
func depth_at(point: Vector3) -> float:
	return maxf(0.0, SURFACE_HEIGHT - bed_height_at(point))


## True while the point is over the basin or its outflow stream.
func contains_xz(point: Vector3) -> bool:
	var x: float = point.x - center.x
	var z: float = point.z - center.z
	var distance: float = sqrt(x * x + z * z)
	var shore: float = shore_radius_at(atan2(z, x))
	if distance < shore:
		return true
	return stream_at(x, z).x > 0.001


## True when the water is deep enough to float in rather than stand in.
func is_deep_at(point: Vector3) -> bool:
	return depth_at(point) >= SWIM_DEPTH


## The height the avatar's feet ride at while swimming.
func float_feet_y() -> float:
	return surface_y - SWIM_DEPTH
