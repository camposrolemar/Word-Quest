extends SceneTree
## Visual QA captures for the production Church (Day 3) after the parish-church redesign.
##
##   Godot.exe --path <project> --script res://scripts/tools/capture_church.gd
##
## MUST run windowed: under `--headless` the dummy display driver returns an empty viewport
## texture and every PNG would be blank. Each image is checked for non-uniform pixels and the
## tool exits non-zero if any shot is blank.
##
## Shots go to `<project>-review/build/screenshots/church/`, outside `res://` so Godot never
## imports them (see `review_paths.gd`).
##
## The eight shots are the review list: front elevation, front three-quarter, side elevation,
## rear, bell-tower close-up, entrance close-up, the open churchyard with no fence, and the
## learner's own gameplay camera at the Day 3 signpost.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR_SUFFIX: String = "church"
const SETTLE_FRAMES: int = 8
const WARM_UP_FRAMES: int = 60
const SITE: Vector3 = Vector3(-11.0, 0.0, -34.0)
const MARKER: Vector3 = Vector3(-8.6, 0.0, -25.4)

var _world: Node3D = null
var _camera: Camera3D = null
var _rig: Node3D = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_church")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_church: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_camera = Camera3D.new()
	_camera.name = "QACamera"
	_camera.fov = 58.0
	_camera.near = 0.05
	_camera.far = 400.0
	root.add_child(_camera)
	_rig = _world.get_node_or_null("CameraRig") as Node3D
	_run()


func _run() -> void:
	for _i in WARM_UP_FRAMES:
		_set_hud(false)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image()
	_set_hud(false)
	if _rig != null:
		_rig.call("snap_to_target")
		_rig.set("follow_paused", true)
		_rig.set_process(false)
	await _shoot("front_elevation",
		SITE + Vector3(0.0, 6.4, 24.0), SITE + Vector3(0.0, 6.2, 0.0))
	await _shoot("front_three_quarter",
		SITE + Vector3(-14.0, 9.0, 19.0), SITE + Vector3(0.4, 5.6, -0.5))
	await _shoot("side_elevation",
		SITE + Vector3(-19.0, 5.2, -1.0), SITE + Vector3(0.0, 4.2, -1.0))
	await _shoot("rear_view",
		SITE + Vector3(2.0, 7.0, -18.0), SITE + Vector3(0.0, 4.6, -4.0))
	await _shoot("gable_closeup",
		SITE + Vector3(-4.5, 10.0, 5.0), SITE + Vector3(0.0, 8.6, 1.0))
	await _shoot("main_entrance_closeup",
		SITE + Vector3(-1.8, 2.1, 9.6), SITE + Vector3(0.0, 2.5, 3.4))
	await _shoot("churchyard_no_fence",
		SITE + Vector3(-15.0, 8.0, 21.0), SITE + Vector3(1.0, 2.6, 2.0))
	await _shoot_gameplay_camera()
	print("capture_church: %d written, %d blank/invalid." % [_written, _blank])
	if _written != 8:
		push_error("capture_church: wrote %d of 8 expected shots." % _written)
	_finish(0 if _blank == 0 and _written == 8 else 1)


func _shoot(name: String, eye: Vector3, look: Vector3) -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	if _rig != null:
		_rig.set_process(false)
		_rig.set("follow_paused", true)
	_camera.global_position = eye
	_camera.look_at(look, Vector3.UP)
	_camera.make_current()
	await _write(name)


## The learner's own view: the real follow rig behind the avatar at the Day 3 signpost.
func _shoot_gameplay_camera() -> void:
	_set_hud(true)
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = MARKER + Vector3(0.0, 1.0, 0.0)
	if _rig != null:
		_rig.set_process(true)
		_rig.set("follow_paused", false)
		_world.call("apply_camera_framing", "church")
		_rig.call("snap_to_target")
		_rig.set("follow_paused", true)
		_rig.set_process(false)
		var rig_camera: Camera3D = _rig as Camera3D
		if rig_camera == null:
			for child: Node in _rig.get_children():
				if child is Camera3D:
					rig_camera = child as Camera3D
		if rig_camera != null:
			rig_camera.make_current()
	await _write("gameplay_camera")


func _write(name: String) -> void:
	for _i in SETTLE_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("capture_church: no viewport image for '%s' (was this run --headless?)." % name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, name]
	if image.save_png(path) != OK:
		push_error("capture_church: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_church: '%s' looks blank (channel spread %d)." % [name, spread])
		_blank += 1
		return
	print("capture_church: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread,
	])
	_written += 1


func _set_hud(shown: bool) -> void:
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer if _world != null else null
	if hud != null:
		hud.visible = shown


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


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		quit(1)
		return
	quit(code)
