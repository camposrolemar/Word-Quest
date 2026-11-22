class_name WaterVolume3D
extends Area3D
## A basin of water the learner can walk into, wade through, swim in and climb out of.
##
## WHAT THIS IS
##   The spring is a bowl cut into the ground: a flat deep floor, a steep drop-off, a gently
##   sloping beach and then grass again. `bed_height()` is the single source of truth for that
##   profile, so the bowl mesh, its collision shape and the avatar's depth reading are all the
##   same curve rather than three numbers that can drift apart.
##
## WHY AN ANALYTIC PROFILE RATHER THAN AN OVERLAP TEST
##   A boolean "the avatar is inside the water area" cannot express *wading*: the avatar has to be
##   ankle-deep at the beach, waist-deep on the shelf and floating over the drop-off. The area still
##   exists and is monitorable, so a future system can find it, but the avatar reads the depth at
##   its own feet from `depth_at()` every physics step.
##
## All heights are in metres. The site's ground plane is y = 0 in the village, so "depth" is
## measured from the water sheet, never from the grass.

## Group every water volume joins, so an avatar can find one without a scene reference.
const GROUP: StringName = &"water_volume"

## Radius of the visible water sheet. The sheet itself is unchanged from the shipped spring.
const POOL_RADIUS: float = 4.0
## Radius at which the bed meets the grass: the waterline at the bank.
const SHORE_RADIUS: float = 4.30
## Flat deep floor out to here.
const DEEP_RADIUS: float = 1.45
## Top of the drop-off: the floor rises from BED_DEPTH to SHELF_DEPTH across DEEP_RADIUS..SHELF_RADIUS.
const SHELF_RADIUS: float = 2.95
## Bed height at the centre of the pool, relative to the site's ground plane.
const BED_DEPTH: float = 1.45
## Bed height where the steep drop-off meets the walkable beach.
const SHELF_DEPTH: float = 0.55
## The water sheet's height above the ground plane. Unchanged: the spring's surface sits 6 cm
## proud of the grass, exactly as it did before the basin was cut.
const SURFACE_HEIGHT: float = 0.06
## Depth at which the avatar stops standing on the bed and floats. It is also the depth the feet
## ride at while swimming, so the walk-to-swim hand-off has no step in it: at the exact radius
## where the floor reaches this depth, floating and standing are the same height.
const SWIM_DEPTH: float = 1.0
## Half-size of the square of ground removed under the spring for the bowl, and the radius of the
## flat ground apron that fills the gap. The apron circle has to cover the square's corners.
const GROUND_CARVE_RADIUS: float = 5.0
const APRON_RADIUS: float = 7.4
## Where the apron stops being water-side and becomes plain grass, 2 cm under the ground plate.
const APRON_SINK: float = 0.02

## Centre of the pool in the village, at the site's ground plane.
@export var center: Vector3 = Vector3.ZERO
## World height of the water sheet.
@export var surface_y: float = SURFACE_HEIGHT


## Bed height relative to the ground plane at `distance` metres from the centre: flat floor, then
## a linear drop-off, then the beach, then ground level.
static func bed_height(distance: float) -> float:
	if distance <= DEEP_RADIUS:
		return -BED_DEPTH
	if distance >= SHORE_RADIUS:
		return 0.0
	if distance <= SHELF_RADIUS:
		return lerpf(-BED_DEPTH, -SHELF_DEPTH, (distance - DEEP_RADIUS) / (SHELF_RADIUS - DEEP_RADIUS))
	return lerpf(-SHELF_DEPTH, 0.0, (distance - SHELF_RADIUS) / (SHORE_RADIUS - SHELF_RADIUS))


## Water depth at `distance` metres from the centre: surface minus bed, floored at zero so the
## grass outside the bank is dry rather than "negative water".
static func depth_profile(distance: float) -> float:
	return maxf(0.0, SURFACE_HEIGHT - bed_height(distance))


func distance_xz(point: Vector3) -> float:
	return Vector2(point.x - center.x, point.z - center.z).length()


## World height of the bed under `point`.
func bed_at(point: Vector3) -> float:
	return center.y + bed_height(distance_xz(point))


## Water depth under `point`. Zero outside the basin.
func depth_at(point: Vector3) -> float:
	return depth_profile(distance_xz(point))


## True while the point is over the basin at all, including the wet beach.
func contains_xz(point: Vector3) -> bool:
	return distance_xz(point) <= SHORE_RADIUS


## True when the water is deep enough to float in rather than stand in.
func is_deep_at(point: Vector3) -> bool:
	return depth_at(point) >= SWIM_DEPTH


## The height the avatar's feet ride at while swimming.
func float_feet_y() -> float:
	return surface_y - SWIM_DEPTH
