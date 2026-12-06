extends Node
## PLAYBACK visual QA for the Cold Spring water states.
##
## Unlike `swim_pose_check.gd` (which seeks a frozen clip phase by phase), this harness lets the
## real controller run and captures *consecutive rendered frames* of each transition. It drives
## the production `VillageWorld` and both learner avatars through: swim, release, extended float,
## resume, water entry/exit and the first steps on grass. Every frame is written as a PNG; build a
## contact sheet from the sequence with PIL to inspect arm articulation and pose continuity.
##
##   Godot.exe --path <project> --resolution 1280x720 \
##       res://scenes/preview/swim_qa/SwimPlaybackCapture.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/swim_playback"
const SITE: Vector3 = Vector3(-11.0, 0.0, -118.0)
const FLOAT_FEET: float = -0.94
const INWARD: Vector2 = Vector2(-1.0, 0.0)
const OUTWARD: Vector2 = Vector2(1.0, 0.0)
const SETTLE: int = 30

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _drive: Variant = null
var _char: String = ""
var _shot: int = 0
var _close: bool = false


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	_camera = Camera3D.new()
	_camera.fov = 48.0
	_camera.near = 0.05
	_camera.far = 200.0
	add_child(_camera)
	for character: String in ["girl", "boy"]:
		await _run_character(character)
	print("SWIM PLAYBACK: %d frames written to %s" % [_shot, OUT_DIR])
	get_tree().quit(0)


func _run_character(character: String) -> void:
	_char = character
	GameState.reset_progress()
	GameState.set_profile("Ana" if character == "girl" else "Ben", character)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		push_error("playback QA: village scene missing")
		return
	_world = packed.instantiate() as VillageWorld
	add_child(_world)
	await _frames(SETTLE)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("playback QA: no Player in village")
		await _unload()
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	# Enter the water the way the learner does, with the real water volume and lift.
	_place(Vector3(SITE.x + 0.4, FLOAT_FEET, SITE.z))
	_drive = INWARD
	await _frames(60)
	_drive = null
	await _frames(10)
	# A side-following camera close enough to read the elbow and wrist while the controller runs.
	_close = true
	await _capture("swim", 96, 2, INWARD)
	await _capture("release", 60, 2, null)
	await _capture("float_long", 180, 6, null)
	await _capture("resume", 72, 2, INWARD)
	# Exit on the real bank, then walk: the water clips must be gone and ground locomotion intact.
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(10)
	_close = false
	await _capture_exit("water_exit", 320, 5, OUTWARD)
	await _capture("walk_after_exit", 48, 4, Vector2(1.0, 0.0))
	await _unload()


## Captures real playback: one physics step per frame, then the rendered frame. `stride` controls
## how many simulation frames pass between written PNGs, so a long state stays reviewable.
func _capture(label: String, frames: int, stride: int, drive: Variant) -> void:
	_drive = drive
	for index: int in frames:
		await get_tree().physics_frame
		if index % stride != 0:
			continue
		_player._skeleton.force_update_all_bone_transforms()
		if _close:
			await _frame_close_camera()
		else:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		_write("%s_%03d" % [label, index], _short(_player.current_clip()))
	_drive = null
	print("  %s: %s, speed %.2f" % [label, _short(_player.current_clip()), _player.planar_speed()])


func _capture_exit(label: String, limit: int, stride: int, drive: Variant) -> void:
	_drive = drive
	var index: int = 0
	while _player.in_water() and index < limit:
		await get_tree().physics_frame
		if index % stride == 0:
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			_write("%s_%03d" % [label, index], _short(_player.current_clip()))
		index += 1
	_drive = null
	await _frames(20)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_write("%s_landed" % label, _short(_player.current_clip()))


## Side-following close camera, updated every captured frame from the live skeleton.
func _frame_close_camera() -> void:
	if _player == null:
		return
	var skeleton: Skeleton3D = _player._skeleton
	var hips: Vector3 = _bone_world(skeleton, "Hips")
	var neck: Vector3 = _bone_world(skeleton, "Neck")
	var middle: Vector3 = (hips + neck) * 0.5
	var axis: Vector3 = (neck - hips).normalized()
	var side: Vector3 = Vector3.UP.cross(axis).normalized()
	if side.length_squared() < 1e-8:
		side = Vector3.RIGHT
	_camera.current = true
	_camera.look_at_from_position(
		middle + side * 2.9 + Vector3.UP * 0.65, middle + axis * 0.12, Vector3.UP
	)
	await get_tree().process_frame


func _write(name: String, clip: String) -> void:
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		return
	var path: String = "%s/%s_%s_%03d_%s.png" % [OUT_DIR, _char, name, _shot, clip]
	image.save_png(path)
	_shot += 1


func _place(position: Vector3) -> void:
	_drive = null
	_player.velocity = Vector3.ZERO
	_player.global_position = position


func _bone_world(skeleton: Skeleton3D, bone_name: String) -> Vector3:
	var index: int = skeleton.find_bone(bone_name)
	if index < 0:
		return Vector3.ZERO
	return skeleton.global_transform * skeleton.get_bone_global_pose(index).origin


func _short(clip: String) -> String:
	var separator: int = clip.rfind("|")
	return clip if separator < 0 else clip.substr(separator + 1)


func _frames(count: int) -> void:
	for _index: int in count:
		await get_tree().physics_frame


func _unload() -> void:
	_drive = null
	_player = null
	if _world != null and is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
	_world = null
	await _frames(4)


func _physics_process(_delta: float) -> void:
	if _player == null or _drive == null:
		return
	var wish: Vector2 = _drive as Vector2
	var world: Vector3 = Vector3(wish.x, 0.0, wish.y).rotated(Vector3.UP, _player.camera_yaw)
	_player.external_direction = Vector2(world.x, world.z)
