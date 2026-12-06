extends SceneTree
## Visual QA captures for the production Gymnasium's compact FIBA-proportional court.
##
##   Godot.exe --path <project> --script res://scripts/tools/capture_gym_court.gd
##
## MUST run windowed: under `--headless` the dummy display driver returns an empty viewport
## texture and every PNG would be blank. Each image is checked for non-uniform pixels and the
## tool exits non-zero if any shot is blank.
##
## Shots go to `<project>-review/build/screenshots/gymnasium_court/`, outside `res://` so Godot
## never imports them (see `review_paths.gd`).
##
## The roof and its trusses are hidden for the two overhead poses only: the barrel vault is
## opaque and would fill the frame from above. Every other pose is shot under the roof, and the
## end views show the roof, the posts and the bleachers as built.
##
## Hiding the roof means un-batching the Gymnasium for that pose. `StaticMeshBatcher` merges
## each authored root into `StaticBatches/Batch_<root>` and hides the originals, so switching
## the authored `ArchedRoof` node off has no effect while the batch is drawn. The batch is
## switched off, every original mesh under `Gymnasium` is shown, the roof node is hidden, the
## two overhead poses are taken, and then both the roof and the batch are restored exactly.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR_SUFFIX: String = "gymnasium_court"
const SETTLE_FRAMES: int = 8
const WARM_UP_FRAMES: int = 60

var _world: Node3D = null
var _camera: Camera3D = null
var _rig: Node3D = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0
var _save: TestSaveGuard = null


func _initialize() -> void:
	_save = TestSaveGuard.new("capture_gym_court")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_DIR_SUFFIX]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("capture_gym_court: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	_world = packed.instantiate() as Node3D
	root.add_child(_world)
	_camera = Camera3D.new()
	_camera.name = "QACamera"
	_camera.fov = 62.0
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
	# Overhead poses: the barrel roof is opaque, so it is taken out of the way for these only.
	_set_gym_batch(false)
	_set_roof_visible(false)
	await _shoot_orthographic("court_top_down",
		Vector3(13.0, 20.0, -98.0), 17.0)
	await _shoot("both_hoops", Vector3(13.0, 15.0, -85.0), Vector3(13.0, 1.0, -98.0))
	_set_roof_visible(true)
	_set_gym_batch(true)
	await _shoot("court_elevated", Vector3(20.4, 3.9, -90.6), Vector3(12.0, 0.4, -98.0))
	await _shoot("court_west_end", Vector3(9.6, 3.4, -94.4), Vector3(6.5, 2.7, -98.4))
	await _shoot("court_east_end", Vector3(16.4, 3.4, -94.4), Vector3(19.5, 2.7, -98.4))
	await _shoot("three_point_detail", Vector3(10.6, 4.1, -101.6), Vector3(6.6, 0.0, -99.6))
	await _shoot("key_and_free_throw_detail",
		Vector3(11.0, 4.5, -92.6), Vector3(8.2, 0.2, -98.2))
	await _shoot("bleachers_and_clearance",
		Vector3(10.4, 2.3, -95.8), Vector3(13.4, 1.3, -102.2))
	await _shoot_gameplay_camera()
	print("capture_gym_court: %d written, %d blank/invalid." % [_written, _blank])
	if _written != 9:
		push_error("capture_gym_court: wrote %d of 9 expected shots." % _written)
	_finish(0 if _blank == 0 and _written == 9 else 1)


func _shoot(name: String, eye: Vector3, look: Vector3) -> void:
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	if _rig != null:
		_rig.set_process(false)
		_rig.set("follow_paused", true)
	_camera.global_position = eye
	_camera.look_at(look, Vector3.UP)
	_camera.make_current()
	await _write(name)


## Straight down, which is the only pose that shows whether the court is proportionally correct.
func _shoot_orthographic(name: String, eye: Vector3, size: float) -> void:
	if _rig != null:
		_rig.set_process(false)
		_rig.set("follow_paused", true)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = size
	_camera.global_transform = Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0.0, 0.0)), eye)
	_camera.make_current()
	await _write(name)


## The learner's own view: the real follow rig behind the avatar on the court.
func _shoot_gameplay_camera() -> void:
	_set_hud(true)
	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	if player != null:
		player.global_position = Vector3(13.0, 1.0, -96.2)
	if _rig != null:
		_rig.set_process(true)
		_rig.set("follow_paused", false)
		_world.call("apply_camera_framing", "")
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
		push_error("capture_gym_court: no viewport image for '%s' (was this run --headless?)." % name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, name]
	if image.save_png(path) != OK:
		push_error("capture_gym_court: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_gym_court: '%s' looks blank (channel spread %d)." % [name, spread])
		_blank += 1
		return
	print("capture_gym_court: wrote %s  (%dx%d, channel spread %d)" % [
		path, image.get_width(), image.get_height(), spread])
	_written += 1


func _set_hud(shown: bool) -> void:
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer if _world != null else null
	if hud != null:
		hud.visible = shown


func _set_roof_visible(shown: bool) -> void:
	var interior: Node3D = _world.get_node_or_null("Gymnasium/GymInterior") as Node3D
	if interior == null:
		push_error("capture_gym_court: no GymInterior; the roof cannot be hidden.")
		return
	for wanted: String in ["ArchedRoof", "RoofStructure"]:
		var node: Node3D = _find_by_name(interior, wanted)
		if node == null:
			push_error("capture_gym_court: '%s' not found under GymInterior." % wanted)
			continue
		node.visible = shown
		print("capture_gym_court: %s visible=%s" % [wanted, str(node.visible)])


## Switches the Gymnasium between the merged batch and its authored meshes, keeping the
## authored visibility values so the batch can be restored without showing anything that the
## world, not the batcher, had hidden.
var _saved_visibility: Array = []
func _set_gym_batch(enabled: bool) -> void:
	var batches: Node3D = _world.get_node_or_null("StaticBatches") as Node3D
	var batch: Node3D = batches.get_node_or_null("Batch_Gymnasium") as Node3D if batches != null else null
	if batch == null:
		push_warning("capture_gym_court: no Batch_Gymnasium; the roof cannot be cleared.")
		return
	batch.visible = enabled
	var gym: Node3D = _world.get_node_or_null("Gymnasium") as Node3D
	if not enabled:
		_saved_visibility.clear()
		for mesh: MeshInstance3D in _meshes(gym):
			_saved_visibility.append([mesh, mesh.visible])
			mesh.visible = true
		return
	for entry: Array in _saved_visibility:
		var mesh: MeshInstance3D = entry[0] as MeshInstance3D
		if is_instance_valid(mesh):
			mesh.visible = bool(entry[1])
	_saved_visibility.clear()


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node == null:
		return out
	var mesh: MeshInstance3D = node as MeshInstance3D
	if mesh != null:
		out.append(mesh)
	for child: Node in node.get_children():
		out.append_array(_meshes(child))
	return out


## Depth-first lookup by node name, so a re-parented roof still resolves.
func _find_by_name(root: Node, wanted: String) -> Node3D:
	if String(root.name) == wanted:
		return root as Node3D
	for child: Node in root.get_children():
		var found: Node3D = _find_by_name(child, wanted)
		if found != null:
			return found
	return null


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
