extends Node

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/location_landmark_preview"

# Landmark compositions using EXISTING village asset keys (ModelLibrary.village).
# Each entry: array of [asset_key, position_offset, yaw, scale]
const LM: Dictionary = {
	"home": [["prop_wagon", Vector3(0, 0, 0), 0.0, 1.0], ["prop_chimney", Vector3(0, 0, 0), 0.0, 0.6]],
	"road": [["prop_border", Vector3(0, 0, 0), 0.0, 1.0]],
	"church": [["roof_tiles_4x4", Vector3(0, 2.0, 0), 0.0, 0.8], ["wall_straight", Vector3(0, 0, 0), 0.0, 1.0]],
	"sari_sari_store": [["prop_crate", Vector3(0, 0, 0), 0.0, 1.0], ["overhang_short", Vector3(0, 1.6, 0.6), 0.0, 1.0]],
	"farm": [["prop_crate", Vector3(0, 0, 0), 0.0, 1.0], ["prop_fence", Vector3(1.5, 0, 0), 0.0, 1.0]],
	"gymnasium": [["prop_metal_fence", Vector3(0, 0, 0), 0.0, 1.0], ["prop_support", Vector3(0, 0, 0), 0.0, 1.0]],
	"libuacan_cold_spring": [["prop_brick", Vector3(0, 0, 0), 0.0, 1.0]],
	"school": [["prop_border", Vector3(0, 0, 0), 0.0, 1.0], ["prop_border_corner", Vector3(1.0, 0, 0), 0.0, 1.0]],
}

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
	# Add landmark compositions using existing assets, offset to the side of each site
	for id in LM.keys():
		var site: Vector3 = SITES.get(id, Vector3.ZERO)
		var lm_root: Node3D = Node3D.new()
		lm_root.name = "Landmark_" + id
		lm_root.position = site + Vector3(3.0, 0, 0)
		_world.add_child(lm_root)
		for part in LM[id]:
			var key: String = part[0]
			var offset: Vector3 = part[1]
			var yaw: float = part[2]
			var sc: float = part[3]
			var model: PackedScene = ModelLibrary.village(key)
			if model == null:
				print("MISSING asset: " + key + " for " + id)
				continue
			var inst2: Node3D = model.instantiate() as Node3D
			if inst2 == null:
				continue
			inst2.position = offset
			inst2.rotation.y = yaw
			inst2.scale = Vector3.ONE * sc
			lm_root.add_child(inst2)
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
		img.save_png(OUT_DIR + "/landmark_v3_overview.png")
		print("saved landmark_v3_overview " + str(img.get_width()) + "x" + str(img.get_height()))
	# Close-ups
	for id in LM.keys():
		var site: Vector3 = SITES.get(id, Vector3.ZERO)
		_cam.position = site + Vector3(12, 6, 12)
		_cam.look_at(site + Vector3(0, 1.5, 0))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img2: Image = get_viewport().get_texture().get_image()
		if img2 != null:
			img2.save_png(OUT_DIR + "/landmark_v3_closeup_" + id + ".png")
			print("saved landmark_v3_closeup_" + id)
	get_tree().quit()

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