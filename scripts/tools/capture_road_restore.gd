extends Node
## EVIDENCE CAPTURE ONLY. Photographs the restored production road — asphalt, both concrete
## shoulders, both curbs and the dashed centre line — and the learner's shoes on the white paint.
##
## Shots per character, all through the real `VillageWorld` and the real follow camera:
##   01 standing on a centre dash       02 walking across a dash
##   03 running across a dash           04 standing on plain asphalt
##   05 standing on the west shoulder   06 standing on the east shoulder
## and one overhead inspection shot of the whole cross-section, using the world's own rig.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 1280x720 \
##       scenes/tools/capture_road_restore.tscn -- restored
##
## The last argument is the folder under `res://build/road_restore/`. MUST run windowed: under
## `--headless` the dummy display returns an empty viewport, so every PNG would be blank.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTERS: Array[String] = ["boy", "girl"]
## The dash nearest the spawn runs roughly z = 11.1 .. 13.9; its centre is the standing spot.
const DASH_CENTRE_Z: float = 12.5
const DASH_LOW_Z: float = 11.1
const DASH_HIGH_Z: float = 13.9
## Between two dashes of the spawn area: same stretch of road, no paint.
const ASPHALT_Z: float = 16.6
## Middle of the concrete edge strip: asphalt ends at 3.5, strip ends at 3.70, curb at 3.88.
const SHOULDER_X: float = 3.6

var _world: VillageWorld = null
var _player: Player3D = null
var _rig: FollowCamera3D = null
var _camera: Camera3D = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "restored"
	_out_dir = "res://build/road_restore/%s" % label
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in CHARACTERS:
		await _capture_character(character_id)
	print("ROAD RESTORE: wrote %d frame(s) to %s (%d blank)" % [_written, _out_dir, _blank])
	get_tree().quit(0 if _written > 0 and _blank == 0 else 1)


func _capture_character(character_id: String) -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("%s/%s" % [_out_dir, character_id])
	)
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	add_child(_world)
	await _wait_for_world()
	_player = _world.get_node_or_null("Player") as Player3D
	_rig = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if _player == null or _rig == null:
		push_error("road restore: no production Player/CameraRig")
		_world.queue_free()
		_world = null
		_blank += 1
		return
	print("")
	print("== %s ==" % character_id.to_upper())
	await _report_geometry()
	# The HUD is a game overlay, not road evidence; it hides the shoulders under its frame.
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	await _standing("%s/01_standing_marking_%s.png" % [character_id, character_id],
		Vector3(0.0, 1.2, DASH_CENTRE_Z))
	await _stride("%s/02_walking_marking_%s.png" % [character_id, character_id], false)
	await _stride("%s/03_running_marking_%s.png" % [character_id, character_id], true)
	await _standing("%s/04_standing_asphalt_%s.png" % [character_id, character_id],
		Vector3(0.0, 1.2, ASPHALT_Z))
	await _standing("%s/05_standing_west_shoulder_%s.png" % [character_id, character_id],
		Vector3(-SHOULDER_X, 1.2, DASH_CENTRE_Z))
	await _standing("%s/06_standing_east_shoulder_%s.png" % [character_id, character_id],
		Vector3(SHOULDER_X, 1.2, DASH_CENTRE_Z))
	# Low 3/4 view along the east edge: the edge strip and the curb lip in cross-section.
	await _inspect(
		"%s/07_curb_closeup_%s.png" % [character_id, character_id],
		Vector3(5.0, 0.42, DASH_CENTRE_Z - 3.4), Vector3(3.8, 0.05, DASH_CENTRE_Z - 0.2)
	)
	if character_id == CHARACTERS[0]:
		await _overhead()
	_rig.follow_paused = false
	_world.queue_free()
	_world = null
	_player = null
	_rig = null
	await get_tree().process_frame


## Minimises the HUD, parks the avatar and freezes the real rig on it.
func _standing(path: String, at: Vector3) -> void:
	await _place(at)
	_rig.call("snap_to_target")
	_rig.follow_paused = true
	for _frame: int in 8:
		await get_tree().process_frame
	await _capture(path, at)


## Walks or runs north across the spawn dash and writes the frame taken on the paint.
func _stride(path: String, sprint: bool) -> void:
	# `_place()` parks the avatar by stopping its physics; movement needs it back on.
	_player.set_physics_process(true)
	_player.global_position = Vector3(0.0, 1.2, DASH_HIGH_Z + 3.6)
	_player.rotation.y = PI
	_player.velocity = Vector3.ZERO
	for _frame: int in 20:
		await get_tree().physics_frame
	_rig.follow_paused = false
	_rig.call("snap_to_target")
	_player.external_sprint = sprint
	Input.action_press("move_up")
	# Advance until both feet are over the dash, then shoot without stopping the walk.
	var shots: int = 0
	for _frame: int in 400:
		await get_tree().physics_frame
		var z: float = _player.global_position.z
		# Shoot once the avatar is properly over the paint rather than on its leading edge.
		if z <= DASH_CENTRE_Z + 0.5 and z >= DASH_LOW_Z:
			await RenderingServer.frame_post_draw
			await _capture(path if shots == 0 else "", _player.global_position)
			shots += 1
			if shots >= 3:
				break
	Input.action_release("move_up")
	_player.external_sprint = false
	await get_tree().physics_frame
	if shots == 0:
		push_error("road restore: never reached the paint while striding to '%s'" % path)
		_blank += 1
	_rig.follow_paused = true


