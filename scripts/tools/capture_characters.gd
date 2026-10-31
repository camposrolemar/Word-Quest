extends Node
## Captures the character-selection screen and both playable characters in the real
## production village, for human visual review.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       scenes/tools/capture_characters.tscn
##
## MUST run windowed. The capture tool refuses to accept a blank buffer: it samples the
## rendered pixels and exits non-zero if a PNG is single-colour, which is what a
## `--headless` run would silently produce.
##
## The worlds are real `VillageWorld.tscn` instances with real `GameState.character_id`
## values. The only inspection pose is the front view: after the arrival shot the production
## orbit camera is moved to the other side of the avatar so the face and hair are visible.
## No model, camera or skin is faked.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/ui/CharacterSelect.tscn"

const SETTLE_FRAMES: int = 40
const SHOT_SETTLE_FRAMES: int = 6
const WORLD_READY_SPREAD: int = 24
const WORLD_READY_MAX_FRAMES: int = 900

var _save: TestSaveGuard = null
var _world: Node3D = null
var _written: int = 0
var _blank: int = 0
var _out_dir: String = ReviewPaths.build_screenshots()


func _ready() -> void:
	_save = TestSaveGuard.new("capture_characters")
	DirAccess.make_dir_recursive_absolute(_out_dir)
	print("capture_characters: writing to %s" % _out_dir)
	_run()


func _run() -> void:
	await get_tree().process_frame
	await _capture_selection()
	await _capture_world("boy")
	await _capture_world("girl")
	print("capture_characters: %d written, %d blank/invalid." % [_written, _blank])
	if _written != 6:
		push_error("capture_characters: wrote %d of 6 expected shots." % _written)
	_finish(0 if _blank == 0 and _written == 6 else 1)


func _capture_selection() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "boy")
	var screen: Control = (load(CHARACTER_SELECT_SCENE) as PackedScene).instantiate() as Control
	if screen == null:
		push_error("capture_characters: cannot load CharacterSelect.tscn.")
		_blank += 1
		return
	add_child(screen)
	await _frames(6)
	await _settle_and_write("character_select_boy")
	screen.call("_on_card_pressed", "girl")
	await _frames(4)
	await _settle_and_write("character_select_girl")
	screen.queue_free()
	await _frames(3)


func _capture_world(character_id: String) -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as Node3D
	if _world == null:
		push_error("capture_characters: cannot load VillageWorld.tscn.")
		_blank += 1
		return
	add_child(_world)
	await _wait_for_world()
	for settle: int in SETTLE_FRAMES:
		await get_tree().process_frame

	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var rig: Node3D = _world.get_node_or_null("CameraRig") as Node3D
	if player == null or rig == null:
		push_error("capture_characters: world is missing Player or CameraRig.")
		_blank += 1
		_world.queue_free()
		_world = null
		return
	# Spawn is the true first view: the learner stands on the open road, clear of the Home
	# signpost that would otherwise cover the avatar's torso in the front inspection shot.
	rig.call("snap_to_target")
	rig.set("follow_paused", true)
	await _settle_and_write("character_world_%s_back" % character_id)

	# Inspection pose only: orbit the real production camera to the avatar's front. Rotating
	# the CharacterBody3D itself proved unreliable with this imported rig, and this keeps the
	# avatar in its normal authored facing.
	player.set_physics_process(false)
	var orbit: float = float(rig.get("orbit_yaw"))
	rig.set("orbit_yaw", wrapf(orbit + PI, -PI, PI))
	rig.set("follow_paused", false)
	await _frames(2)
	rig.set("follow_paused", true)
	await _frames(1)
	await _settle_and_write("character_world_%s_front" % character_id)

	_world.queue_free()
	_world = null
	await _frames(4)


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
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			_set_hud_visible(true)
			print("capture_characters: world on screen after %d frames." % frames)
			return
	push_warning("capture_characters: no world frame after %d frames; shooting anyway." % WORLD_READY_MAX_FRAMES)
	_set_hud_visible(true)


func _settle_and_write(shot_name: String) -> void:
	for settle: int in SHOT_SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("capture_characters: no viewport image for '%s' (was this run --headless?)." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_characters: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_characters: '%s' looks blank (channel spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_characters: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
	])
	_written += 1


func _pixel_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				min_v = mini(min_v, value)
				max_v = maxi(max_v, value)
	return max_v - min_v


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(code)
