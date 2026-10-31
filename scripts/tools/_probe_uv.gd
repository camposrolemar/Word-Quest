extends Node3D
const FRAMES: int = 10
func _ready() -> void:
    await _probe()
    get_tree().quit(0)
func _probe() -> void:
    var packed: PackedScene = load("res://assets/models/characters/kenney/characterMedium.fbx") as PackedScene
    if packed == null:
        print("could not load FBX")
        return
    var inst: Node = packed.instantiate()
    add_child(inst)
    for _f in FRAMES:
        await get_tree().process_frame
    # find mesh instance
    var mi: MeshInstance3D = null
    for n in inst.find_children("*", "MeshInstance3D", true, false):
        mi = n as MeshInstance3D
        if mi != null and mi.mesh != null:
            break
    if mi == null:
        print("no mesh found")
        inst.queue_free()
        return
    print("mesh name: ", mi.name)
    print("mesh class: ", mi.mesh.get_class())
    # get UV array
    var mesh: Mesh = mi.mesh
    var arrays: Array = mesh.surface_get_arrays(0)
    var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    print("uv count: ", uvs.size())
    # render UV point cloud to an image
    var img: Image = Image.create(1024, 1024, false, Image.FORMAT_RGBA8)
    img.fill(Color(0.15, 0.15, 0.15, 1.0))
    for uv in uvs:
        var x: int = clampi(int(uv.x * 1023.0), 0, 1023)
        var y: int = clampi(int((1.0 - uv.y) * 1023.0), 0, 1023)  # flip Y
        img.set_pixel(x, y, Color(0.4, 0.8, 1.0, 1.0))
    # Also draw the original texture as background? No, just UV dots.
    var path: String = "C:/Maglambing-Word-Quest/build/textures/kenney_uv_layout.png"
    img.save_png(path)
    print("saved UV layout to: ", path)
    inst.queue_free()
    for _f in 3:
        await get_tree().process_frame
