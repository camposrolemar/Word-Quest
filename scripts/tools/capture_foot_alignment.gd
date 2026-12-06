extends Node
## EVIDENCE CAPTURE ONLY. Renders the production avatars' shoes from the real `VillageWorld`.
##
## The production world, the production `Player3D`, its production animation library and the
## authored `Walk` clip are used unchanged. The only test-only node is the inspection camera. The
## player is frozen after it settles so the clip can be seeked to one exact animation phase per
## shot, which is what makes a before/after pair comparable: same world, same phase, same camera.
##
## Six views (front, rear, left, right, front three-quarter, rear three-quarter) x six phases
## (each foot's heel strike / mid-stance / toe-off), for the Boy and the Girl.
##
##   Godot.exe --path C:\Maglambing-Word-Quest --resolution 800x600 \
##       scenes/tools/capture_foot_alignment.tscn -- before
##
## The last argument is the output folder name under `res://build/foot_alignment/`.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SPAWN: Vector3 = Vector3(0.0, 1.0, 17.0)
const VIEWS: Array = ["front", "rear", "left", "right", "front_three_quarter", "rear_three_quarter"]

var _world: VillageWorld = null
var _player: Player3D = null
var _camera: Camera3D = null
var _out_dir: String = ""
var _written: int = 0
## Sole frame of each foot, measured once from the idle standing pose.
var _sole_basis: Dictionary = {}


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var label: String = args[0] if args.size() > 0 else "capture"
	_out_dir = "res://build/foot_alignment/%s" % label
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out_dir))
	_run()


func _run() -> void:
	await get_tree().process_frame
	for character_id: String in ["boy", "girl"]:
		await _capture_character(character_id)
	print("FOOT CAPTURE: wrote %d frame(s) to %s" % [_written, _out_dir])
	get_tree().quit(0 if _written > 0 else 1)


func _capture_character(character_id: String) -> void:
	GameState.set_profile("Review", character_id)
	_world = (load(WORLD_SCENE) as PackedScene).instantiate() as VillageWorld
	add_child(_world)
	await _wait_for_world()
	var hud: CanvasLayer = _world.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		push_error("foot capture: no production Player3D")
		_world.queue_free()
		return
	_world.set_process(false)
	_player.global_position = SPAWN
	_player.rotation.y = PI
	_player.velocity = Vector3.ZERO
	for _frame: int in 90:
		await get_tree().physics_frame
		if _player.is_on_floor():
			break
	# Freeze the production state machine and drive the shipped clip directly, so every shot is the
	# same phase for both characters and for both the before and after runs.
	_player.set_physics_process(false)
	var anim: AnimationPlayer = _player._animation_player
	_measure_idle_sole()
	_camera = Camera3D.new()
	_camera.name = "InspectionCamera"
	_camera.fov = 32.0
	_camera.near = 0.05
	_camera.current = true
	add_child(_camera)
	var clip: String = _player.walk_clip()
	var animation: Animation = anim.get_animation(clip)
	print("")
	print("== %s: clip=%s length=%.3f s ==" % [character_id.to_upper(), clip, animation.length])
	anim.play(clip)
	var moments: Array = _phase_moments(animation)
	for moment: Array in moments:
		var phase: float = float(moment[1])
		anim.seek(animation.length * phase, true)
		_player._skeleton.force_update_all_bone_transforms()
		var tilts: PackedStringArray = PackedStringArray()
		for side: String in ["Left", "Right"]:
			var report: Dictionary = _sole_report(_player._skeleton, side)
			tilts.append("%s %+.1f deg" % [side, float(report["tilt"])])
		print("  phase %.2f %-18s %s" % [phase, str(moment[0]), ", ".join(tilts)])
		DirAccess.make_dir_recursive_absolute(
			ProjectSettings.globalize_path("%s/%s" % [_out_dir, character_id])
		)
		for view: String in VIEWS:
			_place_camera(view)
			await _capture("%s/%s_%s_%s.png" % [character_id, str(moment[0]), view, character_id])
	_player.set_physics_process(true)
	_world.queue_free()
	_world = null
	_player = null
	_camera = null
	await get_tree().process_frame


