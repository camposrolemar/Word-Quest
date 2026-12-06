extends Node

func _ready() -> void:
	var packed: PackedScene = ModelLibrary.character("kenney_medium")
	var visual: Node = packed.instantiate()
	add_child(visual)
	await get_tree().process_frame
	var skel: Skeleton3D = g_find(visual) as Skeleton3D
	for bname in ["LeftLeg", "RightLeg"]:
		var idx: int = skel.find_bone(bname)
		var att: BoneAttachment3D = BoneAttachment3D.new()
		att.bone_name = bname
		skel.add_child(att)
		att.bone_idx = idx
		await get_tree().process_frame
		var b: Basis = att.global_transform.basis
		print("%s basis X=%s Y=%s Z=%s" % [bname, str(b.x), str(b.y), str(b.z)])
		att.queue_free()
	get_tree().quit(0)

func g_find(node: Node) -> Node:
	if node is Skeleton3D:
		return node
	for c in node.get_children():
		var r: Node = g_find(c)
		if r != null:
			return r
	return null
