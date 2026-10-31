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
    player.wear_baseball_cap = bool(profile["baseball_cap"])
    player.cap_crown_color = profile["cap_crown"] as Color
    player.cap_panel_color = profile["cap_panel"] as Color
    player.cap_brim_color = profile["cap_brim"] as Color
    player.cap_emblem_color = profile["cap_emblem"] as Color
    player.control_enabled = false
    player.face_movement = false
    player.simulate_physics = false
    player.analyze_gait = false
    add_child(player)
    for _f in FRAMES:
        await get_tree().process_frame
    # find cap
    var cap: Node3D = player.find_child("CharacterBaseballCap", true, false) as Node3D
    print("== CAP ==")
    if cap != null:
        for ch in cap.get_children():
            if ch is MeshInstance3D:
                var mi := ch as MeshInstance3D
                var aabb: AABB = mi.get_aabb()
                var wmin: Vector3 = mi.global_transform * aabb.position
                var wmax: Vector3 = mi.global_transform * (aabb.position + aabb.size)
                var mn := Vector3(minf(wmin.x,wmax.x), minf(wmin.y,wmax.y), minf(wmin.z,wmax.z))
                var mx := Vector3(maxf(wmax.x,wmin.x), maxf(wmax.y,wmin.y), maxf(wmax.z,wmin.z))
                print("  ", mi.name, " world min=", mn, " max=", mx, " size=", mx-mn, " center=", (mn+mx)*0.5)
    # head top
    var mesh_inst: MeshInstance3D = null
    for n in player.find_children("*", "MeshInstance3D", true, false):
        var mi := n as MeshInstance3D
        if mi != null and mi.name == "characterMedium":
            mesh_inst = mi
            break
    var topy := -1e9
    var miny := 1e9
    if mesh_inst != null and mesh_inst.mesh != null:
        var m: Mesh = mesh_inst.mesh
        for si in m.get_surface_count():
            for v in (m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
                var wv: Vector3 = mesh_inst.global_transform * v
                if wv.y > topy: topy = wv.y
                if wv.y < miny: miny = wv.y
    print("  head mesh top y=", topy, " bottom y=", miny)
    player.queue_free()
    for _f in 3:
        await get_tree().process_frame