## The six moments to shoot, found from the clip itself rather than from an assumed phase order.
##
## A foot's stance is the part of the cycle where its ankle is within 4 mm of its own lowest point.
## Heel strike is the first of those samples, mid-stance the middle, toe-off the last. The authored
## gait's phase offset is not assumed: it differs per rig because the upper body comes from the
## run clip, which may start on either foot.
func _phase_moments(animation: Animation) -> Array:
	const SAMPLES: int = 120
	var out: Array = []
	var skeleton: Skeleton3D = _player._skeleton
	for side: String in ["Left", "Right"]:
		var foot: int = skeleton.find_bone(side + "Foot")
		var heights: PackedFloat32Array = PackedFloat32Array()
		var lowest: float = INF
		for sample: int in SAMPLES:
			var at: float = animation.length * float(sample) / float(SAMPLES)
			_player._animation_player.seek(at, true)
			skeleton.force_update_all_bone_transforms()
			var height: float = (
				skeleton.global_transform * skeleton.get_bone_global_pose(foot).origin
			).y
			heights.append(height)
			lowest = minf(lowest, height)
		var stance: Array[int] = []
		for sample: int in SAMPLES:
			if heights[sample] <= lowest + 0.004:
				stance.append(sample)
		if stance.is_empty():
			continue
		var name: String = side.to_lower()
		out.append(["%s_heel_strike" % name, float(stance[0]) / float(SAMPLES)])
		out.append(["%s_midstance" % name, float(stance[stance.size() / 2]) / float(SAMPLES)])
		out.append(["%s_toe_off" % name, float(stance[stance.size() - 1]) / float(SAMPLES)])
	return out


## World-space shoe sole measurement, for labelling the shots. Uses the shoe mesh's own sole
## geometry carried by the foot bone, the same quantity the alignment test asserts on.
func _sole_report(skeleton: Skeleton3D, side: String) -> Dictionary:
	var bone: int = skeleton.find_bone(side + "Foot")
	var toe_bone: int = skeleton.find_bone(side + "Toes")
	if bone < 0:
		return {"tilt": 0.0}
	var foot: Transform3D = skeleton.global_transform * skeleton.get_bone_global_pose(bone)
	var toe: Vector3 = (
		(skeleton.global_transform * skeleton.get_bone_global_pose(toe_bone)).origin
		if toe_bone >= 0 else foot.origin
	)
	var along: Vector3 = toe - foot.origin
	var sole: Basis = _sole_basis.get(side, Basis.IDENTITY)
	var normal: Vector3 = (foot.basis * (sole * Vector3.UP)).normalized()
	if normal.y < 0.0:
		normal = -normal
	var lean: float = signf(normal.dot(along - Vector3.UP * along.y))
	return {"tilt": rad_to_deg(acos(clampf(normal.y, -1.0, 1.0))) * lean}


func _measure_idle_sole() -> void:
	var anim: AnimationPlayer = _player._animation_player
	var idle: String = _player._find_clip(Player3D.IDLE_CLIPS)
	anim.play(idle)
	anim.seek(0.0, true)
	_player._skeleton.force_update_all_bone_transforms()
	for side: String in ["Left", "Right"]:
		var bone: int = _player._skeleton.find_bone(side + "Foot")
		if bone < 0:
			continue
		var basis: Basis = (
			_player._skeleton.global_transform * _player._skeleton.get_bone_global_pose(bone)
		).basis.orthonormalized()
		_sole_basis[side] = basis.inverse()


func _place_camera(view: String) -> void:
	if _player == null or _camera == null:
		return
	var base: Vector3 = _player.global_position
	var offset: Vector3
	match view:
		"front":
			offset = Vector3(0.0, 0.62, -1.85)
		"front_three_quarter":
			offset = Vector3(1.31, 0.62, -1.31)
		"left":
			offset = Vector3(1.85, 0.62, 0.0)
		"right":
			offset = Vector3(-1.85, 0.62, 0.0)
		"rear_three_quarter":
			offset = Vector3(1.31, 0.62, 1.31)
		_:
			offset = Vector3(0.0, 0.62, 1.85)
	_camera.global_position = base + offset
	_camera.look_at(base + Vector3(0.0, 0.22, 0.0), Vector3.UP)


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		push_error("foot capture: no viewport image")
		return
	if image.save_png("%s/%s" % [_out_dir, path]) != OK:
		push_error("foot capture: cannot write %s" % path)
		return
	_written += 1


func _wait_for_world() -> void:
	for _frame: int in 400:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image: Image = get_viewport().get_texture().get_image()
		if image != null and _spread(image) > 24:
			return


func _spread(image: Image) -> int:
	var low: int = 255
	var high: int = 0
	var step_x: int = maxi(1, image.get_width() / 24)
	var step_y: int = maxi(1, image.get_height() / 14)
	for y: int in range(0, image.get_height(), step_y):
		for x: int in range(0, image.get_width(), step_x):
			var colour: Color = image.get_pixel(x, y)
			for channel: float in [colour.r, colour.g, colour.b]:
				var value: int = int(channel * 255.0)
				low = mini(low, value)
				high = maxi(high, value)
	return high - low
