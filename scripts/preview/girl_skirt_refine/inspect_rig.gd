extends Node3D
## READ-ONLY rig probe for the back-panel skinning prototype: prints the Girl skeleton's
## bone list, hierarchy and the leg bones' bind data, so weights can be authored against
## real bone names and real joint positions instead of guesses.

const MEASURE_SCRIPT: GDScript = preload("res://scripts/preview/school_skirt_final/skirt_fit_measure.gd")


func _ready() -> void:
	var player: Player3D = Player3D.new()
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	VillageWorld.configure_avatar(player, "girl")
	add_child(player)
	await get_tree().process_frame
	await get_tree().process_frame

	var skeleton: Skeleton3D = MEASURE_SCRIPT.find_skeleton(player)
	if skeleton == null:
		print("NO SKELETON")
		get_tree().quit(1)
		return
	print("skeleton '%s' bones=%d" % [skeleton.name, skeleton.get_bone_count()])
	for index: int in skeleton.get_bone_count():
		var parent: int = skeleton.get_bone_parent(index)
		print("  [%2d] %-28s parent=%-28s rest_origin=%s" % [
			index,
			skeleton.get_bone_name(index),
			"--" if parent < 0 else skeleton.get_bone_name(parent),
			str(skeleton.get_bone_rest(index).origin),
		])

	var hips: int = skeleton.find_bone("Hips")
	print("hips idx=%d global_origin=%s" % [hips, str(skeleton.get_bone_global_pose(hips).origin)])
	for marker: String in ["UpLeg", "Leg", "Foot"]:
		for index: int in skeleton.get_bone_count():
			if skeleton.get_bone_name(index).contains(marker):
				var pose: Transform3D = skeleton.get_bone_global_pose(index)
				var rest: Transform3D = skeleton.get_bone_global_rest(index)
				print("  %-10s idx=%2d pos=%s rest=%s scale=%s" % [
					skeleton.get_bone_name(index), index,
					str(pose.origin), str(rest.origin), str(pose.basis.get_scale()),
				])

	var meshes: Array[MeshInstance3D] = MEASURE_SCRIPT.collect_skinned_meshes(player)
	print("skinned meshes: %d" % meshes.size())
	for body: MeshInstance3D in meshes:
		var skin: Skin = body.get_skin()
		print("  '%s' surfaces=%d skin_binds=%s" % [
			body.name, body.mesh.get_surface_count(),
			"none" if skin == null else str(skin.get_bind_count()),
		])
		var map: Dictionary = MEASURE_SCRIPT.mesh_bone_map(body, skeleton)
		for key: int in map:
			print("      bind %d -> bone %s" % [key, skeleton.get_bone_name(int(map[key]))])

	var skirt: Node3D = null
	for child: Node in skeleton.get_children():
		if child is BoneAttachment3D and String(child.name).contains("Skirt"):
			skirt = child as Node3D
	if skirt != null:
		print("skirt attachment '%s' scale=%s pos=%s" % [
			skirt.name, str(skirt.global_transform.basis.get_scale()), str(skirt.global_position),
		])
	get_tree().quit(0)
