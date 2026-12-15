extends Node
## TEST-ONLY. Water entry, wading, swimming and exit at Libuacan Cold Spring.
##
## WHAT THIS PROVES, on the real production `VillageWorld` and the real Kenney avatars (the same
## `character_key` the Girl and the Boy both use):
##   * walking in from the bank puts the feet on the basin bed, below the water sheet -- the avatar
##     never stands on top of the water;
##   * the water gets steadily deeper and the avatar wades before it ever floats;
##   * in the deep middle the avatar floats at the waterline with clear water under the feet, and
##     its feet never rise above the sheet;
##   * forward, backward and both sideways swim directions all move the avatar, at swim speed;
##   * a jump does nothing in deep water, and sprint never reaches run speed or the run cycle;
##   * swimming back to the bank restores the walk and puts the avatar back on the grass with no
##     teleport and no stuck state;
##   * ordinary village walking and jumping still work away from the water.
##
##   * with no swim command the dedicated `SwimIdle` float plays, and the very frame the command
##     is released the state leaves the `SwimForward` crawl instead of coasting through it;
##   * climbing out leaves both water clips behind and the arms hang normally again.
##
## WHAT THIS DOES NOT PROVE
##   How the animation looks. The arm chain and the float posture are judged visually by
##   `scripts/preview/swim_qa/swim_pose_check.gd`, with close-ups and consecutive-frame captures.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest \
##       res://scenes/ui/test_3d_cold_spring_water_harness.tscn

const WORLD_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
## The site, restated so this test fails if the spring moves out from under it.
const SITE: Vector3 = Vector3(-11.0, 0.0, -118.0)
## Where the learner comes from: the paved walk east of the pool, clear of the marker post.
const BANK_START: Vector3 = Vector3(-5.4, 0.30, -118.0)
## Feet height the avatar rides at while floating: the float line the player holds itself at.
const FLOAT_FEET: float = -0.94
## Straight west, through the rim-stone gap on the pool's eastern side.
const INWARD: Vector2 = Vector2(-1.0, 0.0)
const OUTWARD: Vector2 = Vector2(1.0, 0.0)
const WATER_SURFACE: float = 0.06
const SWIM_DEPTH: float = 1.0
## Restated from `Player3D` so this test fails if the water speeds drift out from under it. The
## frame budgets below are sized for WALK 2.0 / SWIM 1.1 / WADE 1.3.
const SWIM_SPEED: float = 1.1
const WALK_SPEED: float = 2.0
const SETTLE_FRAMES: int = 30

var _failures: int = 0
var _checks: int = 0
var _save: TestSaveGuard = null
var _world: VillageWorld = null
var _player: Player3D = null
## Direction the avatar is being driven in, in world XZ, or null to stand still.
var _drive: Variant = null
var _jump_requests: int = 0


func _ready() -> void:
	_save = TestSaveGuard.new("test_3d_cold_spring_water")
	set_physics_process(true)
	for character: String in ["girl", "boy"]:
		await _run_character(character)
		await _unload()
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	if _failures == 0:
		print("COLD SPRING WATER RESULT: PASS (%d checks)" % _checks)
		get_tree().quit(0)
	else:
		print("COLD SPRING WATER RESULT: FAIL (%d checks, %d failed)" % [_checks, _failures])
		get_tree().quit(1)


func _run_character(character: String) -> void:
	print("")
	print("=== %s ===" % character.to_upper())
	GameState.set_profile("Ana", character)
	var packed: PackedScene = load(WORLD_SCENE) as PackedScene
	if packed == null:
		_fail("cannot load %s" % WORLD_SCENE)
		return
	_world = packed.instantiate() as VillageWorld
	if _world == null:
		_fail("world did not instantiate as VillageWorld")
		return
	add_child(_world)
	await _frames(SETTLE_FRAMES)
	_player = _world.get_node_or_null("Player") as Player3D
	if _player == null:
		_fail("no production Player in the world")
		return
	_check(_player.wear_skirt == (character == "girl"), "the production profile path spawned the %s" % character)
	_check(_world.get_node_or_null("ColdSpring/WaterVolume") is WaterVolume3D,
		"the world builds a WaterVolume3D")
	await _run_walk_in()
	await _run_swim()
	await _run_water_states()
	await _run_deep_water_inputs()
	await _run_exit()
	await _run_land_baseline()


