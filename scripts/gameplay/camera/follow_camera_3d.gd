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
## Zoom limits for the wheel/pinch controls, in metres from the shoulder pivot. The authored
## arm (`offset`) is both the startup distance and what RESET restores; these only bound how
## far the learner's own zoom may travel from it. The floor also respects the collision arm's
## minimum, so the lens can never be zoomed into the avatar's head.
@export var min_zoom_distance: float = 2.5
@export var max_zoom_distance: float = 14.0
## How fast the arm eases toward the zoom target (exponential rate, per second). Wheel and
## pinch set the target instantly; this is what makes the travel smooth instead of stepped.
const ZOOM_SMOOTHING: float = 8.0
## Physics layer carrying ONLY camera-occluder colliders (roofs, ceilings, gables).
## Builders register those meshes here instead of on the world layer: the player never
## collides with them (mask 1), and the camera's occlusion ray is the only query on this
## layer. The arm-shortening ray keeps its own mask, so fading can never remove a wall
## the arm still respects.
const OCCLUDER_LAYER: int = 2
## Alpha a faded occluder settles at: a ghost of the geometry stays visible so the
## building still reads as a building, without hiding the learner or the room.
const OCCLUDER_FADE_ALPHA: float = 0.15
## How fast a fade approaches its target (exponential rate, per second).
const OCCLUDER_FADE_RATE: float = 6.0
## Seconds an occluder must stay clear of the sight line before it fades back in. Without
## this hysteresis a camera hovering on a roof edge strobes the mesh every frame.
const OCCLUDER_RESTORE_DELAY: float = 0.25
const OCCLUDER_GROUP: String = "camera_occluders"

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

## The collision ray's query and exclude list, built once and re-pointed every frame. The
## rig casts once per `_process`, so allocating a fresh query (and a fresh one-element RID
## array) sixty times a second was pure garbage for a ray that never changes shape.
var _collision_query: PhysicsRayQueryParameters3D = null
var _collision_exclude: Array[RID] = []

var _recentering: bool = false
var _recenter_elapsed: float = 0.0
var _recenter_from_yaw: float = 0.0
var _recenter_to_yaw: float = 0.0
var _recenter_from_pitch: float = 0.0
var _recenter_to_pitch: float = 0.0
var _recenter_from_distance: float = 0.0
## Learner zoom (wheel/pinch): target set instantly by input, current eased toward it.
## Both start at the authored distance and are reset whenever the authored pose is
## refreshed (location framing, capture snap), so a location always opens at its framing.
var _zoom_current: float = 1.0
var _zoom_target: float = 1.0

## --- indoor profile ------------------------------------------------------------
## 0 = fully outdoor (authored framing), 1 = fully indoors (the active zone's profile).
## Moves toward its target at the zone's transition rate, so doorways ease instead of
## snapping. The profile values are cached from the last zone seen, so they remain valid
## while the blend is still travelling back out.
var _indoor_blend: float = 0.0
var _indoor_target: float = 0.0
var _profile_distance: float = 3.5
var _profile_pitch: float = 0.0
var _profile_max_pitch: float = 0.0
var _profile_look_height: float = LOOK_HEIGHT
var _profile_smoothing: float = 10.0
var _profile_transition: float = 0.55
var _zones: Array[CameraInteriorZone] = []

