extends Node3D
## READ-ONLY visual verification for the Libuacan Cold Spring water.
##
## Loads the PRODUCTION `VillageWorld.tscn` with the real Girl and Boy profiles and captures the
## shipped third-person view at each step of water entry, wading, swimming and exit, plus a wide
## and a side section of the basin so the dug-out bowl and its waterline can be seen.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/spring_water_check/SpringWaterCheck.tscn

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/spring_water_check"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const SITE: Vector3 = Vector3(-11.0, 0.0, -118.0)
## Capture eye and target for the three-quarter gameplay view.
const GAMEPLAY_EYE: Vector3 = Vector3(-2.4, 3.6, -110.2)
const GAMEPLAY_LOOK: Vector3 = Vector3(-11.0, -0.35, -118.2)

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _failures: int = 0
var _written: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("spring_water_check: writing to %s" % OUT_DIR)
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		print("SPRING WATER RESULT: FAIL - cannot load VillageWorld.tscn")
		get_tree().quit(1)
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(24)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		_fail("no Player node")
		_finish()
		return
	_set_hud_visible(false)
	print("  volume: %s" % str(_world.get_node_or_null("ColdSpring/WaterVolume") != null))
	# A fixed three-quarter view from the south-east: the shelter and the marker both sit west and
	# south of the pool, so this is the one angle that frames the whole basin with nothing in front
	# of it. The avatar is moved through the depths in this same frame, which is what makes the
	# waterline on the body comparable between shots.
	_camera = Camera3D.new()
	_camera.fov = 50.0
	_camera.near = 0.05
	_camera.far = 160.0
	add_child(_camera)
	_camera.current = true
	await _place_at(Vector2(5.2, 0.0))
	await _shot("spring_01_approach", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	await _place_at(Vector2(1.6, 3.35))
	await _shot("spring_02_wading_ankles", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	await _place_at(Vector2(1.6, 2.60))
	await _shot("spring_03_wading_knees", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	await _place_at(Vector2(1.6, 1.90))
	await _shot("spring_04_wading_waist", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	await _place_at(Vector2(1.2, 1.2))
	await _shot("spring_05_swimming", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	await _place_at(Vector2(4.6, 2.4))
	await _shot("spring_06_exit", GAMEPLAY_EYE, GAMEPLAY_LOOK, 50.0)
	# A side section through the basin: the only view in which the bowl's depth is legible.
	await _place_at(Vector2.ZERO)
	await _shot("spring_07_swim_side", Vector3(SITE.x + 7.4, 0.55, SITE.z + 0.4),
		Vector3(SITE.x, -0.55, SITE.z), 46.0)
	await _shot("spring_08_swim_front", Vector3(SITE.x + 5.4, 1.15, SITE.z + 3.0),
		Vector3(SITE.x, -0.55, SITE.z), 48.0)
	await _place_at(Vector2(0.0, 3.3))
	await _shot("spring_09_wade_side", Vector3(SITE.x + 7.4, 0.55, SITE.z + 0.4),
		Vector3(SITE.x + 1.4, -0.20, SITE.z), 46.0)
	await _place_at(Vector2.ZERO)
	await _shot("spring_10_basin_wide", Vector3(SITE.x + 9.5, 8.5, SITE.z + 12.0),
		Vector3(SITE.x, -0.5, SITE.z), 52.0)
	await _place_at(Vector2.ZERO)
	await _shot("spring_11_waterline_close", Vector3(SITE.x + 2.6, 0.30, SITE.z + 2.2),
		Vector3(SITE.x, -0.45, SITE.z), 34.0)
	# One shot through the shipped follow rig, so the result is also checked in the camera the
	# learner actually plays with.
	await _place_at(Vector2(0.0, 4.2))
	var rig_camera: Camera3D = _world.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if rig_camera != null:
		rig_camera.current = true
	await _frames(8)
	await _shot("spring_12_shipped_camera", Vector3.ZERO, Vector3.ZERO, 0.0, true)
	_finish()


## Puts the avatar at `offset` metres from the pool centre, with its feet at the basin's bed height
## there (or at the float line when the water is deep enough to swim).
func _place_at(offset: Vector2) -> void:
	if _player == null:
		return
	var distance: float = offset.length()
	var depth: float = WaterVolume3D.depth_profile(distance)
	var feet: float = SITE.y + WaterVolume3D.bed_height(distance)
	if depth >= WaterVolume3D.SWIM_DEPTH:
		feet = SITE.y + WaterVolume3D.SURFACE_HEIGHT - WaterVolume3D.SWIM_DEPTH
	_player.global_position = Vector3(SITE.x + offset.x, feet, SITE.z + offset.y)
	_player.velocity = Vector3.ZERO
	_player.rotation.y = PI
	# The rig eases toward its target; a teleport would otherwise be captured mid-flight from
	# wherever the avatar used to be.
	var rig: FollowCamera3D = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if rig != null:
		rig.snap_to_target()
	await _frames(12)


func _shot(
	shot_name: String, from: Vector3, at: Vector3, fov: float, use_world_camera: bool = false
) -> void:
	if not use_world_camera:
		_camera.fov = fov
		_camera.look_at_from_position(from, at, Vector3.UP)
	for settle: int in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	var path: String = "%s/%s.png" % [OUT_DIR, shot_name]
	if image.save_png(path) != OK:
		_fail("could not write '%s'" % path)
		return
	_written += 1
	if _pixel_spread(image) < 8:
		_fail("'%s' looks blank" % shot_name)
	else:
		print("   ok   wrote %s" % shot_name)


func _finish() -> void:
	print("")
	if _failures == 0:
		print("SPRING WATER RESULT: PASS (%d shots)" % _written)
		get_tree().quit(0)
	else:
		print("SPRING WATER RESULT: FAIL (%d issue(s), %d shots)" % [_failures, _written])
		get_tree().quit(1)


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("spring_water_check: world on screen after %d frames." % frames)
			return
	_fail("village never rendered within %d frames" % WORLD_READY_MAX_FRAMES)


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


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
