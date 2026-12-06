extends Node3D
## MEASUREMENT ONLY. Reports the real shoe sole orientation of the production avatars.
##
## This is not a gait author and it changes nothing. It loads the shipped `Player3D` through the
## production character profile, takes the shoe geometry out of the character mesh, skins it with
## the rig's own bind pose (the same matrix the renderer uses), and measures the sole plane in
## world space while each authored clip plays.
##
## Why the mesh and not a bone: on this rig the ankle->toe bone points 36.7 degrees *down* in the
## idle pose while the shoe sole is flat on the ground, so a bone axis says nothing about the
## rendered shoe. Only the mesh can say what the learner actually sees.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 640x360 \
##       scenes/tools/foot_alignment_probe.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
## Vertices below this world height in the authored standing pose are shoe geometry.
const SHOE_HEIGHT: float = 0.06
## The lowest fraction of the shoe's own height is its sole.
const SOLE_BAND: float = 0.35
const PHASES: int = 24

var _lines: PackedStringArray = PackedStringArray()
## Per side: shoe vertices and normals in mesh space, the bind that carries them, the mesh node.
var _shoes: Array = []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in ["boy", "girl"]:
		await _probe(character_id)
	print("")
	print("FOOT ALIGNMENT PROBE")
	for line: String in _lines:
		print(line)
	get_tree().quit(0)


func _probe(character_id: String) -> void:
	GameState.set_profile("Probe", character_id)
	var player: Player3D = Player3D.new()
	VillageWorld.configure_avatar(player, character_id)
	player.control_enabled = false
	player.simulate_physics = false
	player.analyze_gait = true
	add_child(player)
	await get_tree().process_frame
	var skeleton: Skeleton3D = player._skeleton
	if skeleton == null:
		_lines.append("%s: NO SKELETON" % character_id)
		return

	_lines.append("")
	_lines.append("================ %s ================" % character_id.to_upper())
	var idle_clip: String = player._find_clip(Player3D.IDLE_CLIPS)
	var anim: AnimationPlayer = player._animation_player
	anim.play(idle_clip, 0.0)
	anim.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()
	_lines.append("idle_clip=%s model_scale=%.3f" % [idle_clip, player.model_scale])

	_shoes = _collect_shoes(player, skeleton, anim, idle_clip)
	for side_index: int in 2:
		var entry: Dictionary = _shoes[side_index]
		_lines.append("  %-5s shoe vertices=%d bone=%s bind=%d residual=%.4f m rest_sole=%s" % [
			"left" if side_index == 0 else "right",
			(entry["vertices"] as PackedVector3Array).size(),
			skeleton.get_bone_name(int(entry["bone"])),
			int(entry["bind"]), float(entry.get("residual", -1.0)), str(entry["sole"]),
		])
	var skin: Skin = (_shoes[0] as Dictionary)["mesh"].skin if (_shoes[0] as Dictionary)["mesh"] != null else null
	if skin != null:
		var names: PackedStringArray = PackedStringArray()
		for bind: int in mini(skin.get_bind_count(), 12):
			names.append("%d:%s" % [bind, str(skin.get_bind_name(bind))])
		_lines.append("  bind names: %s" % ", ".join(names))

	_lines.append("")
	_lines.append("-- idle reference --")
	for side_index: int in 2:
		var report: Dictionary = _measure(skeleton, side_index)
		_lines.append("  %-5s tilt=%+.1f deg sole_low=%.4f" % [
			"left" if side_index == 0 else "right", float(report["tilt"]), float(report["low"]),
		])

	for clip: String in [player.walk_clip(), player.stroll_clip()]:
		if clip == "":
			continue
		_lines.append("")
		_lines.append("-- clip %s (length %.3f s) --" % [clip, anim.get_animation(clip).length])
		anim.play(clip, 0.0)
		var length: float = anim.get_animation(clip).length
		for step: int in PHASES:
			anim.seek(length * float(step) / float(PHASES), true)
			skeleton.force_update_all_bone_transforms()
			var fields: PackedStringArray = PackedStringArray()
			for side_index: int in 2:
				var report: Dictionary = _measure(skeleton, side_index)
				fields.append("%s tilt=%+6.1f low=%+.4f" % [
					"L" if side_index == 0 else "R",
					float(report["tilt"]), float(report["low"]),
				])
			_lines.append("  phase %02d  %s   %s" % [step, fields[0], fields[1]])
	anim.play(idle_clip, 0.0)
	anim.seek(0.0, true)
	player.queue_free()
	await get_tree().process_frame


