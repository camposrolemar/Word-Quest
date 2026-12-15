extends Node
## Visual QA capture for the roadside electrical network.
##
## Renders, into one 1280x720 SubViewport, the production `VillageWorld` (hub backdrop
## mode: the real village, no avatar, HUD or save writes) from the eight angles the QA
## brief asks for, plus two isolated `ElectricalTestScene` views for pole/cable
## proportions. Writes PNGs outside `res://` through `ReviewPaths`.
##
## Run windowed (rendering is required):
##   Godot.exe --path <project> res://scenes/tools/capture_electrical_qa.tscn

const TEST_SCENE: String = "res://scenes/world/ElectricalTestScene.tscn"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CAPTURE_SIZE: Vector2i = Vector2i(1280, 720)
const OUT_SUBDIR: String = "electrical_qa"
const BUILD_MAX_FRAMES: int = 2400
const SETTLE_FRAMES: int = 30
const SHOT_FRAMES: int = 5

const TEST_SHOTS: Array[Dictionary] = [
	{
		"name": "test_01_full_network",
		"from": Vector3(0.0, 26.0, 14.0),
		"to": Vector3(4.0, 2.0, -90.0),
	},
	{
		"name": "test_02_service_drops",
		"from": Vector3(0.5, 3.0, 4.0),
		"to": Vector3(3.5, 4.0, -32.0),
	},
]

const VILLAGE_SHOTS: Array[Dictionary] = [
	{
		# 1. Full village elevated view: Home through the Gymnasium, both sides of the line.
		"name": "01_full_village_elevated",
		"from": Vector3(9.0, 27.0, 26.0),
		"to": Vector3(4.0, 1.0, -86.0),
	},
	{
		# 2. Full village road-level view, the learner's eye line looking north.
		"name": "02_full_road_level",
		"from": Vector3(0.6, 2.2, 8.0),
		"to": Vector3(3.0, 5.0, -70.0),
	},
	{
		# 3. Home connection: pole at z = -8 to the house's north wall.
		"name": "03_home_connection",
		"from": Vector3(1.0, 3.0, -5.0),
		"to": Vector3(8.6, 3.2, 0.5),
	},
	{
		# 4. Church connection: pole at z = -26 across the street to the nave wall.
		"name": "04_church_connection",
		"from": Vector3(3.5, 3.6, -20.0),
		"to": Vector3(-5.5, 4.6, -32.5),
	},
	{
		# 5. Farm / Gym / Cold Spring overview: the gym detour and the 24 m span.
		"name": "05_farm_gym_spring_overview",
		"from": Vector3(0.0, 15.0, -62.0),
		"to": Vector3(3.0, 5.0, -104.0),
	},
	{
		# 6. School connection: pole at z = -122 to building D's south end wall.
		"name": "06_school_connection",
		"from": Vector3(1.5, 3.6, -116.0),
		"to": Vector3(11.5, 3.2, -128.0),
	},
	{
		# 7. Looking along the entire overhead line toward the School.
		"name": "07_along_overhead_line",
		"from": Vector3(2.5, 2.6, 2.0),
		"to": Vector3(5.2, 6.2, -110.0),
	},
	{
		# 8. Side view across the street, showing the sag on consecutive spans.
		"name": "08_side_cable_sag",
		"from": Vector3(24.0, 7.2, -32.0),
		"to": Vector3(5.2, 6.9, -32.0),
	},
]

var _save: TestSaveGuard = null
var _viewport: SubViewport = null
var _camera: Camera3D = null
var _out_dir: String = ""
var _written: int = 0
var _blank: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("capture_electrical_qa")
	_out_dir = "%s/%s" % [ReviewPaths.build_screenshots(), OUT_SUBDIR]
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_viewport = SubViewport.new()
	_viewport.name = "ElectricalQAViewport"
	_viewport.size = CAPTURE_SIZE
	_viewport.own_world_3d = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	_camera = Camera3D.new()
	_camera.name = "QACamera"
	_camera.fov = 62.0
	_camera.near = 0.05
	_viewport.add_child(_camera)
	_run()


