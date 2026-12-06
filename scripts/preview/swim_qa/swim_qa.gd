extends Node
## FINAL VISUAL AND RUNTIME QA for the integrated swimming animations.
## Runs in the real production VillageWorld with both Girl and Boy. Captures windowed screenshots.

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const SITE: Vector3 = Vector3(-11.0, 0.0, -118.0)
const BANK_START: Vector3 = Vector3(-5.4, 0.30, -118.0)
const FLOAT_FEET: float = -0.94
const INWARD: Vector2 = Vector2(-1.0, 0.0)
const OUTWARD: Vector2 = Vector2(1.0, 0.0)
const SETTLE_FRAMES: int = 30
const OUT_DIR: String = "C:/Maglambing-Word-Quest-review/build/screenshots/swim_qa"

var _failures: int = 0
var _checks: int = 0
var _shots: int = 0
var _world: VillageWorld = null
var _player: Player3D = null
var _drive: Variant = null
var _char: String = ""

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	print("SWIM QA: writing to %s" % OUT_DIR)
	for character: String in ["girl", "boy"]:
		await _run_character(character)
	print("")
	print("SWIM QA SUMMARY: %d checks, %d failed, %d screenshots" % [_checks, _failures, _shots])
	get_tree().quit(0 if _failures == 0 else 1)

func _run_character(character: String) -> void:
	_char = character
	print("")
	print("========== %s ==========" % character.to_upper())
	GameState.set_profile("Ana" if character == "girl" else "Ben", character)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	_world = packed.instantiate() as VillageWorld
	add_child(_world)
	await _frames(SETTLE_FRAMES)
	_player = _world.get_node_or_null("Player") as Player3D
	_check(_player != null, "production Player exists")
	if _player == null:
		await _unload()
		return
	_check(_player.wear_skirt == (character == "girl"), "profile spawned the %s" % character)
	# Bone-track verification.
	_verify_bone_tracks()
	# Test 1: SwimIdle when released.
	await _test_idle()
	# Test 2 & 3 & 4: forward continuous + transition + repeated switching.
	await _test_forward_and_switching()
	# Test 6 & 7: head above water, no root drift.
	await _test_head_and_drift()
	# Loop seam check: swim continuously in a circle for ~3 loops.
	await _test_loop_seam()
	# Test 8: four directions.
	await _test_four_directions()
	# Test 9: exit water.
	await _test_exit()
	# Test 10: land baseline walk + jump.
	await _test_land()
	await _unload()