## Puts the avatar on the bank and walks straight in, sampling every physics frame.
func _run_walk_in() -> void:
	_place(BANK_START)
	# Budgeted for WALK 2.0 / WADE 1.3: 1.30 m of dry bank then 2.00 m of shelf before the
	# floor reaches the swim line. The drive stops as soon as swimming starts, so 200 frames
	# (3.3 s, up to 5.3 m at walk speed) is the safety cap, not the expected length.
	var samples: Array[Dictionary] = await _drive_and_sample(INWARD, 200, true)
	_check(not samples.is_empty(), "walk-in produced samples")
	_check(_player.in_water(), "the avatar is in the water after walking in")
	var shallow: Dictionary = {}
	var deep: Dictionary = {}
	var above_sheet: int = 0
	for sample: Dictionary in samples:
		if bool(sample["wading"]) and shallow.is_empty():
			shallow = sample
		if bool(sample["swimming"]) and deep.is_empty():
			deep = sample
		if bool(sample["in_water"]) and float(sample["feet"]) >= float(sample["surface"]) - 0.005:
			above_sheet += 1
	_check(not shallow.is_empty(), "it wades before it swims")
	if not shallow.is_empty():
		print("  wading starts at %.2f m from the centre: depth %.2f m, feet y %.3f" % [
			float(shallow["distance"]), float(shallow["depth"]), float(shallow["feet"]),
		])
		_check(float(shallow["depth"]) < SWIM_DEPTH, "the wading depth is under the swim line")
		_check(bool(shallow["on_floor"]), "the avatar is standing on the bed while wading")
		_check(float(shallow["feet"]) < float(shallow["surface"]) - 0.02,
			"the feet are under the water sheet, not on top of it")
	_check(not deep.is_empty(), "it starts to swim in the deeper water")
	if not deep.is_empty():
		print("  swimming starts at %.2f m from the centre: depth %.2f m, feet y %.3f" % [
			float(deep["distance"]), float(deep["depth"]), float(deep["feet"]),
		])
		_check(float(deep["depth"]) >= SWIM_DEPTH - 0.02, "swimming begins at the swim depth")
		_check(float(deep["feet"]) <= float(deep["surface"]) - 0.5,
			"the waterline is above the waist while swimming")
	_check(above_sheet == 0, "the avatar never stands on top of the water surface")


## Swims in each of the four directions from the middle, and samples what that looks like.
func _run_swim() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(20)
	_check(_player.swimming(), "the middle of the spring is swimming, not walking")
	var mid_feet: float = _player.global_position.y
	var mid_depth: float = _player.water_depth_now()
	var bed: float = SITE.y - WaterVolume3D.BED_DEPTH
	print("  middle: %.2f m of water, feet y %.2f, surface %.2f, bed %.2f" % [
		mid_depth, mid_feet, WATER_SURFACE, bed,
	])
	_check(mid_depth > SWIM_DEPTH + 0.3, "the middle of the spring is deep water")
	_check(absf(mid_feet - FLOAT_FEET) < 0.15, "the avatar floats at the waterline (feet %.2f)" % mid_feet)
	_check(not _player.is_on_floor(), "floating, not standing on the bed")
	_check(mid_feet > bed + 0.20, "clear water under the feet (%.2f m above the bed)" % (mid_feet - bed))
	var directions: Dictionary = {
		"forward (north)": Vector2(0.0, -1.0),
		"backward (south)": Vector2(0.0, 1.0),
		"left (west)": Vector2(-1.0, 0.0),
		"right (east)": Vector2(1.0, 0.0),
	}
	for label: String in directions:
		_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
		# Behind-camera stance: this water probe drives world directions through
		# external_direction, so keep it out of the front-camera pad-mirror zone.
		_player.rotation.y = PI
		await _frames(8)
		var from: Vector3 = _player.global_position
		# 60 frames at SWIM_SPEED 1.1 covers well past the half-metre the check wants.
		var samples: Array[Dictionary] = await _drive_and_sample(directions[label], 60, false)
		var moved: Vector3 = _player.global_position - from
		var planar: float = Vector2(moved.x, moved.z).length()
		var peak: float = 0.0
		for sample: Dictionary in samples:
			peak = maxf(peak, float(sample["speed"]))
		print("  swim %-16s moved %.2f m, peak %.2f m/s, clip %s" % [
			label, planar, peak, _player.current_clip(),
		])
		_check(planar > 0.5, "swimming %s moves the avatar" % label)
		_check(peak <= SWIM_SPEED + 0.35, "swimming %s stays at swim speed" % label)
		_check(not _player.swimming() or _yaw_matches(moved, directions[label]),
			"swimming %s faces the direction of travel" % label)


