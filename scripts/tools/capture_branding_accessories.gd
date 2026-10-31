extends Node3D
## Visual review tool for the branding/accessories pass.
##
## Captures both playable characters in the studio and in the production village, plus
## the Character Select screen, so the backpack and sombrero placement can be reviewed
## before the APK is exported.

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const SETTLE_FRAMES: int = 28
const SHOT_SETTLE_FRAMES: int = 5

var _save: TestSaveGuard = null
var _out_dir: String = ReviewPaths.build_screenshots()
var _world: VillageWorld = null
var _player: Player3D = null
var _rig: FollowCamera3D = null
var _written: int = 0
var _blank: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_branding_accessories")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	print("capture_branding_accessories: writing to %s" % _out_dir)
	_run()


func _run() -> void:
	await get_tree().process_frame
	await _capture_studio()
	await _capture_village("boy")
	await _capture_village("girl")
	await _capture_character_select()
	print("capture_branding_accessories: %d written, %d blank/invalid." % [_written, _blank])
	_finish(0 if _blank == 0 else 1)


func _capture_studio() -> void:
	var studio: Node3D = Node3D.new()
	studio.name = "Studio"
	add_child(studio)
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.54, 0.72, 0.86)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.82, 0.88, 1.0)
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment: WorldEnvironment = WorldEnvironment.new()
	world_environment.environment = environment
	studio.add_child(world_environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.light_energy = 1.15
	sun.shadow_enabled = false
	studio.add_child(sun)
	var ground_mesh: PlaneMesh = PlaneMesh.new()
	ground_mesh.size = Vector2(12.0, 12.0)
	var ground_material: StandardMaterial3D = StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.48, 0.22)
	ground_material.roughness = 0.95
	var ground: MeshInstance3D = MeshInstance3D.new()
	ground.mesh = ground_mesh
	ground.material_override = ground_material
	studio.add_child(ground)

	var boy: Player3D = _make_player("boy", -0.62)
	var girl: Player3D = _make_player("girl", 0.62)
	studio.add_child(boy)
	studio.add_child(girl)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 30.0
	camera.near = 0.05
	camera.far = 40.0
	studio.add_child(camera)
	camera.current = true

	await _frames(22)
	camera.look_at_from_position(Vector3(0.0, 1.0, 3.9), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_pair_front")

	boy.visible = false
	girl.position.x = 0.0
	await _frames(5)
	camera.look_at_from_position(Vector3(0.0, 0.95, 3.3), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_girl_front")
	camera.look_at_from_position(Vector3(3.3, 0.95, 0.0), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_girl_side")
	camera.look_at_from_position(Vector3(0.0, 0.95, -3.3), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_girl_back")
	camera.look_at_from_position(Vector3(0.85, 1.55, 1.45), Vector3(0.0, 1.47, 0.0), Vector3.UP)
	await _write("branding_girl_hat_detail")
	camera.look_at_from_position(Vector3(0.9, 1.0, -1.55), Vector3(0.0, 0.92, 0.0), Vector3.UP)
	await _write("branding_girl_backpack_detail")

	girl.visible = false
	boy.visible = true
	boy.position.x = 0.0
	await _frames(5)
	camera.look_at_from_position(Vector3(0.0, 0.95, 3.3), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_boy_front")
	camera.look_at_from_position(Vector3(3.3, 0.95, 0.0), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_boy_side")
	camera.look_at_from_position(Vector3(0.0, 0.95, -3.3), Vector3(0.0, 0.88, 0.0), Vector3.UP)
	await _write("branding_boy_back")
	camera.look_at_from_position(Vector3(0.85, 1.55, 1.45), Vector3(0.0, 1.47, 0.0), Vector3.UP)
	await _write("branding_boy_hat_detail")
	camera.look_at_from_position(Vector3(0.9, 1.0, -1.55), Vector3(0.0, 0.92, 0.0), Vector3.UP)
	await _write("branding_boy_backpack_detail")

	studio.queue_free()
	await _frames(3)


func _capture_village(character_id: String) -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", character_id)
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(SETTLE_FRAMES)
	_player = _world.get_node_or_null("Player") as Player3D
	_rig = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if _player == null or _rig == null:
		_world.queue_free()
		_world = null
		return
	_set_hud_visible(false)

	await _camera_pose(Vector3(0.0, 1.8, -2.6))
	await _write("branding_%s_village_front" % character_id)
	await _camera_pose(Vector3(2.6, 1.8, 0.0))
	await _write("branding_%s_village_side" % character_id)
	await _camera_pose(Vector3(0.0, 1.8, 2.6))
	await _write("branding_%s_village_back" % character_id)

	await _camera_pose(Vector3(1.45, 1.8, 2.25))
	await _write("branding_%s_village_idle" % character_id)

	Input.action_press("move_up")
	_player.external_sprint = false
	await _frames(18)
	await _write("branding_%s_village_walk" % character_id, "clip=%s speed=%.2f" % [
		_player.current_clip(), _player.planar_speed(),
	])
	_player.external_sprint = true
	await _frames(18)
	await _write("branding_%s_village_run" % character_id, "clip=%s speed=%.2f" % [
		_player.current_clip(), _player.planar_speed(),
	])
	_player.request_jump()
	await _frames(10)
	await _write("branding_%s_village_jump" % character_id, "clip=%s airborne=%s apex=%.2f" % [
		_player.current_clip(), str(_player.is_airborne()), _player.apex_height(),
	])
	Input.action_release("move_up")
	_player.external_sprint = false
	await _frames(70)

	_set_hud_visible(true)
	_world.queue_free()
	_world = null
	await _frames(3)


func _capture_character_select() -> void:
	var screen: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	if screen == null:
		return
	add_child(screen)
	await _frames(8)
	await _write("branding_character_select")
	screen.queue_free()
	await _frames(3)


func _camera_pose(offset: Vector3) -> void:
	_rig.offset = offset
	_rig.follow_paused = false
	_rig.refresh_default_pose()
	_rig.snap_to_target()
	await _frames(4)


func _make_player(character_id: String, x: float) -> Player3D:
	var profile: Dictionary = CharacterProfiles.appearance(character_id)
	var player: Player3D = Player3D.new()
	player.name = character_id.capitalize()
	player.character_key = str(profile["model"])
	player.skin_key = str(profile["skin"])
	player.hair_style = str(profile["hair"])
	player.model_scale = float(profile["scale"])
	player.wear_backpack = true
	player.backpack_color = profile["backpack_color"] as Color
	player.backpack_accent_color = profile["backpack_accent"] as Color
	player.wear_sombrero = bool(profile["sombrero"])
	player.sombrero_band_color = profile["sombrero_band"] as Color
	player.wear_baseball_cap = bool(profile["baseball_cap"])
	player.cap_crown_color = profile["cap_crown"] as Color
	player.cap_panel_color = profile["cap_panel"] as Color
	player.cap_brim_color = profile["cap_brim"] as Color
	player.cap_emblem_color = profile["cap_emblem"] as Color
	player.control_enabled = false
	player.face_movement = false
	player.simulate_physics = false
	player.analyze_gait = false
	player.position = Vector3(x, 0.0, 0.0)
	return player


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("capture_branding_accessories: world on screen after %d frames." % frames)
			return
	push_warning("capture_branding_accessories: no world frame after %d frames." % WORLD_READY_MAX_FRAMES)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _write(shot_name: String, note: String = "") -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_branding_accessories: no viewport image for '%s'." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_branding_accessories: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_branding_accessories: '%s' looks blank (spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_branding_accessories: %s (%dx%d, spread %d) %s" % [
		path, image.get_width(), image.get_height(), spread, note,
	])
	_written += 1


func _pixel_spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(code)
