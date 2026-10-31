extends Node3D
const FRAMES: int = 30
func _ready() -> void:
    await _probe()
    get_tree().quit(0)
func _probe() -> void:
    var profile: Dictionary = CharacterProfiles.appearance("boy")
    var player: Player3D = Player3D.new()
    player.name = "Boy"
    player.character_key = str(profile["model"])
    player.skin_key = str(profile["skin"])
    player.hair_style = str(profile["hair"])
    player.model_scale = float(profile["scale"])
    player.wear_backpack = true
    player.backpack_color = profile["backpack_color"] as Color
    player.backpack_accent_color = profile["backpack_accent"] as Color
    player.control_enabled = false
    player.face_movement = false
    player.simulate_physics = false
    player.analyze_gait = false
    add_child(player)
    for _f in FRAMES:
        await get_tree().process_frame
    # find head bone
    var sk: Skeleton3D = player.find_child("Skeleton3D", true, false) as Skeleton3D
    var head_idx: int = sk.find_bone("Head")
    var head_pose: Transform3D = sk.global_transform * sk.get_bone_global_pose(head_idx)
    print("HEAD BONE origin: ", head_pose.origin)
    print("HEAD BONE basis Y: ", head_pose.basis.y)
    print("HEAD BONE basis Z: ", head_pose.basis.z)
    # load GLB and instance it as a child of the head bone attachment
    var glb: PackedScene = load("res://assets/models/hats/hat_set.glb") as PackedScene
    var glb_inst: Node = glb.instantiate()
    # find cap crown mesh
    var crown_mi: MeshInstance3D = null
    for n in glb_inst.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        if mi != null and mi.name == "Cloth cap open crown":
            crown_mi = mi
            break
    print("GLB crown mesh node global pos: ", crown_mi.global_transform.origin)
    print("GLB crown mesh aabb (local): ", crown_mi.get_aabb())
    print("GLB crown mesh vertex min/max:")
    var m: Mesh = crown_mi.mesh
    var vmin := Vector3(1e9,1e9,1e9); var vmax := Vector3(-1e9,-1e9,-1e9)
    for si in m.get_surface_count():
        for v in (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
            vmin = Vector3(minf(vmin.x,v.x), minf(vmin.y,v.y), minf(vmin.z,v.z))
            vmax = Vector3(maxf(vmax.x,v.x), maxf(vmax.y,v.y), maxf(vmax.z,v.z))
    print("  vertex min: ", vmin, " max: ", vmax)
    print("  center: ", (vmin+vmax)*0.5)
    print("  size: ", vmax-vmin)
    # Now attach GLB to head bone and see where cap lands
    var att: BoneAttachment3D = BoneAttachment3D.new()
    att.bone_name = "Head"
    att.bone_idx = head_idx
    sk.add_child(att)
    var glb2: Node = glb.instantiate()
    att.add_child(glb2)
    # position GLB so crown center aligns with head top
    # GLB crown center is at (0.365, 0.0845, 0) in GLB space
    # We need to offset so the crown sits on the head
    glb2.position = Vector3(-0.365, 0.0, 0.0)  # center X
    # scale down by 45 (bone space)
    glb2.scale = Vector3.ONE / 45.0
    for _f in 10:
        await get_tree().process_frame
    print("After attach:")
    print("  cap crown global pos: ", crown_mi.global_transform.origin if crown_mi else "n/a")
    # find the crown in the attached GLB
    var crown2: MeshInstance3D = null
    for n in glb2.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        if mi != null and mi.name == "Cloth cap open crown":
            crown2 = mi
            break
    if crown2 != null:
        print("  attached crown global pos: ", crown2.global_transform.origin)
        print("  attached crown aabb: ", crown2.get_aabb())
    glb_inst.queue_free()
    glb2.queue_free()
    att.queue_free()
    player.queue_free()
    for _f in 3:
        await get_tree().process_frame
