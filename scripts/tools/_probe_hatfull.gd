extends Node3D
const FRAMES: int = 30
func _ready() -> void:
    await _probe()
    get_tree().quit(0)
func _probe() -> void:
    var glb: PackedScene = load("res://assets/models/hats/hat_set.glb") as PackedScene
    var inst: Node = glb.instantiate()
    add_child(inst)
    for _f in FRAMES:
        await get_tree().process_frame
    print("=== ALL MESH INSTANCES ===")
    for n in inst.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        if mi == null: continue
        var aabb: AABB = mi.get_aabb()
        print(mi.name, " | node pos=", mi.position, " | mesh aabb P=", aabb.position, " S=", aabb.size)
        # material
        var mat = mi.material_override
        if mat == null and mi.mesh != null:
            mat = mi.mesh.surface_get_material(0)
        print("   material: ", mat)
    print("=== NODE HIERARCHY (non-mesh) ===")
    _dump(inst, 0)
    inst.queue_free()
    for _f in 3:
        await get_tree().process_frame
func _dump(node: Node, depth: int) -> void:
    var indent: String = ""
    for _i in depth: indent += "  "
    if not (node is MeshInstance3D):
        print(indent + node.name + " (" + node.get_class() + ") pos=" + str(node.position if node is Node3D else Vector3.ZERO))
    for c in node.get_children():
        _dump(c, depth+1)
