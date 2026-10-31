extends Node
## Android-aspect QA capture. Renders the real character-selection screen and the real
## production village into a 2400x1080 SubViewport, which is the 20:9 landscape shape most
## Android phones use. The desktop window on this machine cannot be resized to 2400x1080
## (the OS clamps it to the screen), so this tool renders off-screen instead of upscaling.
##
## 2D content uses a 1600x720 logical canvas (the same result as the project's base
## 1280x720 canvas_items/expand stretch at 20:9) and is stretched to 2400x1080. 3D is
## rendered at the full 2400x1080.
##
## Run windowed:
##   Godot.exe --path <project> res://scenes/tools/capture_android_landscape.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

const CAPTURE_SIZE: Vector2i = Vector2i(2400, 1080)
const LOGICAL_2D_SIZE: Vector2i = Vector2i(1600, 720)
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const SETTLE_FRAMES: int = 32
const SHOT_SETTLE_FRAMES: int = 6

var _save: TestSaveGuard = null
var _viewport: SubViewport = null
var _world: Node3D = null
var _out_dir: String = ReviewPaths.build_screenshots()
var _written: int = 0
var _blank: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_android_landscape")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_viewport = SubViewport.new()
	_viewport.name = "AndroidLandscapeViewport"
	_viewport.size = CAPTURE_SIZE
	_viewport.size_2d_override = LOGICAL_2D_SIZE
	_viewport.size_2d_override_stretch = true
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	print("capture_android_landscape: viewport %s, 2D canvas %s" % [
		str(_viewport.size), str(_viewport.size_2d_override),
	])
	_run()


func _run() -> void:
	await get_tree().process_frame
	await _capture_selection()
	await _capture_world()
	print("capture_android_landscape: %d written, %d blank/invalid." % [_written, _blank])
	if _blank > 0 or _written != 3:
		push_error("capture_android_landscape: wrote %d of 3 expected shots." % _written)
	_finish(0 if _blank == 0 and _written == 3 else 1)


func _capture_selection() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	var screen: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	if screen == null:
		push_error("capture_android_landscape: cannot load CharacterSelect.tscn.")
		_blank += 1
		return
	_viewport.add_child(screen)
	await _frames(8)
	await _write("android_select_girl")
	screen.queue_free()
	await _frames(3)


func _capture_world() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as Node3D
	if _world == null:
		push_error("capture_android_landscape: cannot load VillageWorld.tscn.")
		_blank += 1
		return
	_viewport.add_child(_world)
	await _wait_for_world()
	await _frames(SETTLE_FRAMES)

	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if player == null or rig == null:
		push_error("capture_android_landscape: world is missing Player or CameraRig.")
		_blank += 1
		_world.queue_free()
		_world = null
		return
	_set_hud_visible(true)
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _write("android_world_girl_back")

	player.set_physics_process(false)
	var orbit: float = float(rig.get("orbit_yaw"))
	rig.set("orbit_yaw", wrapf(orbit + PI, -PI, PI))
	rig.set("follow_paused", false)
	await _frames(2)
	rig.set("follow_paused", true)
	await _frames(1)
	await _write("android_world_girl_front")

	_set_hud_visible(true)
	_world.queue_free()
	_world = null
	await _frames(3)


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _hud_layer() -> CanvasLayer:
	if _world == null:
		return null
	return _world.get_node_or_null("HUD") as CanvasLayer


func _set_hud_visible(shown: bool) -> void:
	var hud: CanvasLayer = _hud_layer()
	if hud != null:
		hud.visible = shown


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = _viewport.get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			_set_hud_visible(true)
			print("capture_android_landscape: world on screen after %d frames." % frames)
			return
	push_warning("capture_android_landscape: no world frame after %d frames." % WORLD_READY_MAX_FRAMES)
	_set_hud_visible(true)


func _write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	if image == null:
		push_error("capture_android_landscape: no viewport image for '%s'." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_android_landscape: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_android_landscape: '%s' looks blank (spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_android_landscape: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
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
