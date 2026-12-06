extends Node3D
## READ-ONLY verification for the duplicate Farm board removal.
##
## Loads the PRODUCTION `VillageWorld.tscn`, hides the HUD, places the girl at the farm
## approach, and captures the farm area from the road plus a wide overview and a close-up
## of the official Farm marker. It also prints the Farm/Markers subtrees and asserts that
## no `FarmSign*` node survives anywhere in the scene.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/village_farm_board_check/FarmBoardCheck.tscn

const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/village_farm_board_check"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24

var _world: VillageWorld = null
var _camera: Camera3D = null
var _player: Player3D = null
var _failures: int = 0
var _written: int = 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("farm_check: writing to %s" % OUT_DIR)
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		print("FARM CHECK RESULT: FAIL - cannot load VillageWorld.tscn")
		get_tree().quit(1)
		return
	add_child(_world)
	var world_cam: Camera3D = _world.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if world_cam != null:
		world_cam.current = true
	await _wait_for_world()
	await _frames(24)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		_fail("no Player node")
		_finish()
		return
	_set_hud_visible(false)
	# Park the girl at the farm approach on the road shoulder, facing the farm.
	_player.global_position = Vector3(-3.0, 1.0, -57.0)
	_player.rotation.y = -PI * 0.5
	await _frames(6)
	# Free camera: deterministic framing, independent of the follow rig.
	_camera = Camera3D.new()
	_camera.fov = 55.0
	_camera.near = 0.05
	_camera.far = 120.0
	add_child(_camera)
	_camera.current = true
	_check_tree()
	await _shot("farm_overview", Vector3(12.0, 19.0, -44.0), Vector3(-14.0, 0.0, -66.0), 55.0)
	await _shot("farm_approach_front", Vector3(3.0, 3.6, -50.0), Vector3(-13.0, 1.2, -64.0), 52.0)
	await _shot("farm_approach_left", Vector3(-1.0, 2.8, -52.0), Vector3(-13.5, 1.2, -64.0), 52.0)
	await _shot("farm_board_spot", Vector3(-4.0, 2.0, -52.0), Vector3(-13.0, 1.4, -59.0), 46.0)
	await _shot("farm_marker_close", Vector3(-3.5, 2.3, -66.5), Vector3(-11.6, 1.7, -72.4), 42.0)
	_finish()


func _check_tree() -> void:
	var farm: Node = _world.get_node_or_null("Farm")
	var markers: Node = _world.get_node_or_null("Markers")
	print("Farm children: %s" % _child_names(farm))
	print("Markers children: %s" % _child_names(markers))
	for bad: String in ["FarmSignBacking", "FarmSignFace", "FarmSignLabel"]:
		var found: Node = _find_named(_world, bad)
		if found != null:
			_fail("duplicate node still present: %s (parent %s)" % [bad, found.get_parent().name])
		else:
			print("   ok   no %s in the scene" % bad)
	for good: String in ["Marker_farm", "MarkerPost", "MarkerRing", "MarkerPlate", "MarkerPrompt"]:
		var found: Node = _find_named(_world.get_node_or_null("Markers"), good)
		if found == null:
			_fail("official marker component missing: %s" % good)
		else:
			print("   ok   official marker has %s (parent %s)" % [good, found.get_parent().name])
	# Count FARM boards by their marker plates.
	var farm_plates: int = 0
	var plates: Array = []
	_collect_plates(_world, plates)
	for plate: Node in plates:
		if plate is Label3D and String((plate as Label3D).text).begins_with("FARM"):
			farm_plates += 1
	_check(farm_plates == 1, "exactly one FARM marker plate remains (found %d)" % farm_plates)


func _child_names(node: Node) -> String:
	if node == null:
		return "<missing>"
	var names: Array[String] = []
	for child: Node in node.get_children():
		names.append(String(child.name))
	names.sort()
	return ", ".join(names)


func _collect_plates(node: Node, out: Array) -> void:
	if node is Label3D:
		out.append(node)
	for child: Node in node.get_children():
		_collect_plates(child, out)


func _shot(shot_name: String, from: Vector3, at: Vector3, fov: float) -> void:
	_camera.fov = fov
	_camera.look_at_from_position(from, at, Vector3.UP)
	for settle: int in 4:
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


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("farm_check: world on screen after %d frames." % frames)
			return
	_fail("village never rendered within %d frames" % WORLD_READY_MAX_FRAMES)


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


func _find_named(node: Node, target: String) -> Node:
	if node == null:
		return null
	if String(node.name) == target:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_named(child, target)
		if found != null:
			return found
	return null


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


func _finish() -> void:
	print("")
	if _failures == 0:
		print("FARM CHECK RESULT: PASS (%d shots)." % _written)
		get_tree().quit(0)
	else:
		print("FARM CHECK RESULT: FAIL - %d issue(s), %d shots." % [_failures, _written])
		get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
