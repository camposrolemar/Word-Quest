extends Node

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/location_landmark_preview"

const SITES: Dictionary = {
	"home": Vector3(9.0, 0.0, 4.0),
	"road": Vector3(0.0, 0.0, -14.0),
	"church": Vector3(-11.0, 0.0, -34.0),
	"sari_sari_store": Vector3(13.0, 0.0, -54.0),
	"farm": Vector3(-13.0, 0.0, -76.0),
	"gymnasium": Vector3(13.0, 0.0, -98.0),
	"libuacan_cold_spring": Vector3(-11.0, 0.0, -118.0),
	"school": Vector3(11.0, 0.0, -140.0),
}

const LM: Dictionary = {
	"home": [["box", Vector3(1.6,1.2,1.6), Vector3(0,0.6,0), Color(0.72,0.45,0.22)], ["roof", Vector3(1.8,0.6,1.8), Vector3(0,1.5,0), Color(0.55,0.25,0.15)]],
	"road": [["cylinder", Vector3(0.3,2.0,0.3), Vector3(0,1.0,0), Color(0.55,0.55,0.55)]],
	"church": [["box", Vector3(1.6,1.4,1.6), Vector3(0,0.7,0), Color(0.92,0.90,0.85)], ["cone", Vector3(0.9,2.2,0.9), Vector3(0,2.5,0), Color(0.92,0.90,0.85)], ["cross_v", Vector3(0.15,0.7,0.15), Vector3(0,3.6,0), Color(0.60,0.40,0.15)], ["cross_h", Vector3(0.5,0.15,0.15), Vector3(0,3.3,0), Color(0.60,0.40,0.15)]],
	"sari_sari_store": [["box", Vector3(2.0,1.4,1.4), Vector3(0,0.7,0), Color(0.90,0.78,0.60)], ["awning", Vector3(2.2,0.15,0.9), Vector3(0,1.5,0.5), Color(0.90,0.30,0.25)]],
	"farm": [["cylinder", Vector3(1.0,2.6,1.0), Vector3(0,1.3,0), Color(0.95,0.85,0.30)], ["box", Vector3(1.4,0.8,1.4), Vector3(0,0.4,0), Color(0.60,0.40,0.20)]],
	"gymnasium": [["box", Vector3(2.4,1.8,2.0), Vector3(0,0.9,0), Color(0.55,0.55,0.62)], ["hoop", Vector3(0.05,1.0,0.05), Vector3(1.3,1.8,0), Color(0.90,0.45,0.15)], ["rim", Vector3(0.6,0.05,0.6), Vector3(1.3,2.3,0), Color(0.90,0.45,0.15)]],
	"libuacan_cold_spring": [["cylinder", Vector3(1.6,0.5,1.6), Vector3(0,0.25,0), Color(0.20,0.62,0.72)], ["rim", Vector3(1.9,0.2,1.9), Vector3(0,0.1,0), Color(0.70,0.62,0.50)]],
	"school": [["box", Vector3(2.2,1.6,1.8), Vector3(0,0.8,0), Color(0.30,0.55,0.85)], ["flagpole", Vector3(0.1,2.4,0.1), Vector3(0.9,1.2,0), Color(0.70,0.70,0.72)], ["flag", Vector3(0.6,0.35,0.05), Vector3(1.2,2.2,0), Color(0.90,0.20,0.20)]],
}

var _world: Node3D = null
var _cam: Camera3D = null

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("could not load VillageWorld")
		get_tree().quit(1)
		return
	var inst: Node3D = packed.instantiate() as Node3D
	add_child(inst)
	_world = inst
	var hud: Node = _world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	var frames: int = 0
	while frames < 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img != null and _spread(img) > 20:
			print("world on screen after %d frames" % frames)
			break
		frames += 1
	for id in LM.keys():
		var site: Vector3 = SITES.get(id, Vector3.ZERO)
		var lm_root: Node3D = Node3D.new()
		lm_root.name = "Landmark_" + id
		# Place landmark offset to the side of the site so it doesn't obscure the signpost
		lm_root.position = site + Vector3(2.5, 0, 0)
		_world.add_child(lm_root)
		for part in LM[id]:
			var mi: MeshInstance3D = _build_part(part)
			lm_root.add_child(mi)
		print("added landmark for " + id)
	# Elevated overview camera
	_cam = Camera3D.new()
	_cam.fov = 45.0
	_cam.position = Vector3(0, 70, -68)
	_cam.look_at(Vector3(0, 0, -68))
	add_child(_cam)
	_cam.current = true
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR + "/landmark_overview.png")
		print("saved landmark_overview " + str(img.get_width()) + "x" + str(img.get_height()))
	# Close-ups per landmark
	for id in LM.keys():
		var site: Vector3 = SITES.get(id, Vector3.ZERO)
		_cam.position = site + Vector3(10, 6, 10)
		_cam.look_at(site + Vector3(0, 1.5, 0))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img2: Image = get_viewport().get_texture().get_image()
		if img2 != null:
			img2.save_png(OUT_DIR + "/landmark_closeup_" + id + ".png")
			print("saved landmark_closeup_" + id)
	get_tree().quit()

func _build_part(part: Array) -> MeshInstance3D:
	var shape: String = part[0]
	var size: Vector3 = part[1]
	var offset: Vector3 = part[2]
	var color: Color = part[3]
	var mi: MeshInstance3D = MeshInstance3D.new()
	if shape == "box" or shape == "roof" or shape == "awning" or shape == "cross_v" or shape == "cross_h" or shape == "flag":
		var m: BoxMesh = BoxMesh.new()
		m.size = size
		mi.mesh = m
	elif shape in ["cylinder", "hoop", "rim", "flagpole"]:
		var m: CylinderMesh = CylinderMesh.new()
		m.top_radius = size.x * 0.5
		m.bottom_radius = size.x * 0.5
		m.height = size.y
		m.radial_segments = 8
		mi.mesh = m
	elif shape == "cone":
		var m: CylinderMesh = CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = size.x * 0.5
		m.height = size.y
		m.radial_segments = 8
		mi.mesh = m
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mat.metallic = 0.0
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = offset
	return mi

func _spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y in range(0, image.get_height(), step_y):
		for x in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel in [colour.r, colour.g, colour.b]:
				var v: int = int(channel * 255.0)
				min_v = mini(min_v, v)
				max_v = maxi(max_v, v)
	return max_v - min_v