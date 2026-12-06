class_name FootAlignmentMeasure
extends RefCounted
## TEST/TOOL ONLY. Measures the orientation and height of the rendered shoe in world space.
##
## A bone's own rotation cannot answer "is the shoe flat on the ground": on this rig the
## ankle->toe bone slopes 36.7 degrees down in the idle pose while the shoe sole is flat, so
## aiming that bone level tips the shoe up by 37 degrees. The only trustworthy source is the shoe
## mesh itself, skinned by the same bind pose the renderer uses.
##
## The carrier is found from the geometry rather than from names or bind order. On Kenney's rig the
## skin's bind names are the *IK control* bones' names (`LeftFootCtrl`), and those controls never
## move, so a name-based or identity-based guess reproduces the standing mesh perfectly and still
## fails to follow the animation. The carrier is therefore restricted to bones the clip actually
## rotates, and chosen by how closely it reproduces the authored standing mesh.
##
## `tilt` is the sole's angle from the ground plane in degrees: positive means the toes are up.
## `low` is the world height of the lowest shoe vertex.

## Vertices below this world height in the authored standing pose are shoe geometry.
const SHOE_HEIGHT: float = 0.06
## The lowest fraction of the shoe's own height is its sole.
const SOLE_BAND: float = 0.35


## Shoes and their carriers, or `{"ok": false, "reason": ...}` (plus whatever was found) when the
## rig does not expose what this needs.
static func prepare(player: Player3D, clip: String, idle_clip: String) -> Dictionary:
	var skeleton: Skeleton3D = player._skeleton
	var anim: AnimationPlayer = player._animation_player
	if skeleton == null or anim == null or not anim.has_animation(clip):
		return {"ok": false, "reason": "no skeleton or clip", "shoes": []}
	var mesh_node: MeshInstance3D = null
	for node: Node in player.find_children("*", "MeshInstance3D", true, false):
		var candidate: MeshInstance3D = node as MeshInstance3D
		if candidate.mesh != null and candidate.skin != null:
			mesh_node = candidate
			break
	if mesh_node == null:
		return {"ok": false, "reason": "no skinned character mesh", "shoes": []}
	var moving: Array[bool] = _moving_bones(skeleton, anim, clip)
	# The carrier is chosen against the authored standing pose, so it has to be applied after the
	# scan above, which seeks the clip.
	if idle_clip != "" and anim.has_animation(idle_clip):
		anim.play(idle_clip, 0.0)
		anim.seek(0.0, true)
		skeleton.force_update_all_bone_transforms()
	var arrays: Array = mesh_node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var skin: Skin = mesh_node.skin
	var shoes: Array = []
	for side_index: int in 2:
		var side: String = "Left" if side_index == 0 else "Right"
		var keep: PackedVector3Array = PackedVector3Array()
		var keep_normals: PackedVector3Array = PackedVector3Array()
		for i: int in vertices.size():
			var world: Vector3 = mesh_node.global_transform * vertices[i]
			if world.y > SHOE_HEIGHT:
				continue
			if (world.x >= 0.0) != (side_index == 0):
				continue
			keep.append(vertices[i])
			keep_normals.append(normals[i] if i < normals.size() else Vector3.UP)
		var best_bone: int = -1
		var best_bind: int = -1
		var best_residual: float = INF
		for bind: int in skin.get_bind_count():
			for bone: int in skeleton.get_bone_count():
				if not moving[bone]:
					continue
				var posed: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				# Only the foot cluster, on this shoe's own side.
				if posed.origin.y > 0.20:
					continue
				if (posed.origin.x >= 0.0) != (side_index == 0):
					continue
				var rim: Transform3D = (
					mesh_node.global_transform * skeleton.get_bone_global_pose(bone)
					* skin.get_bind_pose(bind)
				)
				var residual: float = 0.0
				for vertex: Vector3 in keep:
					residual += (rim * vertex).distance_to(mesh_node.global_transform * vertex)
				residual /= float(maxi(keep.size(), 1))
				if residual < best_residual:
					best_residual = residual
					best_bone = bone
					best_bind = bind
		shoes.append({
			"side": side, "bone": best_bone, "bind": best_bind, "residual": best_residual,
			"mesh": mesh_node, "vertices": keep, "normals": keep_normals,
		})
	# The unposed shoe's own lowest point, used to sanity-check that the carrier really is the shoe
	# and not some other bone: it is compared against the skinned shoe in the standing pose, so the
	# check holds wherever the world puts the character.
	var rest_low: float = INF
	for vertex: Vector3 in vertices:
		rest_low = minf(rest_low, (mesh_node.global_transform * vertex).y)
	var ok: bool = true
	var reason: String = ""
	for shoe: Dictionary in shoes:
		var bone: int = int(shoe["bone"])
		if bone < 0 or not skeleton.get_bone_name(bone).ends_with("Foot"):
			ok = false
			reason = "shoe carrier is not a foot bone (%s)" % skeleton.get_bone_name(bone)
			continue
		# The residual is the idle pose's own displacement from the authored standing mesh: the feet
		# are staggered and splayed when standing. It is a sanity bound, not a precision claim;
		# an IK control paired with its own bind reproduces the mesh exactly and is rejected by the
		# bone-name check above.
		if float(shoe["residual"]) > 0.15:
			ok = false
			reason = "shoe carrier does not match the shoe geometry (%.3f m)" % float(shoe["residual"])
			continue
		var report: Dictionary = sample(shoe, skeleton)
		if absf(float(report["low"]) - rest_low) > 0.05:
			ok = false
			reason = "shoe does not sit where the standing mesh puts it (%.3f m off)" % (
				float(report["low"]) - rest_low
			)
	return {"ok": ok, "reason": reason, "shoes": shoes}