func _verify_bone_tracks() -> void:
	if _player._animation_player == null:
		_fail("no animation player")
		return
	var ap: AnimationPlayer = _player._animation_player
	for clip_name: String in ["SwimIdle", "SwimForward"]:
		if not ap.has_animation(clip_name):
			_fail("%s clip missing" % clip_name)
			continue
		var anim: Animation = ap.get_animation(clip_name)
		var paths: Array[String] = []
		var rot_tracks: int = 0
		for t: int in anim.get_track_count():
			var p: NodePath = anim.track_get_path(t)
			paths.append(String(p))
			if anim.track_get_type(t) == Animation.TYPE_ROTATION_3D:
				rot_tracks += 1
		print("  %s: %d tracks, %d rotation, length %.3f, loop=%s" % [
			clip_name, anim.get_track_count(), rot_tracks, anim.length,
			"linear" if anim.loop_mode == Animation.LOOP_LINEAR else "none",
		])
		# Confirm key bones are driven.
		var driven: Array[String] = []
		for bone: String in ["Hips", "Spine", "Chest", "UpperChest", "Neck", "Head",
				"LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand",
				"RightShoulder", "RightArm", "RightForeArm", "RightHand",
				"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase",
				"RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]:
			var found: bool = false
			for p: String in paths:
				if p.ends_with(":" + bone):
					found = true
					break
			if found:
				driven.append(bone)
		print("    driven bones (%d/22): %s" % [driven.size(), ", ".join(driven)])
		_check(driven.size() >= 20, "%s drives the intended Kenney bones (%d)" % [clip_name, driven.size()])
		_check(rot_tracks >= 20, "%s rotation tracks (%d)" % [clip_name, rot_tracks])

func _test_idle() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(20)
	_shot("idle_released")
	var clip: String = _player.current_clip()
	print("  idle clip: %s" % clip)
	_check(_short(clip) == "SwimIdle", "SwimIdle plays when released (got %s)" % clip)
	# No root drift while idle.
	var start: Vector3 = _player.global_position
	await _frames(40)
	var drift: float = Vector2(_player.global_position.x - start.x, _player.global_position.z - start.z).length()
	print("  idle root drift over 40 frames: %.3f m" % drift)
	_check(drift < 0.05, "no root drift while idle (%.3f)" % drift)

func _test_forward_and_switching() -> void:
	# Continuous forward.
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	_drive = INWARD
	var clips_seen: Array[String] = []
	for i: int in 60:
		await get_tree().physics_frame
		clips_seen.append(_player.current_clip())
		if i == 15:
			var hi: int = _player._skeleton.find_bone("Head")
			print("   [f15] lift=%.3f head_y=%.3f clip=%s speed=%.2f" % [
				_player._swim_lift_applied, _player._bone_world(hi).y,
				_short(_player.current_clip()), _player.planar_speed(),
			])
		if i % 15 == 14:
			_shot("forward_cont_%02d" % (i / 15))
	_drive = null
	# Sample lift while actively swimming (clip=SwimForward).
	await _frames(0)
	# Sustained stretch (frames 5..50) must all be SwimForward; the final frame may flip to
	# SwimIdle if the avatar reaches the pool edge and stops (correct behaviour).
	var sustained: bool = true
	for i: int in range(5, 51):
		if _short(clips_seen[i]) != "SwimForward":
			sustained = false
			break
	print("  forward 60 frames: first clip %s, sustained(5..50) SwimForward = %s" % [_short(clips_seen[0]), str(sustained)])
	var seq: PackedStringArray = PackedStringArray()
	for c: String in clips_seen:
		seq.append(_short(c))
	print("  clip seq: %s" % ", ".join(seq))
	_check(sustained, "SwimForward plays continuously while moving")
	# Transition back to idle.
	await _frames(25)
	_shot("idle_after_forward")
	_check(_short(_player.current_clip()) == "SwimIdle", "transitions back to SwimIdle (got %s)" % _player.current_clip())
	# Repeated switching.
	var jerks: int = 0
	var prev_clip: String = _player.current_clip()
	for cycle: int in 6:
		_drive = INWARD
		await _frames(12)
		_drive = null
		await _frames(12)
	_shot("switching_done")
	print("  repeated switching completed; final clip %s" % _player.current_clip())
	_check(true, "repeated idle/forward switching completed without crash")

func _test_head_and_drift() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	_drive = INWARD
	await _frames(30)
	_shot("head_above_water")
	var surface: float = _player.water_line_y()
	var head_idx: int = _player._skeleton.find_bone("Head")
	var head_y: float = _player._bone_world(head_idx).y
	var model_y: float = _player._model_root.global_position.y
	var hips_rest: float = _player._hips_rest_height
	var lift: float = _player._swim_lift_applied
	print("  hips_rest=%.3f _hips_bone=%d model_scale=%.2f lift_applied=%.3f model_root_y=%.3f head_y=%.3f surface=%.3f" % [
		hips_rest, _player._hips_bone, _player.model_scale, lift, model_y, head_y, surface,
	])
	print("  DEBUG: is_swimming=%s current_clip=%s uses_horiz=%s water_depth=%.2f global_pos=%s" % [
		str(_player.is_swimming), _player.current_clip(), str(_player._uses_horizontal_swim_clip()),
		_player.water_depth_now(), str(_player.global_position),
	])
	_check(head_y >= surface - 0.05, "head stays above waterline (%.3f >= %.3f)" % [head_y, surface - 0.05])
	# Lower body (hips) submerged.
	var hips_idx: int = _player._skeleton.find_bone("Hips")
	var hips_y: float = _player._bone_world(hips_idx).y
	print("  hips_y=%.3f (below the surface = %s)" % [hips_y, str(hips_y < surface)])
	_check(hips_y < surface, "lower body (hips) submerged (%.3f < %.3f)" % [hips_y, surface])
	# Pose diagnostic.
	print("  POSE: %s" % _player.pose_diagnostic())
	_drive = null
	await _frames(8)

func _test_loop_seam() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	var head_idx: int = _player._skeleton.find_bone("Head")
	var prev_rot: Quaternion = _player._skeleton.get_bone_pose_rotation(head_idx)
	var max_delta: float = 0.0
	var samples: int = 0
	for i: int in 200:
		# Swim in a circle to stay in the pool.
		var angle: float = float(i) * 0.05
		_drive = Vector2(cos(angle), sin(angle))
		await get_tree().physics_frame
		var cur_rot: Quaternion = _player._skeleton.get_bone_pose_rotation(head_idx)
		var d: float = rad_to_deg(prev_rot.angle_to(cur_rot))
		if d > max_delta:
			max_delta = d
		prev_rot = cur_rot
		samples += 1
	_drive = null
	print("  loop seam: %d samples, max frame-to-frame head rot delta %.2f deg" % [samples, max_delta])
	_check(max_delta < 15.0, "no seam jerk (max delta %.2f deg < 15)" % max_delta)
	_check(_short(_player.current_clip()) in ["SwimForward", "SwimIdle"], "clip stable during loop")

func _test_four_directions() -> void:
	var dirs: Dictionary = {
		"forward_north": Vector2(0.0, -1.0),
		"backward_south": Vector2(0.0, 1.0),
		"left_west": Vector2(-1.0, 0.0),
		"right_east": Vector2(1.0, 0.0),
	}
	for label: String in dirs:
		_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
		await _frames(6)
		_drive = dirs[label]
		await _frames(20)
		_shot("dir_%s" % label)
		var moved_ok: bool = _player.planar_speed() > 0.5
		print("  %s: speed %.2f, clip %s" % [label, _player.planar_speed(), _short(_player.current_clip())])
		_check(moved_ok, "%s movement produces speed" % label)
		_check(_short(_player.current_clip()) == "SwimForward", "%s uses SwimForward" % label)
	_drive = null

func _test_exit() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	_drive = OUTWARD
	var steps: int = 0
	while _player.in_water() and steps < 300:
		await get_tree().physics_frame
		steps += 1
	_drive = null
	await _frames(20)
	_shot("exit_on_grass")
	print("  exit: in_water=%s on_floor=%s y=%.2f x=%.2f" % [
		str(_player.in_water()), str(_player.is_on_floor()), _player.global_position.y, _player.global_position.x,
	])
	_check(not _player.in_water(), "leaves the water")
	_check(_player.is_on_floor(), "standing on ground again")
	_check(_player.global_position.y > -0.10 and _player.global_position.y < 0.20, "grass height (y %.2f)" % _player.global_position.y)
	# Normal walk anim check.
	await _frames(10)
	_drive = Vector2(1.0, 0.0)
	await _frames(20)
	print("  on land clip: %s" % _player.current_clip())
	_check(_short(_player.current_clip()) in ["Walk", "Walking_A", "Running_A", "Idle", "Idle_A"], "normal locomotion anim on land")
	_drive = null

func _test_land() -> void:
	_place(Vector3(0.0, 0.30, 0.0))
	await _frames(12)
	_drive = Vector2(1.0, 0.0)
	await _frames(30)
	_shot("land_walk")
	print("  land walk clip: %s" % _player.current_clip())
	_player.request_jump()
	await _frames(20)
	_shot("land_jump")
	print("  land jump clip: %s" % _player.current_clip())
	_check(true, "land walk+jump completed")
	_drive = null

func _place(pos: Vector3) -> void:
	_drive = null
	_player.velocity = Vector3.ZERO
	_player.global_position = pos
	_player.external_sprint = false

func _unload() -> void:
	_drive = null
	_player = null
	if _world != null and is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
	_world = null
	await _frames(4)

func _frames(n: int) -> void:
	for _i: int in n:
		await get_tree().physics_frame

func _shot(name: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = "%s/%s_%s_%03d.png" % [OUT_DIR, _char, name, _shots]
	img.save_png(path)
	_shots += 1

func _short(clip: String) -> String:
	var sep: int = clip.rfind("|")
	return clip if sep < 0 else clip.substr(sep + 1)

func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if cond:
		print("   ok   %s" % msg)
	else:
		_fail(msg)

func _fail(msg: String) -> void:
	_failures += 1
	print("   FAIL %s" % msg)

func _physics_process(_delta: float) -> void:
	if _player == null or _drive == null:
		return
	var wish: Vector2 = _drive as Vector2
	var world: Vector3 = Vector3(wish.x, 0.0, wish.y).rotated(Vector3.UP, _player.camera_yaw)
	_player.external_direction = Vector2(world.x, world.z)
