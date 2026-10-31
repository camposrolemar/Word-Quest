extends SceneTree

func _init() -> void:
	var packed: PackedScene = load("res://assets/models/characters/kenney/characterMedium.fbx") as PackedScene
	print("packed=", packed)
	if packed == null:
		quit()
		return
	var inst: Node = packed.instantiate()
	print("inst class=", inst.get_class())
	# find mesh instances
	var meshes: Array = []
	_collect_meshes(inst, meshes)
	print("mesh count=", meshes.size())
	for m in meshes:
		var mi: MeshInstance3D = m
		print("mesh=", mi.name, " surfaces=", mi.mesh.get_surface_count() if mi.mesh != null else 0)
	quit()

func _collect_meshes(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_meshes(c, out)
