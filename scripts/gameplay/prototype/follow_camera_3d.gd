class_name PrototypeFollowCamera3D
extends Node3D
## Temporary third-person camera rig for the Cartoon 3D prototype.
##
## Deliberately a plain smoothed follow rig rather than a `SpringArm3D`: the prototype
## has no occluders worth colliding against yet, and a fixed offset makes the review
## screenshots reproducible frame to frame.

const LOOK_HEIGHT: float = 1.15

@export var target_path: NodePath
@export var offset: Vector3 = Vector3(0.0, 7.0, 9.5)
@export var follow_smoothing: float = 6.0
@export var yaw_offset_degrees: float = 0.0

## Set while the prototype takes fixed review screenshots, so _process does not drag the
## camera away from the pose the capture code just set.
var follow_paused: bool = false

var _target: Node3D


func _ready() -> void:
	_target = get_node_or_null(target_path) as Node3D
	if _target == null:
		push_warning("PrototypeFollowCamera3D: no target at '%s'" % str(target_path))


func _process(delta: float) -> void:
	if _target == null or follow_paused:
		return
	var rotated_offset: Vector3 = offset.rotated(Vector3.UP, deg_to_rad(yaw_offset_degrees))
	var wanted: Vector3 = _target.global_position + rotated_offset
	var weight: float = clampf(follow_smoothing * delta, 0.0, 1.0)
	global_position = global_position.lerp(wanted, weight)
	look_at(_target.global_position + Vector3(0.0, LOOK_HEIGHT, 0.0), Vector3.UP)


## Snaps the rig onto the target immediately. Used before a screenshot so the review
## image is not taken mid-interpolation.
func snap_to_target() -> void:
	if _target == null:
		return
	global_position = _target.global_position + offset.rotated(Vector3.UP, deg_to_rad(yaw_offset_degrees))
	look_at(_target.global_position + Vector3(0.0, LOOK_HEIGHT, 0.0), Vector3.UP)