## --- occlusion fading ------------------------------------------------------------
## Mesh instance id -> {mesh, orig, faded, alpha, clear_time}. Entries exist only while
## a mesh is fading or faded; a restored mesh loses its entry and its original material.
var _occluder_state: Dictionary = {}
var _occluders: Array[MeshInstance3D] = []
var _occlusion_query: PhysicsRayQueryParameters3D = null
var _occlusion_exclude: Array[RID] = []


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

	_update_interior(delta)
	_update_recenter(delta)
	# Entering a building lowers the pitch ceiling; clamp now so the blend travelling
	# in cannot leave the lens above the ceiling the zone just ducked under.
	orbit_pitch = clampf(orbit_pitch, deg_to_rad(min_pitch_degrees), _effective_max_pitch())
	if not _recentering:
		# Ease the arm toward the learner's zoom target, capped by the indoor profile
		# while indoors. Skipped during a reset swing, which drives the distance itself.
		var desired_zoom: float = _zoom_target
		if _indoor_blend > 0.001:
			var cap: float = lerpf(max_zoom_distance, _profile_distance, _indoor_blend)
			desired_zoom = minf(desired_zoom, cap)
		_zoom_current = lerpf(
			_zoom_current, desired_zoom, 1.0 - exp(-ZOOM_SMOOTHING * delta)
		)

	var wanted_pivot: Vector3 = _target.global_position + Vector3(0.0, _effective_look_height(), 0.0)
	# Exponential smoothing is frame-rate independent. The old linear `lerp` changed its
	# amount of lag every time the display cadence changed, which is one of the ways a
	# follow camera can feel different on a phone than in the editor.
	var weight: float = 1.0 - exp(-_effective_follow_smoothing() * delta)
	_pivot = _pivot.lerp(wanted_pivot, weight)
	_look_smoothed = _look_smoothed.lerp(look_offset, weight)

	var wanted_offset: Vector3 = _orbit_offset()
	var resolved: Vector3 = _resolve_collision(_pivot, wanted_offset)
	var resolved_distance: float = _pivot.distance_to(resolved)
	if resolved_distance < _zoom_current - 0.001:
		# A wall may appear between frames. Pull in at once; being one frame late is a clip.
		# The ray resolves against the zoomed arm, so zooming out into a wall still
		# shortens exactly as the authored arm does — zoom cannot bypass collision.
		_arm_distance = minf(_arm_distance, resolved_distance)
	else:
		_arm_distance = lerpf(
			_arm_distance, _zoom_current, 1.0 - exp(-ARM_RECOVERY_SMOOTHING * delta)
		)
	var direction: Vector3 = wanted_offset.normalized()
	_place_at(_pivot + direction * _arm_distance)
	var look_target: Vector3 = _pivot + _look_smoothed
	_face(look_target)
	_update_occlusion(delta)


## Re-reads the authored arm and makes it the default orbit. Called when the scene applies
## its camera framing and by `snap_to_target()`, so a capture pose is always the authored one.
func refresh_default_pose() -> void:
	var horizontal: float = Vector2(offset.x, offset.z).length()
	var vertical: float = offset.y - LOOK_HEIGHT
	_default_distance = maxf(0.5, sqrt(horizontal * horizontal + vertical * vertical))
	_arm_distance = _default_distance
	_zoom_current = _default_distance
	_zoom_target = _default_distance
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
	# First-person mode (Phase 11D): the target player owns look while its
	# head camera is active; the rig stays paused and untouched.
	if _target != null and bool(_target.get("first_person_active")):
		_target.call("fp_look_by_pixels", delta)
		return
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
		_effective_max_pitch()
	)


## Scales the zoom target by `factor` (< 1 zooms in, > 1 zooms out), clamped to the zoom
## limits. The arm itself eases toward the new target in `_process`; the collision ray
## resolves against the zoomed arm every frame, so zooming can never push the lens
## through a wall the authored arm would have stopped at. Like a drag, a zoom takes over
## from any recenter swing still in progress.
func zoom_by_factor(factor: float) -> void:
	if _target != null and bool(_target.get("first_person_active")):
		return
	if factor <= 0.0 or is_zero_approx(factor - 1.0):
		return
	_recentering = false
	var lo: float = maxf(min_zoom_distance, MIN_COLLISION_DISTANCE)
	var hi: float = maxf(max_zoom_distance, lo)
	_zoom_target = clampf(_zoom_target * factor, lo, hi)


## The arm length the learner's zoom has currently eased to, in metres. Tests and captures
## read this rather than measuring the placed camera, whose length the collision arm may
## have shortened.
func current_zoom_distance() -> float:
	return _zoom_current


