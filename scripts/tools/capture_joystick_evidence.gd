extends SceneTree
## Captures the two things this repair pass changed in one run:
##   * the circular joystick at rest, and with the thumb held up;
##   * six frames of the walk and six of the run, from a side-on camera, so the
##     cadence change can be seen rather than only read from a log.
##
## Windowed only: under --headless the viewport texture is blank, exactly as in
## `capture_world.gd`. Every image is checked for non-uniform pixels before it is
## accepted. Writes outside `res://` through `ReviewPaths`.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const HUD_NODE: String = "HUD"
const PAD_PATH: String = "HUD/HUDRoot/TouchPad"
const RUN_PATH: String = "HUD/HUDRoot/RunButton"
const PLAYER_PATH: String = "Player"
const RIG_PATH: String = "CameraRig"

const SETTLE_FRAMES: int = 30
const WORLD_READY_SPREAD: int = 24
const WORLD_READY_MAX_FRAMES: int = 900

var _out_dir: String = ReviewPaths.world_screens() + "/joystick_evidence"
var _world: Node3D = null
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		quit(1)
		return
	quit(code)


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_joystick_evidence")
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_joystick_evidence: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	print("capture_joystick_evidence: writing to %s" % _out_dir)
	_run()


func _run() -> void:
	await _wait_for_world()
	if _world == null:
		push_error("capture_joystick_evidence: world went away.")
		_finish(1)
		return
	for settle: int in SETTLE_FRAMES:
		await process_frame
	await _warm_up_read()
	var pad: Control = _world.get_node_or_null(PAD_PATH) as Control
	if pad == null:
		push_error("capture_joystick_evidence: no joystick at %s." % PAD_PATH)
		_finish(1)
		return
	await _write("01_joystick_rest")
	_dispatch_touch(pad, Vector2(0.0, -1.0), true, 0)
	await _frames(2)
	await _write("02_joystick_thumb_up")
	_dispatch_touch(pad, Vector2(0.0, -1.0), false, 0)
	await _frames(2)
	var player: Node3D = _world.get_node_or_null(PLAYER_PATH) as Node3D
	var rig: Node3D = _world.get_node_or_null(RIG_PATH) as Node3D
	var run_button: Button = _world.get_node_or_null(RUN_PATH) as Button
	if player == null or rig == null or run_button == null:
		push_error("capture_joystick_evidence: missing Player, CameraRig or RunButton.")
		_finish(1)
		return
	# A side-on camera makes leg swing, knee lift and body bob readable; the
	# shipped follow rig is restored to its normal state by quitting the tool.
	# Keep the test on a clear stretch of road, well north of Home, so the side-on
	# camera cannot end up inside a fence, cart or building while the avatar moves.
	player.global_position = Vector3(0.0, 0.0, -40.0)
	player.set("external_direction", Vector2.ZERO)
	await _frames(10)
	rig.set("follow_paused", true)
	_dispatch_touch(pad, Vector2(0.0, -1.0), true, 1)
	await _frames(35)
	for frame_index: int in 6:
		_side_on(rig, player)
		await process_frame
		await _write("03_walk_%02d" % (frame_index + 1))
		await _frames(2)
	run_button.button_pressed = true
	await _frames(35)
	for frame_index: int in 6:
		_side_on(rig, player)
		await process_frame
		await _write("04_run_%02d" % (frame_index + 1))
		await _frames(2)
	_dispatch_touch(pad, Vector2(0.0, -1.0), false, 1)
	await _frames(2)
	print("capture_joystick_evidence: %d written, %d blank." % [_written, _blank])
	_finish(0 if _blank == 0 and _written == 14 else 1)


func _side_on(rig: Node3D, player: Node3D) -> void:
	rig.global_position = player.global_position + Vector3(4.2, 1.35, 0.0)
	rig.look_at(player.global_position + Vector3(0.0, 0.85, 0.0), Vector3.UP)


func _dispatch_touch(control: Control, direction: Vector2, pressed: bool, index: int) -> void:
	var event: InputEventScreenTouch = InputEventScreenTouch.new()
	event.index = index
	event.position = (
		control.get_global_rect().get_center()
		+ direction * (float(control.call("extent")) * 0.5)
	)
	event.pressed = pressed
	root.push_input(event, true)


func _frames(count: int) -> void:
	for frame: int in count:
		await process_frame


func _write(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_joystick_evidence: no viewport image for '%s'." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_joystick_evidence: could not write '%s'." % path)
		_blank += 1
		return
	if _pixel_spread(image) < 8:
		push_error("capture_joystick_evidence: '%s' looks blank." % shot_name)
		_blank += 1
		return
	print("capture_joystick_evidence: wrote %s (%dx%d)" % [
		path, image.get_width(), image.get_height(),
	])
	_written += 1


func _warm_up_read() -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image()


func _hud_layer() -> CanvasLayer:
	if _world == null:
		return null
	return _world.get_node_or_null(HUD_NODE) as CanvasLayer


func _set_hud_visible(shown: bool) -> void:
	var hud: CanvasLayer = _hud_layer()
	if hud != null:
		hud.visible = shown


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			continue
		if _pixel_spread(image) > WORLD_READY_SPREAD:
			_set_hud_visible(true)
			print("capture_joystick_evidence: world on screen after %d frames." % frames)
			return
	push_warning("capture_joystick_evidence: no world frame after %d frames." % WORLD_READY_MAX_FRAMES)
	_set_hud_visible(true)


func _pixel_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var c: Color = image.get_pixel(x, y)
			for channel: float in [c.r, c.g, c.b]:
				var value: int = int(channel * 255.0)
				min_v = mini(min_v, value)
				max_v = maxi(max_v, value)
	return max_v - min_v
