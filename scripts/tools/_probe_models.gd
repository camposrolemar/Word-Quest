extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var names: Array[String] = ["purse_bag_quaternius", "beach_ball_normalgamer", "book2_open_quaternius", "cottage_creativetrio", "farmer_quaternius", "worker_quaternius", "casual2_quaternius", "key_quaternius", "hoe_creativetrio"]
	for file_name: String in names:
		var path: String = "res://assets/models/story_props/%s.glb" % file_name
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			print("MODEL ", file_name, " LOAD FAILED")
			continue
		var aabb: AABB = ModelLibrary.bounds_of(packed)
		print("MODEL ", file_name, " AABB size=", aabb.size, " centre=", aabb.get_center())
		var inst: Node = packed.instantiate()
		_dump(inst, 0)
		inst.free()
	quit(0)


func _dump(node: Node, depth: int) -> void:
	var info: String = node.name
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mats: Array[String] = []
		if mi.mesh != null:
			for s: int in mi.mesh.get_surface_count():
				var m: Material = mi.mesh.surface_get_material(s)
				mats.append(str(m.get("resource_name")) if m != null else "null")
		info += " [mesh surfaces=%s mats=%s]" % [str(mi.mesh.get_surface_count()) if mi.mesh != null else "-1", str(mats)]
	if node is Skeleton3D:
		var sk: Skeleton3D = node as Skeleton3D
		var bones: Array[String] = []
		for i: int in sk.get_bone_count():
			bones.append(sk.get_bone_name(i))
		info += " [bones=%s]" % str(bones)
	if node is AnimationPlayer:
		var ap: AnimationPlayer = node as AnimationPlayer
		var anims: Array[String] = []
		for lib_name: String in ap.get_animation_library_list():
			var lib: AnimationLibrary = ap.get_animation_library(lib_name)
			for a: String in lib.get_animation_list():
				anims.append(a)
		info += " [anims=%s]" % str(anims)
	if depth <= 3:
		print("  ".repeat(depth), info)
	for child: Node in node.get_children():
		_dump(child, depth + 1)