## Puts the camera behind the avatar as it faces right now, at the original pitch and the
## original authored zoom distance. The swing is eased over `RECENTER_SECONDS`; a learner
## who drags or zooms during it takes control back.
func reset_behind() -> void:
	if _target == null:
		refresh_default_pose()
		return
	_recenter_from_yaw = orbit_yaw
	_recenter_from_pitch = orbit_pitch
	# The avatar's model faces +Z at rotation 0, and `Player3D` sets rotation from
	# `atan2(wish.x, wish.z)`. The camera therefore sits half a turn from that facing.
	_recenter_to_yaw = wrapf(_target.global_rotation.y + PI, -PI, PI)
	_recenter_to_pitch = _effective_default_pitch()
	_recenter_from_distance = _zoom_current
	_zoom_target = _default_distance
	_recenter_elapsed = 0.0
	_recentering = true


## Snaps the rig onto the target immediately. Used before a screenshot so the review
## image is not taken mid-interpolation.
func snap_to_target() -> void:
	if _target == null:
		return
	refresh_default_pose()
	# A capture pose is always the authored, unfaded building.
	_restore_all_occluders()
	_pivot = _target.global_position + Vector3(0.0, _effective_look_height(), 0.0)
	_look_smoothed = look_offset
	var wanted_offset: Vector3 = _orbit_offset()
	var resolved: Vector3 = _resolve_collision(_pivot, wanted_offset)
	_arm_distance = _pivot.distance_to(resolved)
	_place_at(resolved)
	_face(_pivot + _look_smoothed)


## Re-acquires the target after an external camera (first-person) drove the
## view: pivot/look snap to the target while orbit yaw/pitch/zoom are kept,
## so returning to third person resumes the learner's framing, not a reset.
func resume_follow() -> void:
	if _target == null:
		return
	_pivot = _target.global_position + Vector3(0.0, _effective_look_height(), 0.0)
	_look_smoothed = look_offset
	follow_paused = false


## Registers a visual mesh as a camera occluder: a layer-2 collider (see OCCLUDER_LAYER)
## with the mesh attached as metadata. Builders call this for roofs, ceilings and gables —
## geometry that must block the CAMERA's sight line, not the player's movement. The shape
## is given in the parent's space, exactly as the mesh's vertices are authored there.
static func register_occluder(
	parent: Node3D, mesh: MeshInstance3D, shape: Shape3D, shape_transform: Transform3D
) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = mesh.name + "_OccluderBody"
	body.collision_layer = OCCLUDER_LAYER
	body.collision_mask = 0
	body.set_meta("occluder_mesh", mesh)
	parent.add_child(body)
	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "OccluderShape"
	shape_node.shape = shape
	shape_node.transform = shape_transform
	body.add_child(shape_node)
	if not mesh.is_in_group(OCCLUDER_GROUP):
		mesh.add_to_group(OCCLUDER_GROUP)


## Indoor blend 0 (outdoor) .. 1 (fully indoors). Exposed for tests and captures.
func indoor_blend() -> float:
	return _indoor_blend


func is_indoor() -> bool:
	return _indoor_blend > 0.5


## Tracks which interior zone (if any) contains the target and eases the blend toward it.
## Zones are collected lazily and refreshed when the group size changes, the same pattern
## the collision query uses. Leaving every zone restores the authored zoom target once;
## the zoom smoothing then carries the arm back out without a snap.
func _update_interior(delta: float) -> void:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(CameraInteriorZone.GROUP)
	if nodes.size() != _zones.size():
		_zones.clear()
		for node: Node in nodes:
			var zone: CameraInteriorZone = node as CameraInteriorZone
			if zone != null:
				_zones.append(zone)
	var found: CameraInteriorZone = null
	var player_pos: Vector3 = _target.global_position
	for zone: CameraInteriorZone in _zones:
		if is_instance_valid(zone) and zone.contains_point(player_pos):
			found = zone
			break
	if found != null:
		_profile_distance = found.indoor_distance
		_profile_pitch = deg_to_rad(found.indoor_pitch_degrees)
		_profile_max_pitch = deg_to_rad(found.indoor_max_pitch_degrees)
		_profile_look_height = found.indoor_look_height
		_profile_smoothing = found.indoor_follow_smoothing
		_profile_transition = found.transition_seconds
	var new_target: float = 1.0 if found != null else 0.0
	if new_target == 0.0 and _indoor_target == 1.0:
		_zoom_target = _default_distance
	_indoor_target = new_target
	if _profile_transition > 0.001:
		_indoor_blend = move_toward(_indoor_blend, _indoor_target, delta / _profile_transition)
	else:
		_indoor_blend = _indoor_target