func _run() -> void:
	await get_tree().process_frame
	await _capture_stage(TEST_SCENE, false, TEST_SHOTS)
	await _capture_stage(VILLAGE_SCENE, true, VILLAGE_SHOTS)
	var expected: int = TEST_SHOTS.size() + VILLAGE_SHOTS.size()
	print("capture_electrical_qa: %d written, %d blank/invalid, dir=%s" % [
		_written, _blank, _out_dir])
	get_tree().quit(0 if _blank == 0 and _written == expected else 1)


func _capture_stage(scene_path: String, hub_mode: bool, shots: Array[Dictionary]) -> void:
	var packed: PackedScene = load(scene_path) as PackedScene
	if packed == null:
		push_error("capture_electrical_qa: cannot load %s" % scene_path)
		_blank += shots.size()
		return
	var stage: Node3D = packed.instantiate() as Node3D
	if hub_mode:
		# The real village with its gameplay half switched off: no avatar, HUD, input or
		# position checkpoint, exactly the shared scenery the hub shows behind a menu.
		stage.set("hub_mode", true)
	_viewport.add_child(stage)
	await _wait_for_build(stage)
	_disable_stage_camera(stage)
	# Hub mode leaves the avatar node in the scenery but switched off. Hide it here too, so
	# the shot shows the street and the line rather than the back of a learner's head.
	var player: Node = stage.get_node_or_null("Player")
	if player is Node3D:
		(player as Node3D).visible = false
	for _frame: int in SETTLE_FRAMES:
		await get_tree().process_frame
	for shot: Dictionary in shots:
		await _take_shot(shot)
	stage.queue_free()
	await get_tree().process_frame


func _wait_for_build(stage: Node) -> void:
	# The plain QA stage builds in _ready(); only the village has a progress contract.
	if not stage.has_method("get_loading_progress"):
		for _frame: int in 8:
			await get_tree().process_frame
		return
	var frames: int = 0
	while frames < BUILD_MAX_FRAMES:
		if float(stage.call("get_loading_progress")) >= 1.0:
			return
		await get_tree().process_frame
		frames += 1
	push_warning("capture_electrical_qa: the stage did not report a finished build.")


## The village's own follow camera belongs to gameplay framing; the QA camera takes over.
func _disable_stage_camera(stage: Node) -> void:
	var rig: Node = stage.get_node_or_null("CameraRig")
	if rig == null:
		return
	rig.set_process(false)
	rig.set_physics_process(false)
	var camera: Camera3D = rig.get_node_or_null("Camera3D") as Camera3D
	if camera != null:
		camera.current = false


func _take_shot(shot: Dictionary) -> void:
	_camera.make_current()
	_camera.look_at_from_position(shot["from"] as Vector3, shot["to"] as Vector3)
	for _frame: int in SHOT_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = _viewport.get_texture().get_image()
	if image == null:
		push_error("capture_electrical_qa: no image for %s" % str(shot["name"]))
		_blank += 1
		return
	var path: String = "%s/%s.png" % [_out_dir, str(shot["name"])]
	if image.save_png(path) != OK:
		push_error("capture_electrical_qa: cannot save %s" % path)
		_blank += 1
		return
	_written += 1
	if _spread(image) < 18:
		_blank += 1
		push_warning("capture_electrical_qa: %s looks blank." % str(shot["name"]))
	print("capture_electrical_qa: wrote %s (%dx%d)" % [
		path, image.get_width(), image.get_height()])


## Cheap non-blank test: a rendered village view has a wide spread of tones.
func _spread(image: Image) -> int:
	var lowest: int = 255
	var highest: int = 0
	var step_x: int = maxi(1, image.get_width() / 32)
	var step_y: int = maxi(1, image.get_height() / 18)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(clampf(channel, 0.0, 1.0) * 255.0)
				lowest = mini(lowest, value)
				highest = maxi(highest, value)
	return highest - lowest