## The shoe geometry of each side, with the bind pose that rigidly carries it.
##
## Vertices come from the mesh's authored standing pose. The bind that owns a side is the one whose
## rest joint sits at that foot's ankle, found by comparing the bind's own rest position with the
## posed idle ankle -- no bone name and no bind order is assumed.
func _collect_shoes(
	player: Player3D, skeleton: Skeleton3D, anim: AnimationPlayer, idle_clip: String
) -> Array:
	var result: Array = []
	for side_index: int in 2:
		result.append({
			"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "bind": -1,
			"mesh": null, "sole": Vector3.UP,
		})
	var mesh_node: MeshInstance3D = null
	for node: Node in player.find_children("*", "MeshInstance3D", true, false):
		var candidate: MeshInstance3D = node as MeshInstance3D
		if candidate.mesh != null and candidate.skin != null:
			mesh_node = candidate
			break
	if mesh_node == null:
		return result
	var skin: Skin = mesh_node.skin
	for side_index: int in 2:
		(result[side_index] as Dictionary)["mesh"] = mesh_node

	var arrays: Array = mesh_node.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	# Which (bone, bind) pair actually carries the shoe: the one that reproduces the authored
	# standing mesh most closely. The bind names on this rig are control-bone names, so both the
	# order and the names are unreliable; the geometry is not.
	var moving: Array[bool] = _moving_bones(skeleton, anim, player.walk_clip())
	anim.play(idle_clip, 0.0)
	anim.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()
	for side_index: int in 2:
		var keep_check: PackedVector3Array = PackedVector3Array()
		for i: int in vertices.size():
			var world: Vector3 = mesh_node.global_transform * vertices[i]
			if world.y <= SHOE_HEIGHT and (world.x >= 0.0) == (side_index == 0):
				keep_check.append(vertices[i])
		var best_bone: int = -1
		var best_bind: int = -1
		var best_residual: float = INF
		for bind: int in skin.get_bind_count():
			for bone: int in skeleton.get_bone_count():
				if not moving[bone]:
					continue
				var posed: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
				if posed.origin.y > 0.20:
					continue
				if (posed.origin.x >= 0.0) != (side_index == 0):
					continue
				var rim: Transform3D = mesh_node.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind)
				var residual: float = 0.0
				for vertex: Vector3 in keep_check:
					var want: Vector3 = mesh_node.global_transform * vertex
					residual += (rim * vertex).distance_to(want)
				residual /= float(maxi(keep_check.size(), 1))
				if residual < best_residual:
					best_residual = residual
					best_bone = bone
					best_bind = bind
		(result[side_index] as Dictionary)["bone"] = best_bone
		(result[side_index] as Dictionary)["bind"] = best_bind
		(result[side_index] as Dictionary)["residual"] = best_residual
	for side_index: int in 2:
		var entry: Dictionary = result[side_index]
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
		entry["vertices"] = keep
		entry["normals"] = keep_normals
		# The sole's own up direction in the authored pose: the bottom face's normals, flipped.
		var sole: Vector3 = Vector3.ZERO
		var low: float = INF
		for i: int in keep.size():
			low = minf(low, (mesh_node.global_transform * keep[i]).y)
		for i: int in keep.size():
			var world: Vector3 = mesh_node.global_transform * keep[i]
			if world.y > low + 0.01:
				continue
			var normal: Vector3 = (mesh_node.global_transform.basis * keep_normals[i]).normalized()
			if normal.y < 0.0:
				sole -= normal
		if sole.length_squared() > 1e-8:
			entry["sole"] = sole.normalized()
	return result