func _effective_max_pitch() -> float:
	return lerpf(deg_to_rad(max_pitch_degrees), _profile_max_pitch, _indoor_blend)


func _effective_default_pitch() -> float:
	return lerpf(_default_pitch, _profile_pitch, _indoor_blend)


func _effective_default_distance() -> float:
	return lerpf(_default_distance, _profile_distance, _indoor_blend)


func _effective_look_height() -> float:
	return lerpf(LOOK_HEIGHT, _profile_look_height, _indoor_blend)


func _effective_follow_smoothing() -> float:
	return lerpf(follow_smoothing, _profile_smoothing, _indoor_blend)


## Fades registered occluders that currently block the camera-to-pivot sight line and
## restores the ones that stopped blocking it. The ray walks body by body (excluding each
## hit) so a roof AND the ceiling under it can fade together. Only meshes a builder
## registered as occluders can fade — walls, pillars and furniture are never touched,
## and their layer-1 colliders keep shortening the arm regardless.
func _update_occlusion(delta: float) -> void:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(OCCLUDER_GROUP)
	if nodes.size() != _occluders.size():
		_occluders.clear()
		for node: Node in nodes:
			var mesh: MeshInstance3D = node as MeshInstance3D
			if mesh != null:
				_occluders.append(mesh)
	if _occluders.is_empty():
		if not _occluder_state.is_empty():
			_restore_all_occluders()
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	if space == null:
		return
	if _occlusion_query == null:
		_occlusion_query = PhysicsRayQueryParameters3D.create(
			global_position, _pivot, OCCLUDER_LAYER
		)
		_occlusion_query.collide_with_areas = false
		_occlusion_query.hit_from_inside = false
	var query: PhysicsRayQueryParameters3D = _occlusion_query
	query.collision_mask = OCCLUDER_LAYER
	var direction: Vector3 = _pivot - global_position
	if direction.length_squared() < 0.0001:
		return
	direction = direction.normalized()
	_occlusion_exclude.clear()
	if _target is CollisionObject3D:
		_occlusion_exclude.append((_target as CollisionObject3D).get_rid())
	var hits: Dictionary = {}
	var from: Vector3 = global_position
	for _i: int in 6:
		query.from = from
		query.to = _pivot
		query.exclude = _occlusion_exclude
		var hit: Dictionary = space.intersect_ray(query)
		if hit.is_empty():
			break
		var collider: Object = hit.get("collider") as Object
		if collider == null:
			break
		if collider.has_meta("occluder_mesh"):
			var mesh: MeshInstance3D = collider.get_meta("occluder_mesh") as MeshInstance3D
			if mesh != null and is_instance_valid(mesh):
				hits[mesh.get_instance_id()] = mesh
		if collider is CollisionObject3D:
			_occlusion_exclude.append((collider as CollisionObject3D).get_rid())
		var hit_pos: Vector3 = hit.get("position", _pivot) as Vector3
		from = hit_pos + direction * 0.05
		if (_pivot - from).dot(direction) <= 0.0:
			break
	var rate_w: float = 1.0 - exp(-OCCLUDER_FADE_RATE * delta)
	for id: Variant in hits.keys():
		_apply_occluder(hits[id] as MeshInstance3D, true, rate_w)
	var state_ids: Array = _occluder_state.keys()
	for id: Variant in state_ids:
		if hits.has(id):
			continue
		var state: Dictionary = _occluder_state.get(id, {}) as Dictionary
		var clear_time: float = float(state.get("clear_time", 0.0)) + delta
		state["clear_time"] = clear_time
		_occluder_state[id] = state
		if clear_time >= OCCLUDER_RESTORE_DELAY:
			_apply_occluder(state.get("mesh") as MeshInstance3D, false, rate_w)


