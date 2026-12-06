extends Node3D
## READ-ONLY gameplay recording: a learner walks from the bank into Libuacan Cold Spring, wades,
## swims across the middle, turns, and climbs back out. Drives the real production avatar through
## the same `external_direction` path the on-screen pad uses, in the real `VillageWorld`, with the
## shipped follow camera.
##
## Record it with Godot's movie writer:
##   Godot.exe --path <project> --resolution 1280x720 --fixed-fps 30 \
##       --write-movie C:/.../spring_water_walkthrough.avi \
##       res://scenes/preview/spring_water_check/SpringWaterWalkthrough.tscn

const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const WORLD_READY_MAX_FRAMES: int = 900
const WORLD_READY_SPREAD: int = 24
const BANK_START: Vector3 = Vector3(-5.4, 0.30, -118.0)
const SITE_XZ: Vector2 = Vector2(-11.0, -118.0)
## Direction in world XZ, aimed at the pool centre from the bank.
const INWARD: Vector2 = Vector2(-1.0, 0.0)
const OUTWARD: Vector2 = Vector2(1.0, 0.0)

## Timeline in physics frames: [end frame, direction]. The last entry stops the avatar.
const TIMELINE: Array = [
	[150, INWARD],
	[200, Vector2(0.0, -1.0)],
	[250, Vector2(0.0, 1.0)],
	[400, OUTWARD],
]

var _world: VillageWorld = null
var _player: Player3D = null
var _frame: int = 0
var _direction: Vector2 = Vector2.ZERO


func _ready() -> void:
	GameState.reset_progress()
	GameState.set_profile("Ana", "girl")
	_world = (load(VILLAGE_SCENE) as PackedScene).instantiate() as VillageWorld
	if _world == null:
		print("WALKTHROUGH: cannot load the village")
		get_tree().quit(1)
		return
	add_child(_world)
	await _wait_for_world()
	await _frames(12)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		print("WALKTHROUGH: no Player")
		get_tree().quit(1)
		return
	_set_hud_visible(false)
	_player.global_position = BANK_START
	_player.velocity = Vector3.ZERO
	var rig: FollowCamera3D = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if rig != null:
		rig.snap_to_target()
	await _frames(20)
	print("WALKTHROUGH: starting")
	_frame = 0
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	_frame += 1
	_direction = Vector2.ZERO
	for entry: Array in TIMELINE:
		if _frame <= int(entry[0]):
			_direction = entry[1] as Vector2
			break
	var world: Vector3 = Vector3(_direction.x, 0.0, _direction.y)
	if not is_zero_approx(_player.camera_yaw):
		world = world.rotated(Vector3.UP, _player.camera_yaw)
	_player.external_direction = Vector2(world.x, world.z)
	if _frame == int(TIMELINE[TIMELINE.size() - 1][0]) + 45:
		print("WALKTHROUGH: done at (%.2f, %.2f) swimming=%s wading=%s" % [
			_player.global_position.x, _player.global_position.z,
			str(_player.swimming()), str(_player.wading()),
		])
		get_tree().quit(0)


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < WORLD_READY_MAX_FRAMES:
		_set_hud_visible(false)
		await get_tree().process_frame
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _pixel_spread(image) > WORLD_READY_SPREAD:
			print("WALKTHROUGH: world on screen after %d frames." % frames)
			return
	print("WALKTHROUGH: world never rendered")


func _set_hud_visible(shown: bool) -> void:
	if _world == null:
		return
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = shown


func _frames(count: int) -> void:
	for _frame_index: int in count:
		await get_tree().process_frame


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
