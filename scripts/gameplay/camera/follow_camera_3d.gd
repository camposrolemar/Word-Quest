class_name FollowCamera3D
extends Node3D
## Third-person camera rig for the 3D village world.
##
## The rig keeps the learner's original framing -- a 6.6 m arm behind the avatar and
## 4.6 m above the ground, looking 1.15 m up the body -- but turns that fixed arm into an
## orbit. Touch or mouse drag rotates the arm around the learner; the arm is kept clear of
## walls and large scenery by a short physics ray, and the reset button puts it back behind
## the avatar.
##
## The rig owns no input. `TouchCameraControl` reads touches/mouse and calls
## `look_by_pixels()`; the village owns the reset button and calls `reset_behind()`. That
## keeps the device arbitration (multi-touch, release, focus loss) in the HUD where the rest
## of the touch controls already live.
##
## `offset` is still the authored arm. Its spherical length, yaw and pitch become the default
## pose, so the shipped default (0, 4.6, 6.6) still reproduces the old camera exactly. The one
## framing exception a location can ask for is `look_offset`: it biases what the rig looks at
## without moving the camera. The Store uses it to put its west-facing shopfront in frame.

const LOOK_HEIGHT: float = 1.15
## Closest the camera may be pulled in by an obstruction. Any shorter and the near plane
## starts to cut through the avatar's own head.
const MIN_COLLISION_DISTANCE: float = 1.15
## A camera reset is a short eased swing rather than a snap. Long enough to read as movement,
## short enough that a child does not have to wait for the view.
const RECENTER_SECONDS: float = 0.22
## Obstructions pull the camera in immediately so the lens never enters a wall, but the arm
## eases back out at this rate once the wall is gone. Snapping back out is the other half of
## the same jump the collision is meant to remove.
const ARM_RECOVERY_SMOOTHING: float = 7.0

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 7.0, 9.5)
@export var follow_smoothing: float = 6.0
@export var yaw_offset_degrees: float = 0.0
## World-space bias applied to the look target. Zero keeps the player centred; a
## positive x shifts the view east while the camera stays behind the player.
@export var look_offset: Vector3 = Vector3.ZERO
## Degrees of orbit per logical screen pixel dragged. Tuned on the 1280 x 720 canvas:
## a 300 px thumb sweep turns the view about 48 degrees.
@export var look_sensitivity: float = 0.16
## Vertical orbit limits. The floor keeps the lens above the pavement; the ceiling stops it
## flipping over the avatar. Horizontal orbit is intentionally unlimited.
@export_range(0.0, 80.0, 1.0) var min_pitch_degrees: float = 8.0
@export_range(0.0, 85.0, 1.0) var max_pitch_degrees: float = 68.0
## Keeps the lens off the surface the ray hit instead of letting its near plane touch it.
@export var collision_margin: float = 0.35
@export_flags_3d_physics var collision_mask: int = 1

## Set while the world takes fixed review screenshots, so _process does not drag the
## camera away from the pose the capture code just set.
var follow_paused: bool = false
## Current orbit, in radians: the direction from the learner to the camera, measured from +Z.
## Movement uses this so a held UP arrow always walks away from the camera.
var orbit_yaw: float = 0.0
var orbit_pitch: float = 0.0

var _target: Node3D
## The look bias actually in use. Smoothed toward `look_offset` so entering a
## location's ring pans the view instead of snapping it in one frame.
var _look_smoothed: Vector3 = Vector3.ZERO
## The learner's shoulder point the camera orbits. Smoothed separately from the orbit so a
## step over rough ground does not move the whole rig.
var _pivot: Vector3 = Vector3.ZERO
var _default_yaw: float = 0.0
var _default_pitch: float = 0.0
var _default_distance: float = 1.0
## The arm length actually in use. Shortened instantly by an obstruction, eased back out.
var _arm_distance: float = 1.0

var _recentering: bool = false
var _recenter_elapsed: float = 0.0
var _recenter_from_yaw: float = 0.0
var _recenter_to_yaw: float = 0.0
var _recenter_from_pitch: float = 0.0
var _recenter_to_pitch: float = 0.0


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("FollowCamera3D: no target at '%s'" % str(target_path))
	_look_smoothed = look_offset
	refresh_default_pose()
	snap_to_target()


func _process(delta: float) -> void:
	if _target == null or follow_paused:
		return

	_update_recenter(delta)

	var wanted_pivot: Vector3 = _target.global_position + Vector3(0.0, LOOK_HEIGHT, 0.0)
	# Exponential smoothing is frame-rate independent. The old linear `lerp` changed its
	# amount of lag every time the display cadence changed, which is one of the ways a
	# follow camera can feel different on a phone than in the editor.
	var weight: float = 1.0 - exp(-follow_smoothing * delta)
	_pivot = _pivot.lerp(wanted_pivot, weight)
	_look_smoothed = _look_smoothed.lerp(look_offset, weight)

	var wanted_offset: Vector3 = _orbit_offset()
	var resolved: Vector3 = _resolve_collision(_pivot, wanted_offset)
	var resolved_distance: float = _pivot.distance_to(resolved)
	if resolved_distance < _default_distance - 0.001:
		# A wall may appear between frames. Pull in at once; being one frame late is a clip.
		_arm_distance = minf(_arm_distance, resolved_distance)
	else:
		_arm_distance = lerpf(
			_arm_distance, _default_distance, 1.0 - exp(-ARM_RECOVERY_SMOOTHING * delta)
		)
	var direction: Vector3 = wanted_offset.normalized()
	_place_at(_pivot + direction * _arm_distance)
	var look_target: Vector3 = _pivot + _look_smoothed
	_face(look_target)