## Eases one occluder's material alpha toward its target (faded when occluded, opaque
## when clear). The faded material is a per-instance duplicate created on first fade —
## the shared authored material is never modified. A fully restored mesh gets its
## original material back and leaves the state table.
func _apply_occluder(mesh: MeshInstance3D, occluded: bool, rate_w: float) -> void:
	if mesh == null or not is_instance_valid(mesh):
		return
	var id: int = mesh.get_instance_id()
	var state: Dictionary = _occluder_state.get(id, {}) as Dictionary
	if state.is_empty():
		if not occluded:
			return
		var orig: Material = mesh.material_override
		if orig == null or not (orig is StandardMaterial3D):
			return
		var faded: StandardMaterial3D = orig.duplicate() as StandardMaterial3D
		if faded == null:
			return
		faded.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		faded.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		state = {
			"mesh": mesh, "orig": orig, "faded": faded, "alpha": 1.0, "clear_time": 0.0,
		}
		_occluder_state[id] = state
		mesh.material_override = faded
	if occluded:
		state["clear_time"] = 0.0
	var target_alpha: float = OCCLUDER_FADE_ALPHA if occluded else 1.0
	var alpha: float = lerpf(float(state.get("alpha", 1.0)), target_alpha, rate_w)
	if absf(alpha - target_alpha) < 0.01:
		alpha = target_alpha
	state["alpha"] = alpha
	var faded_mat: StandardMaterial3D = state.get("faded") as StandardMaterial3D
	var orig_mat: StandardMaterial3D = state.get("orig") as StandardMaterial3D
	if faded_mat != null and orig_mat != null:
		var colour: Color = orig_mat.albedo_color
		colour.a = alpha
		faded_mat.albedo_color = colour
	if not occluded and alpha >= 0.999:
		mesh.material_override = state.get("orig") as Material
		_occluder_state.erase(id)
	else:
		_occluder_state[id] = state


func _restore_all_occluders() -> void:
	for id: Variant in _occluder_state.keys():
		var state: Dictionary = _occluder_state.get(id, {}) as Dictionary
		var mesh: MeshInstance3D = state.get("mesh") as MeshInstance3D
		if mesh != null and is_instance_valid(mesh):
			mesh.material_override = state.get("orig") as Material
	_occluder_state.clear()


func _update_recenter(delta: float) -> void:
	if not _recentering:
		return
	_recenter_elapsed += delta
	var t: float = clampf(_recenter_elapsed / RECENTER_SECONDS, 0.0, 1.0)
	var eased: float = t * t * (3.0 - 2.0 * t)
	orbit_yaw = lerp_angle(_recenter_from_yaw, _recenter_to_yaw, eased)
	orbit_pitch = lerpf(_recenter_from_pitch, _recenter_to_pitch, eased)
	_zoom_current = lerpf(_recenter_from_distance, _effective_default_distance(), eased)
	if t >= 1.0:
		_recentering = false


func _orbit_offset() -> Vector3:
	var horizontal: float = cos(orbit_pitch) * _zoom_current
	return Vector3(
		sin(orbit_yaw) * horizontal,
		sin(orbit_pitch) * _zoom_current,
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
	if _collision_query == null:
		_collision_query = PhysicsRayQueryParameters3D.create(pivot, wanted, collision_mask)
		_collision_query.collide_with_areas = false
		_collision_query.hit_from_inside = false
	var query: PhysicsRayQueryParameters3D = _collision_query
	query.from = pivot
	query.to = wanted
	query.collision_mask = collision_mask
	_collision_exclude.clear()
	if _target is CollisionObject3D:
		_collision_exclude.append((_target as CollisionObject3D).get_rid())
	query.exclude = _collision_exclude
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