## The water animation is driven by the command, not by leftover velocity: releasing the pad
## leaves the crawl on the very next physics frame, and grabbing it again restarts the stroke.
func _run_water_states() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(12)
	_check(_short(_player.current_clip()) == "SwimIdle",
		"no command in deep water plays the floating idle (got %s)" % _player.current_clip())
	_check(not _player.swim_input_active(), "no swim command is held while floating")
	_drive = INWARD
	await get_tree().physics_frame
	_check(_short(_player.current_clip()) == "SwimForward",
		"a swim command starts the stroke immediately (got %s)" % _player.current_clip())
	await _frames(20)
	_drive = null
	await get_tree().physics_frame
	_check(not _player.swim_input_active(), "released swim command is cleared")
	_check(_short(_player.current_clip()) == "SwimIdle",
		"releasing the command leaves the crawl at once (got %s)" % _player.current_clip())
	# The body may still be coasting while drag catches up; the crawl must not run during it.
	await _frames(20)
	_check(_short(_player.current_clip()) == "SwimIdle",
		"the float holds while the learner stays still (got %s)" % _player.current_clip())


## Jump and RUN while floating: neither may behave like the ground versions.
func _run_deep_water_inputs() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	var jumps_before: int = _player.jump_count()
	var rise: float = 0.0
	_player.external_sprint = true
	var clip_seen: String = ""
	for _frame: int in 20:
		_drive = INWARD
		if _frame == 2:
			_player.request_jump()
		await get_tree().physics_frame
		rise = maxf(rise, _player.velocity.y)
		clip_seen = _player.current_clip()
	_drive = null
	_player.external_sprint = false
	_check(_player.jump_count() == jumps_before, "a jump request in deep water is ignored")
	_check(rise <= 2.5, "no ground jump while swimming (peak upward speed %.2f m/s)" % rise)
	_check(clip_seen != "" and not _is_run_clip(clip_seen),
		"RUN does not select the run cycle in water (clip %s)" % clip_seen)
	_check(_player.planar_speed() <= SWIM_SPEED + 0.35,
		"RUN does not reach run speed in water (%.2f m/s)" % _player.planar_speed())


## Swims back out and climbs onto the grass.
func _run_exit() -> void:
	_place(Vector3(SITE.x, FLOAT_FEET, SITE.z))
	await _frames(8)
	# Budgeted for SWIM 1.1 / WADE 1.3: the 4.30 m basin plus the bank is about 3.6 s of
	# swimming and wading; 400 frames also leaves the proven-clear grass east of the spring.
	var samples: Array[Dictionary] = await _drive_and_sample(OUTWARD, 400, false)
	var worst_step: float = 0.0
	var previous: float = float(samples[0]["feet"]) if not samples.is_empty() else 0.0
	for sample: Dictionary in samples:
		worst_step = maxf(worst_step, absf(float(sample["feet"]) - previous))
		previous = float(sample["feet"])
	_check(not _player.in_water(), "the avatar leaves the water at the bank")
	_check(_player.is_on_floor(), "and is standing on the ground again")
	_check(_player.global_position.y > -0.10 and _player.global_position.y < 0.20,
		"back at grass height (y %.2f)" % _player.global_position.y)
	_check(_player.global_position.x > SITE.x + 3.6,
		"back out past the bank (x %.2f)" % _player.global_position.x)
	_check(worst_step < 0.30, "no teleport out of the water (largest single-frame step %.2f m)" % worst_step)
	await _frames(20)
	_check(not _short(_player.current_clip()) in ["SwimForward", "SwimIdle"],
		"no water pose remains after the exit (clip %s)" % _player.current_clip())
	print("  exit: y %.2f at x %.2f, largest step %.2f m" % [
		_player.global_position.y, _player.global_position.x, worst_step,
	])


