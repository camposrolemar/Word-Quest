extends Node

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/location_landmark_preview"

# Distinctive placeholder landmarks per location (primitive shapes + colors).
# These are PROPOSALS only; final art would replace these.
const LANDMARKS: Dictionary = {
	"home": {"shape": "box", "color": Color(0.72, 0.45, 0.22), "size": Vector3(1.6, 1.4, 1.6)},
	"road": {"shape": "cylinder", "color": Color(0.55, 0.55, 0.55), "size": Vector3(0.6, 2.0, 0.6)},
	"church": {"shape": "cone", "color": Color(0.92, 0.90, 0.85), "size": Vector3(1.2, 2.6, 1.2)},
	"sari_sari_store": {"shape": "box", "color": Color(0.90, 0.30, 0.25), "size": Vector3(1.8, 1.2, 1.2)},
	"farm": {"shape": "cylinder", "color": Color(0.95, 0.85, 0.30), "size": Vector3(1.0, 2.4, 1.0)},
	"gymnasium": {"shape": "box", "color": Color(0.55, 0.55, 0.60), "size": Vector3(2.0, 1.6, 2.0)},
	"libuacan_cold_spring": {"shape": "cylinder", "color": Color(0.20, 0.62, 0.72), "size": Vector3(1.4, 0.6, 1.4)},
	"school": {"shape": "box", "color": Color(0.30, 0.55, 0.85), "size": Vector3(1.8, 1.8, 1.8)},
}

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("could not load VillageWorld")
		get_tree().quit(1)
		return
	var inst: Node3D = packed.instantiate() as Node3D
	add_child(inst)
	var hud: Node = inst.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	# wait for world to render
	var frames: int = 0
	while frames < 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img != null and _spread(img) > 20:
			print("world on screen after %d frames" % frames)
			break
		frames += 1
	# add landmark placeholders above each Marker_* node
	var markers_node: Node = inst.get_node_or_null("Markers")
	if markers_node != null:
		for child in markers_node.get_children():
			if not child.name.begins_with("Marker_"):
				continue
			var id: String = str(child.name).trim_prefix("Marker_")
			var spec: Dictionary = LANDMARKS.get(id, {})
			if spec.is_empty():
				continue
			var lm: MeshInstance3D = _build_landmark(spec)
			lm.name = "Landmark_" + id
			# place above the marker's signpost
			lm.position = Vector3(0, 3.2, 0)
			child.add_child(lm)
			print("added landmark for " + id)
	# capture
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		var path: String = OUT_DIR + "/location_landmarks_overview.png"
		img.save_png(path)
		print("saved " + path + " " + str(img.get_width()) + "x" + str(img.get_height()))
	get_tree().quit()

func _build_landmark(spec: Dictionary) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var shape: String = str(spec.get("shape", "box"))
	var size: Vector3 = spec.get("size", Vector3.ONE) as Vector3
	var color: Color = spec.get("color", Color.WHITE) as Color
	if shape == "box":
		var m: BoxMesh = BoxMesh.new()
		m.size = size
		mi.mesh = m
	elif shape == "cylinder":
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