## The sole angle (positive toes up) and lowest shoe point of one side, in world space.
static func sample(shoe: Dictionary, skeleton: Skeleton3D) -> Dictionary:
	var mesh_node: MeshInstance3D = shoe["mesh"]
	var bone: int = int(shoe["bone"])
	var bind: int = int(shoe["bind"])
	if mesh_node == null or bone < 0 or bind < 0:
		return {"tilt": 0.0, "low": 0.0}
	var rim: Transform3D = (
		mesh_node.global_transform * skeleton.get_bone_global_pose(bone)
		* mesh_node.skin.get_bind_pose(bind)
	)
	var vertices: PackedVector3Array = shoe["vertices"]
	var normals: PackedVector3Array = shoe["normals"]
	var low: float = INF
	var high: float = -INF
	var positions: Array[Vector3] = []
	for vertex: Vector3 in vertices:
		var world: Vector3 = rim * vertex
		positions.append(world)
		low = minf(low, world.y)
		high = maxf(high, world.y)
	var sole_top: float = low + maxf(high - low, 0.0001) * SOLE_BAND
	var sole_up: Vector3 = Vector3.ZERO
	for i: int in positions.size():
		if positions[i].y > sole_top:
			continue
		var normal: Vector3 = (rim.basis * normals[i]).normalized()
		if normal.y > 0.0:
			continue
		sole_up -= normal
	if sole_up.length_squared() < 1e-8:
		sole_up = (rim.basis * Vector3.UP).normalized()
	sole_up = sole_up.normalized()
	if sole_up.y < 0.0:
		sole_up = -sole_up
	var ankle: Vector3 = skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	# The foot's own horizontal heading, from its ankle towards its toes. Used only to give the tilt
	# a sign: with the toes down, the sole's up-normal leans towards them.
	var toe: Vector3 = ankle + (rim.basis * Vector3.FORWARD)
	var toe_bone: int = skeleton.find_bone(str(shoe["side"]) + "Toes")
	if toe_bone >= 0:
		toe = skeleton.global_transform * skeleton.get_bone_global_pose(toe_bone).origin
	var along: Vector3 = toe - ankle
	var lean: float = -signf(sole_up.dot(along - Vector3.UP * along.y))
	return {
		"tilt": rad_to_deg(acos(clampf(sole_up.y, -1.0, 1.0))) * lean,
		"low": low,
	}


## Per-phase samples of both shoes across one cycle of `clip`.
static func phases(
	player: Player3D, clip: String, shoes: Array, count: int
) -> Dictionary:
	var skeleton: Skeleton3D = player._skeleton
	var anim: AnimationPlayer = player._animation_player
	var animation: Animation = anim.get_animation(clip)
	var out: Dictionary = {"tilt": [[], []], "low": [[], []], "ankle": [[], []]}
	anim.play(clip, 0.0)
	for step: int in count:
		anim.seek(animation.length * float(step) / float(count), true)
		skeleton.force_update_all_bone_transforms()
		for side_index: int in 2:
			var report: Dictionary = sample(shoes[side_index], skeleton)
			(out["tilt"][side_index] as Array).append(float(report["tilt"]))
			(out["low"][side_index] as Array).append(float(report["low"]))
			var foot: int = skeleton.find_bone(str(shoes[side_index]["side"]) + "Foot")
			var ankle: Vector3 = (
				skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin
				if foot >= 0 else Vector3.ZERO
			)
			(out["ankle"][side_index] as Array).append(ankle.y)
	return out


## The sample indices where a foot is planted: its ankle within 4 mm of its own lowest point.
static func stance(ankle: Array) -> Array[int]:
	var lowest: float = INF
	for value: float in ankle:
		lowest = minf(lowest, value)
	var out: Array[int] = []
	for index: int in ankle.size():
		if float(ankle[index]) <= lowest + 0.004:
			out.append(index)
	return out


## Bones whose local rotation changes over `clip`. An unkeyed IK control bone reproduces the
## standing mesh exactly when paired with its own bind pose, but it cannot carry an animation.
static func _moving_bones(skeleton: Skeleton3D, anim: AnimationPlayer, clip: String) -> Array[bool]:
	var moving: Array[bool] = []
	var first: Array[Quaternion] = []
	for _bone: int in skeleton.get_bone_count():
		moving.append(false)
		first.append(Quaternion.IDENTITY)
	var animation: Animation = anim.get_animation(clip)
	var count: int = 8
	for sample_index: int in count:
		anim.seek(animation.length * float(sample_index) / float(count), true)
		skeleton.force_update_all_bone_transforms()
		for bone: int in skeleton.get_bone_count():
			var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
			if sample_index == 0:
				first[bone] = rotation
			elif first[bone].angle_to(rotation) > 0.0175:
				moving[bone] = true
	return moving
