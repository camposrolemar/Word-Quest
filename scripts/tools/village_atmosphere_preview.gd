extends Node

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/village_atmosphere_preview"

var _world: Node3D = null
var _env: Environment = null
var _sky_mat: ProceduralSkyMaterial = null
var _we: WorldEnvironment = null

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var world_packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if world_packed == null:
		push_error("could not load VillageWorld")
		get_tree().quit(1)
		return
	var inst: Node3D = world_packed.instantiate() as Node3D
	add_child(inst)
	_world = inst
	# find WorldEnvironment
	_we = _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if _we == null:
		push_error("no WorldEnvironment")
		get_tree().quit(1)
		return
	# duplicate env + sky material so we don't mutate the scene resource
	_env = _we.environment.duplicate() as Environment
	_sky_mat = (_env.sky.sky_material as ProceduralSkyMaterial).duplicate() as ProceduralSkyMaterial
	_env.sky.sky_material = _sky_mat
	_we.environment = _env
	# disable HUD for clean shots
	var hud: Node = _world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	# wait for world to render
	await _wait_for_world()
	for s in 8:
		await get_tree().process_frame
	# disable player physics? leave as is
	await _capture_condition("a_baseline", _baseline)
	await _capture_condition("b_warm_ambient_sky", _warm_ambient_sky)
	await _capture_condition("c_subtle_fog", _subtle_fog)
	await _capture_condition("d_combined", _combined)
	await _capture_condition("e_warm_ambient_055", _warm_055)
	await _capture_condition("f_warm_ambient_060", _warm_060)
	print("done all 4")
	get_tree().quit()

func _wait_for_world() -> void:
	var frames: int = 0
	while frames < 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		if img != null and _pixel_spread(img) > 20:
			print("world on screen after %d frames" % frames)
			return
		frames += 1
	push_warning("no world frame after 900; shooting anyway")

func _pixel_spread(image: Image) -> int:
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

func _capture_condition(name: String, apply: Callable) -> void:
	apply.call()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	if img == null:
		push_error("no image for " + name)
		return
	var path: String = OUT_DIR + "/" + name + ".png"
	if img.save_png(path) != OK:
		push_error("could not write " + path)
		return
	print("saved " + path + "  " + str(img.get_width()) + "x" + str(img.get_height()))

# --- condition A: baseline (existing settings) ---
func _baseline() -> void:
	# restore original values
	_sky_mat.sky_top_color = Color(0.32, 0.62, 0.94, 1)
	_sky_mat.sky_horizon_color = Color(0.62, 0.78, 0.88, 1)
	_sky_mat.sky_curve = 0.18
	_sky_mat.ground_bottom_color = Color(0.56, 0.64, 0.68, 1)
	_sky_mat.ground_horizon_color = Color(0.66, 0.76, 0.81, 1)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.4
	_env.fog_enabled = false
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

# --- condition B: warm ambient + procedural sky ---
func _warm_ambient_sky() -> void:
	_baseline()
	_sky_mat.sky_top_color = Color(0.45, 0.72, 0.98, 1)
	_sky_mat.sky_horizon_color = Color(0.92, 0.78, 0.62, 1)
	_sky_mat.sky_curve = 0.12
	_sky_mat.ground_bottom_color = Color(0.62, 0.60, 0.58, 1)
	_sky_mat.ground_horizon_color = Color(0.82, 0.76, 0.70, 1)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.7
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

# --- condition E: warm sky + ambient 0.55, no fog ---
func _warm_055() -> void:
	_warm_ambient_sky()
	_env.ambient_light_energy = 0.55
	_env.fog_enabled = false

# --- condition F: warm sky + ambient 0.60, no fog ---
func _warm_060() -> void:
	_warm_ambient_sky()
	_env.ambient_light_energy = 0.60
	_env.fog_enabled = false

# --- condition C: baseline + subtle horizon fog ---
func _subtle_fog() -> void:
	_baseline()
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.85, 0.88, 0.92, 1)
	_env.fog_light_energy = 0.6
	_env.fog_density = 0.006
	_env.fog_aerial_perspective = 0.3
	_env.fog_sky_affect = 0.2

# --- condition D: combined ---
func _combined() -> void:
	_warm_ambient_sky()
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.88, 0.84, 0.78, 1)
	_env.fog_light_energy = 0.5
	_env.fog_density = 0.005
	_env.fog_aerial_perspective = 0.25
	_env.fog_sky_affect = 0.15
