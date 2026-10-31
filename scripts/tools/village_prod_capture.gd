extends Node

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_PATH: String = "C:/Maglambing-Word-Quest-review/build/screenshots/village_atmosphere_preview/production_village.png"

func _ready() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	var inst: Node3D = packed.instantiate() as Node3D
	add_child(inst)
	var hud: Node = inst.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	# wait for world
	var frames: int = 0
	while frames < 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img != null and _spread(img) > 20:
			print("world on screen after %d frames" % frames)
			break
		frames += 1
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(OUT_PATH)
		print("saved " + OUT_PATH + " " + str(img.get_width()) + "x" + str(img.get_height()))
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
