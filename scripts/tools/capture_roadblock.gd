extends Node
## Screenshot capture for the Road roadblock in VillageWorld.
##
## Drives the real world and records five shots per character: the fallen tree from the
## player's approach, a close-up on bark and cut ends, a side view of the trunk lying on
## the road, the Church yard (proving it stays clear), and the road after Step 4.
##
## MUST run windowed: under `--headless` the dummy display driver returns an empty
## viewport texture, so every PNG would be blank. Each image is therefore checked for
## non-uniform pixels before it is accepted, and the tool exits non-zero on any blank.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" \
##       --resolution 1280x720 scenes/tools/capture_roadblock_harness.tscn
##
## The shots go to `ReviewPaths.world_screens()/roadblock_boy` and
## `.../roadblock_girl`, outside `res://` so Godot never imports them as textures.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const CHARACTERS: Array[String] = ["boy", "girl"]

var _world: Node3D = null
var _player: Player3D = null
var _rig: FollowCamera3D = null
var _out_dir: String = ReviewPaths.world_screens() + "/roadblock"
var _written: int = 0
var _blank: int = 0
# The capture drives the real GameState, so a disposable save keeps the captures off
# the player's real profile.
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("capture_roadblock")
	var packed: PackedScene = load(WORLD_SCENE)
	if packed == null:
		push_error("capture_roadblock: cannot load '%s'." % WORLD_SCENE)
		_finish(1)
		return
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_world = packed.instantiate() as Node3D
	add_child(_world)
	_run()


func _run() -> void:
	await _wait_for_world()
	_player = _world.get_node_or_null("Player") as Player3D
	_rig = _world.get_node_or_null("CameraRig") as FollowCamera3D
	if _player == null or _rig == null:
		push_error("capture_roadblock: no Player/CameraRig.")
		_finish(1)
		return
	for settle: int in 30:
		await _frames(1)
	for character: String in CHARACTERS:
		var out_dir: String = "%s_%s" % [_out_dir, character]
		DirAccess.make_dir_recursive_absolute(out_dir)
		print("capture_roadblock: capturing '%s' into %s" % [character, out_dir])
		# Fresh, incomplete Road so the pile is up in the shots.
		GameState.reset_progress()
		GameState.set_profile("Road Block Capture", character)
		# 01: full view of the fallen logs from the player's approach, on the road.
		await _capture_into(out_dir, "01_road_approach", Vector3(-3.5, 1.0, -16.5))
		# 02: close-up on the horizontal logs and their cut ends, rig brought in closer.
		await _capture_closeup(out_dir, "02_road_closeup", Vector3(-3.5, 1.0, -17.5))
		# 03: side view showing the trunk lying horizontally across the road.
		await _capture_side(out_dir, "03_road_side", Vector3(-3.5, 1.0, -16.5))
		# 04: the Church yard and marker must be completely clear of logs.
		await _capture_into(out_dir, "04_church_clear", _world.call("marker_anchor", "church"))
		# 05: after Home + Road step4 complete, the tree is gone and the road is passable.
		GameState.record_attempt("home", 20, 20)
		GameState.record_word_trail_step("road", "step4", 1, 1, [])
		await _drive_north(out_dir, "05_road_passable", 480)
	print("capture_roadblock: %d written, %d blank/invalid." % [_written, _blank])
	_finish(0 if _blank == 0 else 1)


## Places the avatar, snaps the real follow rig, freezes it, and writes the shot.
func _capture_into(out_dir: String, name: String, player_pos: Vector3) -> void:
	_player.global_position = player_pos
	_rig.call("snap_to_target")
	_rig.follow_paused = true
	await _settle_and_write(out_dir, name)


func _capture_closeup(out_dir: String, name: String, player_pos: Vector3) -> void:
	_player.global_position = player_pos
	_rig.offset = Vector3(0.0, 3.4, 3.8)
	_rig.call("snap_to_target")
	_rig.follow_paused = true
	await _settle_and_write(out_dir, name)
	_rig.offset = Vector3(0.0, 4.6, 6.6)


## Freezes the rig on the pile's side, looking along the road at the logs lying on it.
func _capture_side(out_dir: String, name: String, player_pos: Vector3) -> void:
	_player.global_position = player_pos
	_rig.follow_paused = true
	_rig.global_position = Vector3(-16.5, 1.5, -21.0)
	_rig.look_at(Vector3(0.0, 1.0, -20.0), Vector3.UP)
	await _settle_and_write(out_dir, name)


## Presses move_up for the given frame count while the world renders, then writes
## where the avatar actually stops.
func _drive_north(out_dir: String, name: String, frames: int) -> void:
	_player.global_position = Vector3(-3.5, 1.0, -16.5)
	await _frames(10)
	Input.action_press("move_up")
	for _frame: int in frames:
		await _frames(1)
	Input.action_release("move_up")
	await _frames(10)
	_rig.call("snap_to_target")
	_rig.follow_paused = true
	await _settle_and_write(out_dir, name)


func _settle_and_write(out_dir: String, shot_name: String) -> void:
	for settle: int in 6:
		await _frames(1)
	await RenderingServer.frame_post_draw
	var image: Image = get_tree().root.get_texture().get_image()
	if image == null:
		push_error("capture_roadblock: no viewport image for '%s'." % shot_name)
		_blank += 1
		return
	var path: String = "%s/%s.png" % [out_dir, shot_name]
	if image.save_png(path) != OK:
		push_error("capture_roadblock: could not write '%s'." % path)
		_blank += 1
		return
	var spread: int = _pixel_spread(image)
	if spread < 8:
		push_error("capture_roadblock: '%s' looks blank (channel spread %d)." % [shot_name, spread])
		_blank += 1
		return
	print("capture_roadblock: wrote %s  (%dx%d, channel spread %d)"
		% [path, image.get_width(), image.get_height(), spread])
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


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _wait_for_world() -> void:
	var frames: int = 0
	while frames < 900:
		await _frames(1)
		frames += 1
		await RenderingServer.frame_post_draw
		var image: Image = get_tree().root.get_texture().get_image()
		if image != null and _pixel_spread(image) > 8:
			return
	push_warning("capture_roadblock: no world frame after %d frames; shooting anyway." % frames)


func _finish(code: int) -> void:
	if _save != null and not _save.finish():
		get_tree().quit(1)
		return
	get_tree().quit(code)
