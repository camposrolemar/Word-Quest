extends SceneTree
## Visual QA for the HOME / Day 1 provincial-house redesign.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       --script res://scripts/tools/capture_home_redesign.gd
##
## MUST run windowed: the headless dummy driver returns an empty viewport texture, and a blank
## PNG looks exactly like a successful capture. Every shot is checked for pixel spread and the
## tool exits non-zero if any write fails. Output lives beside the project (ReviewPaths), never
## under res:// so screenshots are not imported as game textures.
##
## Poses are explicit review cameras, except shot 02 which uses the real follow rig standing on
## the HOME marker -- the view a learner actually gets on approach.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "home_redesign"
const HUD_NODE: String = "HUD"
const SETTLE_FRAMES: int = 40
const SHOT_FRAMES: int = 8
const READY_SPREAD: int = 24
const READY_MAX_FRAMES: int = 900

var _world: Node3D = null
var _rig: Node3D = null
var _player: Node3D = null
var _written: int = 0
var _failed: int = 0


func _initialize() -> void:
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_home_redesign: cannot load %s" % WORLD_SCENE)
		quit(1)
		return
	var out_dir: String = "%s/%s" % [ReviewPaths.world_screens(), OUT_DIR]
	DirAccess.make_dir_recursive_absolute(out_dir)
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_player = _world.get_node_or_null("Player") as Node3D
	# The HUD is built later in VillageWorld._ready(), so hiding canvases here would be undone
	# when that layer is created. _hide_canvas_layers() re-runs after the world is up and before
	# every shot. This only affects this QA process; the shipped scene is never touched.
	_hide_canvas_layers()
	_run(out_dir)


func _hide_canvas_layers() -> void:
	for layer: Node in _world.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false


func _run(out_dir: String) -> void:
	await _wait_for_world()
	for frame: int in SETTLE_FRAMES:
		await process_frame
	# 01: square-on front, the facade the road sees.
	await _pose_shot(out_dir, "01_front_facade",
		Vector3(9.0, 3.4, 19.0), Vector3(9.0, 2.7, 6.5), false)
	# 02: the real follow rig with the learner on the HOME marker.
	await _approach_shot(out_dir, "02_player_approach")
	# 03: three-quarter from the east, showing the gable end and the veranda posts.
	await _pose_shot(out_dir, "03_three_quarter",
		Vector3(19.5, 5.4, 15.5), Vector3(9.0, 2.5, 5.5), false)
	# 04: wide view: yard, gate, road and the neighbouring village beyond.
	await _pose_shot(out_dir, "04_yard_and_village",
		Vector3(1.0, 10.5, 27.0), Vector3(8.0, 1.8, -6.0), false)
	# 05: close detail of roof, jalousies, veranda and entrance.
	await _pose_shot(out_dir, "05_roof_veranda_detail",
		Vector3(10.4, 4.1, 13.4), Vector3(8.4, 2.4, 6.7), false)
	print("capture_home_redesign: %d written, %d failed." % [_written, _failed])
	quit(0 if _failed == 0 and _written == 5 else 1)


func _wait_for_world() -> void:
	for frame: int in READY_MAX_FRAMES:
		# The layer is created during the world's first frames, so keep hiding it until the
		# scene has actually settled.
		_hide_canvas_layers()
		await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = root.get_texture().get_image()
		if image == null:
			continue
		if _spread(image) > READY_SPREAD:
			return
	push_warning("capture_home_redesign: world never produced a non-uniform frame.")


func _pose_shot(out_dir: String, label: String, eye: Vector3, look: Vector3, _keep_player: bool) -> void:
	if _rig == null:
		push_error("capture_home_redesign: no CameraRig; skipped %s" % label)
		_failed += 1
		return
	if _player != null:
		_player.global_position = Vector3(0.0, 1.0, 30.0)
	_rig.set("follow_paused", true)
	_rig.global_position = eye
	_rig.look_at(look, Vector3.UP)
	await _write(out_dir, label)


func _approach_shot(out_dir: String, label: String) -> void:
	if _rig == null or _player == null:
		push_error("capture_home_redesign: no rig or player; skipped %s" % label)
		_failed += 1
		return
	var anchor: Vector3 = _world.call("marker_anchor", "home") as Vector3
	_player.global_position = anchor
	_rig.set("offset", Vector3(0.0, 4.6, 6.6))
	_rig.set("look_offset", Vector3.ZERO)
	_rig.set("follow_paused", false)
	for frame: int in 30:
		await process_frame
	await _write(out_dir, label)


func _write(out_dir: String, label: String) -> void:
	_hide_canvas_layers()
	for frame: int in SHOT_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_home_redesign: no image for %s" % label)
		_failed += 1
		return
	var spread: int = _spread(image)
	if spread <= READY_SPREAD:
		push_error("capture_home_redesign: blank frame for %s (spread %d)" % [label, spread])
		_failed += 1
		return
	var path: String = "%s/%s_%dx%d.png" % [out_dir, label, image.get_width(), image.get_height()]
	if image.save_png(path) != OK:
		push_error("capture_home_redesign: failed to save %s" % path)
		_failed += 1
		return
	_written += 1
	print("CAPTURE OK   %s  (%dx%d, spread %d)" % [path, image.get_width(), image.get_height(), spread])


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