## Bones whose local rotation changes over `clip`. An unkeyed IK control bone is a plausible-looking
## carrier -- paired with its own bind pose it reproduces the standing mesh exactly -- but it never
## moves, so it cannot be the bone the rendered shoe follows.
func _moving_bones(skeleton: Skeleton3D, anim: AnimationPlayer, clip: String) -> Array[bool]:
	var moving: Array[bool] = []
	var first: Array[Quaternion] = []
	for _bone: int in skeleton.get_bone_count():
		moving.append(false)
		first.append(Quaternion.IDENTITY)
	if anim == null or clip == "" or not anim.has_animation(clip):
		return moving
	var animation: Animation = anim.get_animation(clip)
	var count: int = 8
	for sample: int in count:
		anim.seek(animation.length * float(sample) / float(count), true)
		skeleton.force_update_all_bone_transforms()
		for bone: int in skeleton.get_bone_count():
			var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
			if sample == 0:
				first[bone] = rotation
			elif first[bone].angle_to(rotation) > 0.0175:
				moving[bone] = true
	return moving


## World-space sole report for one side: the angle its sole makes with the ground (positive is toes
## up) and the world height of the lowest shoe point.
func _measure(skeleton: Skeleton3D, side_index: int) -> Dictionary:
	var entry: Dictionary = _shoes[side_index]
	var mesh_node: MeshInstance3D = entry["mesh"]
	if mesh_node == null:
		return {"tilt": 0.0, "low": 0.0}
	var skin: Skin = mesh_node.skin
	var bind: int = int(entry["bind"])
	var vertices: PackedVector3Array = entry["vertices"]
	if bind < 0 or vertices.is_empty():
		return {"tilt": 0.0, "low": 0.0}
	var bone: int = int(entry["bone"])
	if bone < 0:
		return {"tilt": 0.0, "low": 0.0}
	# The renderer's chain: mesh transform * bone global pose * inverse bind pose * vertex.
	var rim: Transform3D = (
		mesh_node.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind)
	)
	var low: float = INF
	var high: float = -INF
	var positions: Array[Vector3] = []
	for vertex: Vector3 in vertices:
		var world: Vector3 = rim * vertex
		positions.append(world)
		low = minf(low, world.y)
		high = maxf(high, world.y)
	var sole_top: float = low + maxf(high - low, 0.0001) * SOLE_BAND
	var normals: PackedVector3Array = entry["normals"]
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
	var side: String = "Left" if side_index == 0 else "Right"
	var along: Vector3 = _bone_world(skeleton, side + "Toes") - _bone_world(skeleton, side + "Foot")
	var lean: float = -signf(sole_up.dot(along - Vector3.UP * along.y))
	return {
		"tilt": rad_to_deg(acos(clampf(sole_up.y, -1.0, 1.0))) * lean,
		"low": low,
	}


## Which bone carries a bind. The bind's rest joint is compared with each bone's rest joint; the
## skin's bind indices are not bone indices on this rig, so the match is by rest transform, not by
## order.
func _bone_for_bind(skeleton: Skeleton3D, mesh_node: MeshInstance3D, bind: int) -> int:
	var rest: Transform3D = mesh_node.global_transform * mesh_node.skin.get_bind_pose(bind).affine_inverse()
	var best: int = -1
	var best_distance: float = INF
	for bone: int in skeleton.get_bone_count():
		var posed: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
		var distance: float = posed.origin.distance_to(rest.origin)
		if distance < best_distance:
			best_distance = distance
			best = bone
	return best


func _bone_world(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var bone: int = skeleton.find_bone(bone_name)
	if bone < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
