class_name CameraInteriorZone
extends Area3D
## A room volume the follow camera treats as "indoors".
##
## Builders add one zone per enterable building (or per floor, for a large multi-storey
## block): a box covering the rooms and corridor the learner walks through. The rig tests
## the player's position against every zone each frame — no physics signals, so overlapping
## volumes and doorway crossings cannot flicker; the rig blends toward the zone's profile
## over `transition_seconds` instead of switching.
##
## Detection is a plain point-in-box test in the zone's own space, so zones under rotated
## building wrappers (the school's ±90 degree bays) work without special casing. The area
## itself never monitors: it is a data volume, not a physics participant.

const GROUP: String = "camera_interiors"

## Preferred arm length indoors, in metres. Small rooms pass a shorter value; large
## classrooms a wider one. The learner can still zoom in from here; zooming out past it
## is capped while the blend is indoors (see FollowCamera3D).
@export var indoor_distance: float = 3.5
## Pitch (degrees) RESET returns to indoors, and that RESET/default pose aims at.
@export var indoor_pitch_degrees: float = 22.0
## Highest pitch the orbit may reach indoors. Kept low enough that the lens stays under
## ordinary ceilings at the indoor distance.
@export var indoor_max_pitch_degrees: float = 38.0
## Shoulder-pivot height indoors (the outdoor framing looks 1.15 m up the body).
@export var indoor_look_height: float = 0.95
## Follow smoothing indoors: tighter than the outdoor glide, so furniture-scale moves
## stay framed without lagging behind the character.
@export var indoor_follow_smoothing: float = 10.0
## Seconds for the rig to blend fully between the outdoor and indoor profiles.
@export var transition_seconds: float = 0.55

var _box_shape: BoxShape3D = null


func _init() -> void:
	# Detection is by point test, not physics overlap.
	monitoring = false
	monitorable = false
	add_to_group(GROUP)


## Builds a zone under `parent`: an Area3D at `centre` (parent space) with one box shape
## of `size`. Returns the zone so the builder can tune its profile exports.
static func add_zone(
	parent: Node3D, zone_name: String, centre: Vector3, size: Vector3
) -> CameraInteriorZone:
	var zone: CameraInteriorZone = CameraInteriorZone.new()
	zone.name = zone_name
	zone.position = centre
	parent.add_child(zone)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "ZoneShape"
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	zone.add_child(shape_node)
	zone._box_shape = box
	return zone


## True when `world_point` sits inside the zone's box. The box is axis-aligned in zone
## space; the point is transformed by the shape node's global inverse, so rotated
## wrappers need no special casing.
func contains_point(world_point: Vector3) -> bool:
	if _box_shape == null:
		return false
	var shape_node: CollisionShape3D = get_node_or_null("ZoneShape") as CollisionShape3D
	if shape_node == null:
		return false
	var local: Vector3 = shape_node.global_transform.affine_inverse() * world_point
	return AABB(-_box_shape.size * 0.5, _box_shape.size).has_point(local)
