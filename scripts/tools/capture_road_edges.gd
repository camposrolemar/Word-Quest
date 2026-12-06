extends Node
## EVIDENCE CAPTURE ONLY. Photographs the production `VillageWorld` road edges.
##
## Views: the road from above (wide and close), the learner's own follow camera, and each edge at
## ground level with the Boy and the Girl standing beside it.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 800x600 \
##       scenes/tools/capture_road_edges.tscn -- after
##
## The last argument is the folder under `res://build/road_edges/`.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
## Inside the asphalt, 0.9 m from the 3.5 m edge.
const NEAR_EDGE_X: float = 2.6
const VIEW_Z: float = 12.8

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _out_dir: String = ""
var _written: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "capture"
	_out_dir = "res://build/road_edges/%s" % label
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in ["boy", "girl"]:
		await _capture_character(character_id)
	print("ROAD EDGES: wrote %d frame(s) to %s" % [_written, _out_dir])
	get_tree().quit(0 if _written > 0 else 1)


func _capture_character(character_id: String) -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path("%s/%s" % [_out_dir, character_id])
	)
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	add_child(_world)
	await _wait_for_world()
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("road edges: no production Player3D")
		_world.queue_free()
		return
	# The learner's own camera first, with the HUD in place: that is the view being complained about.
	await _place(Vector3(NEAR_EDGE_X, 1.2, VIEW_Z))
	for _frame: int in 40:
		await get_tree().process_frame
	await _capture("%s/normal_camera_%s.png" % [character_id, character_id])
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_world.set_process(false)
	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 40.0
	_camera.near = 0.03
	_camera.current = true
	add_child(_camera)
	# Overhead, wide: the whole roadway and both edges with the centre dashes.
	_frame_camera(Vector3(0.0, 15.0, VIEW_Z + 10.0), Vector3(0.0, 0.0, VIEW_Z - 1.0))
	await _capture("%s/overhead_wide_%s.png" % [character_id, character_id])
	# Overhead, close: the paint and the asphalt-to-verge join at both sides.
	_frame_camera(Vector3(0.0, 5.5, VIEW_Z + 4.4), Vector3(0.0, 0.0, VIEW_Z))
	await _capture("%s/overhead_close_%s.png" % [character_id, character_id])
	for side: String in ["right", "left"]:
		await _place(Vector3(NEAR_EDGE_X if side == "right" else -NEAR_EDGE_X, 1.2, VIEW_Z))
		var edge_x: float = 3.5 if side == "right" else -3.5
		# Look along the edge from just outside it, so the join runs the length of the frame.
		_frame_camera(
			Vector3(edge_x + (1.4 if side == "right" else -1.4), 1.05, VIEW_Z - 3.2),
			Vector3(edge_x, 0.05, VIEW_Z + 1.6)
		)
		await _capture("%s/%s_edge_%s.png" % [character_id, side, character_id])
	_camera.current = false
	_world.queue_free()
	_world = null
	_player = null
	_camera = null
	await get_tree().process_frame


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


func _frame_camera(at: Vector3, target: Vector3) -> void:
	_camera.global_position = at
	_camera.look_at(target, Vector3.UP)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("road edges: no viewport image")
		return
	if image.save_png("%s/%s" % [_out_dir, path]) != OK:
		push_error("road edges: cannot write %s" % path)
		return
	_written += 1


func _wait_for_world() -> void:
	for _frame: int in 400:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null:
			return