## The same world, away from the spring: ordinary walking and a real jump.
func _run_land_baseline() -> void:
	_place(Vector3(0.0, 0.30, 0.0))
	await _frames(12)
	var from: Vector3 = _player.global_position
	# 90 frames at WALK 2.0 is ~2.9 m after the ramp, over the 1.5 m the check wants.
	await _drive_and_sample(Vector2(1.0, 0.0), 90, false)
	var moved: float = Vector2(
		_player.global_position.x - from.x, _player.global_position.z - from.z
	).length()
	_check(not _player.in_water(), "the road is not water")
	_check(moved > 1.5, "ordinary walking still works (%.2f m in 90 frames)" % moved)
	var jumps_before: int = _player.jump_count()
	var base_y: float = _player.global_position.y
	_player.request_jump()
	var peak: float = base_y
	for _frame: int in 40:
		await get_tree().physics_frame
		peak = maxf(peak, _player.global_position.y)
	_check(_player.jump_count() == jumps_before + 1, "a jump on land still fires")
	_check(peak > base_y + 0.45, "and still leaves the ground (%.2f m)" % (peak - base_y))


## --- driving ---------------------------------------------------------------

## Teleports the avatar with its feet at `position.y`. The position is the avatar's own origin, so
## no extra offset: an explicit feet height is what makes the settle frames predictable.
func _place(position: Vector3) -> void:
	_drive = null
	_player.velocity = Vector3.ZERO
	_player.global_position = position
	_player.external_sprint = false


func _drive_and_sample(
	direction: Vector2, frames: int, stop_when_swimming: bool
) -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	_drive = direction
	for _frame: int in frames:
		await get_tree().physics_frame
		if _player == null:
			break
		var distance: float = Vector2(
			_player.global_position.x - SITE.x, _player.global_position.z - SITE.z
		).length()
		samples.append({
			"feet": _player.global_position.y,
			"surface": _player.water_line_y() if _player.in_water() else WATER_SURFACE,
			"depth": _player.water_depth_now(),
			"wading": _player.wading(),
			"swimming": _player.swimming(),
			"in_water": _player.in_water(),
			"on_floor": _player.is_on_floor(),
			"distance": distance,
			"speed": _player.planar_speed(),
		})
		if stop_when_swimming and _player.swimming():
			break
	_drive = null
	return samples


## The avatar is driven with `external_direction`, which the player rotates by the camera's orbit
## yaw. Rotating the desired world direction back by that yaw is what keeps the probe aimed where
## this test means it to.
func _physics_process(_delta: float) -> void:
	if _player == null or _drive == null:
		return
	var wish: Vector2 = _drive as Vector2
	var world: Vector3 = Vector3(wish.x, 0.0, wish.y).rotated(Vector3.UP, _player.camera_yaw)
	_player.external_direction = Vector2(world.x, world.z)


func _yaw_matches(moved: Vector3, direction: Vector2) -> bool:
	var planar: Vector2 = Vector2(moved.x, moved.z)
	if planar.length() < 0.01:
		return false
	var wanted: float = atan2(direction.x, direction.y)
	var actual: float = atan2(planar.x, planar.y)
	return absf(angle_difference(wanted, actual)) < 0.6


func _short(clip: String) -> String:
	var separator: int = clip.rfind("|")
	return clip if separator < 0 else clip.substr(separator + 1)


func _is_run_clip(clip: String) -> bool:
	return _short(clip) in ["Running_A", "Run", "Running_B", "Jog_Fwd"]


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().physics_frame


func _unload() -> void:
	_drive = null
	_player = null
	if _world != null and is_instance_valid(_world):
		remove_child(_world)
		_world.queue_free()
	_world = null
	await _frames(4)


## --- reporting -------------------------------------------------------------

func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)