## Re-reads the authored arm and makes it the default orbit. Called when the scene applies
## its camera framing and by `snap_to_target()`, so a capture pose is always the authored one.
func refresh_default_pose() -> void:
	var horizontal: float = Vector2(offset.x, offset.z).length()
	var vertical: float = offset.y - LOOK_HEIGHT
	_default_distance = maxf(0.5, sqrt(horizontal * horizontal + vertical * vertical))
	_arm_distance = _default_distance
	_default_yaw = wrapf(
		atan2(offset.x, offset.z) + deg_to_rad(yaw_offset_degrees), -PI, PI
	)
	_default_pitch = clampf(
		atan2(vertical, horizontal), deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees)
	)
	orbit_yaw = _default_yaw
	orbit_pitch = _default_pitch
	_recentering = false


## Applies a drag, in logical screen pixels. Rightward drag turns right; downward drag
## raises the camera and looks down, which is the convention the pad's own up/down arrows
## already suggest.
func look_by_pixels(delta: Vector2) -> void:
	if delta.is_zero_approx():
		return
	# A drag is the learner taking over, so it ends any reset that was still swinging.
	_recentering = false
	orbit_yaw = wrapf(
		orbit_yaw - deg_to_rad(delta.x * look_sensitivity), -PI, PI
	)
	orbit_pitch = clampf(
		orbit_pitch + deg_to_rad(delta.y * look_sensitivity),
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)


## Puts the camera behind the avatar as it faces right now, at the original pitch. The
## swing is eased over `RECENTER_SECONDS`; a learner who drags during it takes control back.
func reset_behind() -> void:
	if _target == null:
		refresh_default_pose()
		return
	_recenter_from_yaw = orbit_yaw
	_recenter_from_pitch = orbit_pitch
	# The avatar's model faces +Z at rotation 0, and `Player3D` sets rotation from
	# `atan2(wish.x, wish.z)`. The camera therefore sits half a turn from that facing.
	_recenter_to_yaw = wrapf(_target.global_rotation.y + PI, -PI, PI)
	_recenter_to_pitch = _default_pitch
	_recenter_elapsed = 0.0
	_recentering = true


## Snaps the rig onto the target immediately. Used before a screenshot so the review
## image is not taken mid-interpolation.
func snap_to_target() -> void:
	if _target == null:
		return
	refresh_default_pose()
	_pivot = _target.global_position + Vector3(0.0, LOOK_HEIGHT, 0.0)
	_look_smoothed = look_offset
	var wanted_offset: Vector3 = _orbit_offset()
	var resolved: Vector3 = _resolve_collision(_pivot, wanted_offset)
	_arm_distance = _pivot.distance_to(resolved)
	_place_at(resolved)
	_face(_pivot + _look_smoothed)


func _update_recenter(delta: float) -> void:
	if not _recentering:
		return
	_recenter_elapsed += delta
	var t: float = clampf(_recenter_elapsed / RECENTER_SECONDS, 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	orbit_yaw = lerp_angle(_recenter_from_yaw, _recenter_to_yaw, eased)
	orbit_pitch = lerpf(_recenter_from_pitch, _recenter_to_pitch, eased)
	if t >= 1.0:
		_recentering = false


func _orbit_offset() -> Vector3:
	var horizontal: float = cos(orbit_pitch) * _default_distance
	return Vector3(
		sin(orbit_yaw) * horizontal,
		sin(orbit_pitch) * _default_distance,
		cos(orbit_yaw) * horizontal
	)


## Shortens the arm when the straight line from the shoulder to the camera crosses a wall
## or large prop. A ray is deliberate here: it is one physics query per frame, it cannot
## climb over low kerbs the way a sphere cast can, and it keeps the camera exactly on the
## authored line instead of letting the collision shape redefine the framing.
func _resolve_collision(pivot: Vector3, wanted_offset: Vector3) -> Vector3:
	var wanted: Vector3 = pivot + wanted_offset
	var world: World3D = get_world_3d()
	if world == null:
		return wanted
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	if space == null:
		return wanted
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		pivot, wanted, collision_mask
	)
	query.collide_with_areas = false
	query.hit_from_inside = false
	if _target is CollisionObject3D:
		query.exclude = [(_target as CollisionObject3D).get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return wanted
	var position: Vector3 = hit.get("position", wanted) as Vector3
	var safe_distance: float = pivot.distance_to(position) - collision_margin
	safe_distance = maxf(MIN_COLLISION_DISTANCE, safe_distance)
	if safe_distance >= wanted_offset.length():
		return wanted
	return pivot + wanted_offset.normalized() * safe_distance


func _place_at(position: Vector3) -> void:
	global_position = position


func _face(look_target: Vector3) -> void:
	if global_position.distance_squared_to(look_target) <= 0.000001:
		return
	if not is_inside_tree():
		return
	look_at(look_target, Vector3.UP)