## Overhead cross-section of the restored road, from the world's own follow rig camera.
func _overhead() -> void:
	await _inspect(
		"overhead_road_%s.png" % CHARACTERS[0],
		Vector3(0.0, 9.0, DASH_CENTRE_Z + 7.2), Vector3(0.0, 0.0, DASH_CENTRE_Z - 0.6)
	)


## One freeze-frame from a temporary inspection camera at an arbitrary spot.
func _inspect(path: String, at: Vector3, target: Vector3) -> void:
	if _camera == null:
		_camera = Camera3D.new()
		_camera.name = "RoadRestoreInspection"
		_camera.fov = 42.0
		_camera.near = 0.01
		_camera.current = true
		add_child(_camera)
	_camera.global_position = at
	_camera.look_at(target, Vector3.UP)
	for _frame: int in 6:
		await get_tree().process_frame
	await _capture(path, at)
	_camera.current = false
	_camera.queue_free()
	_camera = null


func _place(at: Vector3) -> void:
	_player.set_physics_process(true)
	_player.global_position = at
	_player.rotation.y = PI
	_player.velocity = Vector3.ZERO
	var settled: int = 0
	for frame: int in 240:
		await get_tree().physics_frame
		if frame < 12:
			continue
		if _player.is_on_floor() and absf(_player.velocity.y) < 0.01:
			settled += 1
			if settled >= 8:
				break
		else:
			settled = 0
	_player.set_physics_process(false)


func _report_geometry() -> void:
	var road: MeshInstance3D = _world.get_node_or_null("Road") as MeshInstance3D
	var curbs: int = 0
	if road != null:
		for child: Node in road.get_children():
			if str(child.name).begins_with("RoadCurb"):
				curbs += 1
	var surfaces: int = road.mesh.get_surface_count() if road != null else 0
	print("  road node: %s  surfaces: %d  curb meshes: %d" % [
		"present" if road != null else "MISSING", surfaces, curbs,
	])
	var dashes: Array = _dash_centres()
	print("  paint stripes: %d  dash near spawn: %s" % [
		dashes.size(), str(_nearest_dash(DASH_CENTRE_Z)),
	])
	for x: float in [0.0, 3.2, SHOULDER_X, 4.30]:
		print("  floor at x=%+.2f z=%.2f: %.4f   paint there: %.4f" % [
			x, DASH_CENTRE_Z, _floor_at(Vector3(x, 3.0, DASH_CENTRE_Z)),
			_paint_height(DASH_CENTRE_Z),
		])


func _paint_height(z: float) -> float:
	var markings: MeshInstance3D = _world.get_node_or_null("Road/RoadMarkings") as MeshInstance3D
	if markings == null:
		return NAN
	var highest: float = NAN
	var arrays: Array = markings.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for vertex: Vector3 in vertices:
		var world: Vector3 = markings.global_transform * vertex
		if absf(world.z - z) <= 1.4 and absf(world.x) < 0.3:
			highest = world.y if is_nan(highest) else maxf(highest, world.y)
	return highest


func _dash_centres() -> Array:
	var markings: MeshInstance3D = _world.get_node_or_null("Road/RoadMarkings") as MeshInstance3D
	var out: Array = []
	if markings == null:
		return out
	var arrays: Array = markings.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var seen: Dictionary = {}
	for vertex: Vector3 in vertices:
		seen[int(round(vertex.z * 100.0))] = true
	var zs: Array = seen.keys()
	zs.sort()
	var low: float = NAN
	for key: int in zs:
		var z: float = float(key) / 100.0
		if is_nan(low):
			low = z
			continue
		out.append((low + z) * 0.5)
		low = z
	return out


func _nearest_dash(z: float) -> float:
	var best: float = z
	var best_distance: float = INF
	for centre: float in _dash_centres():
		var distance: float = absf(centre - z)
		if distance < best_distance:
			best_distance = distance
			best = centre
	return best


func _floor_at(from: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		from, from + Vector3.DOWN * 8.0
	)
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	return float(hit.get("position", Vector3.ZERO).y) if not hit.is_empty() else NAN


func _capture(path: String, at: Vector3) -> void:
	if path == "":
		return
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("road restore: no viewport image for '%s'" % path)
		_blank += 1
		return
	var full: String = "%s/%s" % [_out_dir, path]
	if image.save_png(ProjectSettings.globalize_path(full)) != OK:
		push_error("road restore: cannot write %s" % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("road restore: '%s' looks blank (spread %d)" % [path, spread])
		_blank += 1
		return
	print("  wrote %s  (spread %d, at x=%.2f z=%.2f)" % [
		full, spread, at.x, at.z,
	])
	_written += 1


func _pixel_spread(image: Image) -> int:
	var min_v: int = 255
	var max_v: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var c: Color = image.get_pixel(x, y)
			for channel: float in [c.r, c.g, c.b]:
				min_v = mini(min_v, int(channel * 255.0))
				max_v = maxi(max_v, int(channel * 255.0))
	return max_v - min_v


func _wait_for_world() -> void:
	for _frame: int in 900:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > 8:
			return
	push_warning("road restore: no world frame; shooting anyway")
