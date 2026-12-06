extends SceneTree
## Proof capture for the HOME Day 1 entrance fix.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       --script res://scripts/tools/capture_home_entry_fix.gd
##
## Windowed on purpose: the headless dummy driver returns a blank viewport texture.
## Every shot is spread-checked and the tool exits non-zero on any blank/missing write.
## Output lives outside res:// so screenshots are never imported as game textures.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/world_screens/home_entry_fix"
const SETTLE_FRAMES: int = 40
const SHOT_FRAMES: int = 8
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900

var _world: Node3D = null
var _rig: Node3D = null
var _player: CharacterBody3D = null
var _written: int = 0
var _failed: int = 0


func _initialize() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_home_entry_fix: failed to load " + WORLD_SCENE)
		quit(1)
		return
	_world = packed.instantiate() as Node3D
	if _world == null:
		push_error("capture_home_entry_fix: root is not Node3D")
		quit(1)
		return
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as CharacterBody3D
	if _rig == null or _player == null:
		push_error("capture_home_entry_fix: missing CameraRig or Player")
		quit(1)
		return
	_hide_canvas_layers()
	_run()


func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	await _wait_for_world()
	for frame: int in SETTLE_FRAMES:
		_hide_canvas_layers()
		await process_frame

	# Freeze normal controls; we place the player explicitly for proof shots.
	_player.control_enabled = false
	_player.external_direction = Vector2.ZERO
	_player.velocity = Vector3.ZERO

	# 1. Front entrance with the door open (no player blocking the view).
	await _pose_player(Vector3(0.0, 1.0, 30.0))
	await _pose_shot("01_front_door_open",
		Vector3(8.0, 3.2, 14.5), Vector3(8.0, 1.8, 6.8))

	# 2. Player standing on the veranda.
	await _pose_player(Vector3(8.0, 0.30, 9.2))
	await _pose_shot("02_player_on_veranda",
		Vector3(11.5, 3.0, 12.5), Vector3(8.0, 1.0, 8.8))

	# 3. Player passing through the doorway.
	await _pose_player(Vector3(8.0, 0.30, 7.0))
	await _pose_shot("03_player_through_doorway",
		Vector3(11.0, 2.8, 9.5), Vector3(8.0, 1.0, 6.5))

	# 4. Player standing inside the house.
	await _pose_player(Vector3(8.0, 0.30, 4.8))
	await _pose_shot("04_player_inside_house",
		Vector3(11.5, 3.2, 8.5), Vector3(8.0, 1.0, 4.5))

	# 5. Player exiting the house (back on veranda/yardside threshold).
	await _pose_player(Vector3(8.0, 0.30, 8.6))
	await _pose_shot("05_player_exiting_house",
		Vector3(5.0, 3.0, 11.5), Vector3(8.0, 1.0, 7.8))

	print("capture_home_entry_fix: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 5 else 1)


func _wait_for_world() -> void:
	for _frame: int in READY_MAX_FRAMES:
		_hide_canvas_layers()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			continue
		if _spread(image) > READY_SPREAD:
			return
	push_warning("capture_home_entry_fix: world never produced a non-uniform frame.")


func _pose_player(pos: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	# Let physics settle the character onto the floor/colliders.
	for _frame: int in 20:
		_hide_canvas_layers()
		await process_frame
	_player.velocity = Vector3.ZERO
	for _frame: int in 10:
		_hide_canvas_layers()
		await process_frame
	print("POSE player=%s" % str(_player.global_position))


func _pose_shot(label: String, eye: Vector3, look: Vector3) -> void:
	_rig.set("follow_paused", true)
	_rig.global_position = eye
	_rig.look_at(look, Vector3.UP)
	await _write(label)


func _write(label: String) -> void:
	_hide_canvas_layers()
	for _frame: int in SHOT_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_home_entry_fix: no image for %s" % label)
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		push_error("capture_home_entry_fix: blank frame for %s (spread %d)" % [label, spread])
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [OUT_DIR, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("capture_home_entry_fix: failed to save %s" % path)
		_failed += 1
		return
	_written += 1
	print("CAPTURE OK   %s  (%dx%d, spread %d) player=%s" % [
		path, image.get_width(), image.get_height(), spread, str(_player.global_position)
	])


func _spread(image: Image) -> int:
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
