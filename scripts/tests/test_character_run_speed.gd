extends Node3D
## TEST-ONLY. Focused verification of RUN_SPEED = 10.0 m/s and the run-specific cadence cap.
##
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 2400 \
##     scenes/ui/test_character_run_speed_harness.tscn
##
## Drives the real production Player3D through the real physics path for both avatars. Checks the
## speed itself, the unchanged walk/jog/wade/swim gears, a smooth acceleration ramp, diagonal
## clamping, the original shipped Root|Run clip's capped cadence at 10.0 m/s, the measured foot
## slide that cap necessarily introduces, the hand-over back down, and that jumping is unaffected.
##
## The shipped clip is 0.6667 s long and measures 2.5061 m/s as its own ground speed, so the exact
## cadence lock would play it at 3.99x: a 0.167 s cycle and about 12 steps/s. That reads as frantic
## on this deliberately posed run. RUN_CADENCE_MAX caps it at 3.25x: a 0.205 s cycle and about
## 9.75 steps/s. The clip's poses, arm synchronization and vertical movement are untouched. The
## planted ankle then slides by 10.0 - 2.5061 * 3.25 = 1.855 m/s, which is asserted here so the
## compromise is visible rather than mistaken for a planted foot.

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const PHYSICS_FPS: int = 30
const SETTLE_FRAMES: int = 24
const RAMP_FRAMES: int = 45
const SPEED_TOLERANCE: float = 0.20
const CADENCE_TOLERANCE: float = 0.02
const CONTACT_TOLERANCE: float = 0.20
## The shipped Root|Run asset's measured shape. The test asserts these rather than assuming that
## "the original clip" still means the same thing after an asset change.
const EXPECTED_CLIP_LENGTH: float = 0.6667
const EXPECTED_AUTHORED_SPEED: float = 2.5061
const EXPECTED_STRIDE: float = 0.7242
const EXPECTED_PLANT: float = 0.3229
const EXPECTED_LIFT: float = 0.2087
## The cap is the deliberate compromise. The slide it leaves must stay under this fraction of the
## ground speed; a larger cap would be a different gait, not a retime.
const SLIDE_LIMIT: float = 0.20
## The original run's hips stay flat across the cycle. This is the most vertical bob the test
## tolerates before calling it a bounce.
const BOUNCE_LIMIT: float = 0.01

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	Engine.physics_ticks_per_second = PHYSICS_FPS
	Engine.max_fps = PHYSICS_FPS
	await get_tree().process_frame
	print("== run speed verification: RUN %.1f m/s, original clip, %.2fx cap ==" % [
		Player3D.RUN_SPEED, Player3D.RUN_CADENCE_MAX,
	])

	# The other gears must not have moved with RUN.
	_check(is_equal_approx(Player3D.RUN_SPEED, 10.0), "RUN_SPEED is 10.0 m/s")
	_check(is_equal_approx(Player3D.WALK_SPEED, 2.0), "WALK_SPEED stays 2.0 m/s")
	_check(is_equal_approx(Player3D.JOG_SPEED, 3.5), "JOG_SPEED stays 3.5 m/s")
	_check(is_equal_approx(Player3D.WADE_SPEED, 1.3), "WADE_SPEED stays 1.3 m/s")
	_check(is_equal_approx(Player3D.SWIM_SPEED, 1.1), "SWIM_SPEED stays 1.1 m/s")
	_check(is_equal_approx(Player3D.JOG_TO_SPRINT_SPEED, 6.75),
		"the jog/sprint hand-over derives to 6.75 m/s")
	_check(is_equal_approx(Player3D.RUN_CADENCE_MAX, 3.25),
		"the run cadence cap is 3.25x")
	_check(Player3D.RUN_CADENCE_MAX < Player3D.CADENCE_MAX,
		"the run cap sits inside the outer cadence band")

	for entry: Dictionary in [
		{"id": "boy", "label": "BOY", "hair": "", "skirt": false},
		{"id": "girl", "label": "GIRL", "hair": "girl_long", "skirt": true},
	]:
		await _run_character(entry)
	_report()


func _run_character(entry: Dictionary) -> void:
	var label: String = str(entry["label"])
	print("")
	print("---- %s ----" % label)
	var holder: Node3D = Node3D.new()
	holder.name = "Holder_%s" % label
	add_child(holder)
	_build_floor(holder)
	var player: CharacterBody3D = PLAYER_SCRIPT.new() as CharacterBody3D
	_check(player != null, "%s: production Player3D instantiates" % label)
	if player == null:
		return
	VillageWorld.configure_avatar(player, str(entry["id"]))
	player.control_enabled = false
	player.simulate_physics = true
	player.analyze_gait = true
	player.position = Vector3(0.0, 1.2, 0.0)
	_add_capsule(player)
	holder.add_child(player)
	await _physics_frames(SETTLE_FRAMES)
	_check(player.is_on_floor(), "%s: stands on the floor" % label)

	# --- the original clip, untouched -------------------------------------------
	var clip: String = player.run_clip()
	_check(clip != "", "%s: a run clip resolves (%s)" % [label, clip])
	var authored: float = player.authored_speed(clip)
	_check(absf(authored - EXPECTED_AUTHORED_SPEED) <= 0.10,
		"%s: the shipped run clip measures %.4f m/s (expected %.4f)" % [
			label, authored, EXPECTED_AUTHORED_SPEED,
		])
	var profile: Dictionary = player.authored_profile(clip)
	_check(int(profile.get("bones", 0)) == 2,
		"%s: both foot bones were measured (left/right mapping intact)" % label)
	_check(absf(float(profile.get("stride", 0.0)) - EXPECTED_STRIDE) <= 0.02,
		"%s: the clip's original ankle stride is %.3f m" % [
			label, float(profile.get("stride", 0.0)),
		])
	_check(absf(float(profile.get("plant", 0.0)) - EXPECTED_PLANT) <= 0.02,
		"%s: the clip keeps its %.1f%% contact fraction" % [
			label, float(profile.get("plant", 0.0)) * 100.0,
		])
	_check(absf(float(profile.get("lift", 0.0)) - EXPECTED_LIFT) <= 0.02,
		"%s: the clip keeps its %.3f m ankle lift" % [
			label, float(profile.get("lift", 0.0)),
		])
	var wanted: float = Player3D.RUN_SPEED / maxf(authored, 0.001)
	_check(absf(wanted - 3.99) <= 0.05,
		"%s: the exact cadence lock would be %.2fx" % [label, wanted])
	_check(Player3D.RUN_CADENCE_MAX < wanted,
		"%s: the %.2fx cap is below the exact %.2fx lock" % [
			label, Player3D.RUN_CADENCE_MAX, wanted,
		])
	var bob: float = _hips_vertical_range(player, clip)
	_check(bob >= 0.0 and bob <= BOUNCE_LIMIT,
		"%s: the run's hips stay flat across the cycle (%.3f m bob)" % [label, bob])

	# --- baseline walk -----------------------------------------------------------
	player.external_direction = Vector2(0.0, -1.0)
	await _physics_frames(RAMP_FRAMES)
	var walk_speed: float = player.planar_speed()
	_check(absf(walk_speed - Player3D.WALK_SPEED) <= SPEED_TOLERANCE,
		"%s: walking stays at %.2f m/s (got %.2f)" % [label, Player3D.WALK_SPEED, walk_speed])
	_check(absf(player.speed_scale() - 1.0) <= 0.10,
		"%s: the authored walk plays at 1x (got %.2fx)" % [label, player.speed_scale()])

	# --- acceleration ramp -------------------------------------------------------
	player.external_sprint = true
	await get_tree().physics_frame
	var first_frame: float = player.planar_speed()
	_check(first_frame > 0.0 and first_frame < Player3D.RUN_SPEED * 0.5,
		"%s: acceleration is a ramp, not a snap (%.2f m/s after one frame)" % [label, first_frame])
	await _physics_frames(RAMP_FRAMES)
	var run_speed: float = player.planar_speed()
	_check(absf(run_speed - Player3D.RUN_SPEED) <= SPEED_TOLERANCE,
		"%s: sprint settles at %.2f m/s (got %.2f)" % [label, Player3D.RUN_SPEED, run_speed])
	_check(player.current_clip() == clip,
		"%s: sprint holds the run clip (%s)" % [label, player.current_clip()])

	# --- the capped cadence and its measured slide -------------------------------
	var rate: float = player.speed_scale()
	_check(absf(rate - Player3D.RUN_CADENCE_MAX) <= CADENCE_TOLERANCE,
		"%s: the run plays at the %.2fx cap (got %.3fx)" % [
			label, Player3D.RUN_CADENCE_MAX, rate,
		])
	var cycle: float = player.cycle_seconds()
	var exact_cycle: float = EXPECTED_CLIP_LENGTH / wanted
	var capped_cycle: float = EXPECTED_CLIP_LENGTH / Player3D.RUN_CADENCE_MAX
	_check(absf(cycle - capped_cycle) <= 0.005,
		"%s: the capped cycle is %.3f s (exact lock would be %.3f s)" % [
			label, cycle, exact_cycle,
		])
	_check(cycle > exact_cycle + 0.02,
		"%s: the cap visibly stretches the cycle (%.3f s vs %.3f s)" % [
			label, cycle, exact_cycle,
		])
	var contact: float = authored * rate
	var slide: float = run_speed - contact
	var expected_slide: float = Player3D.RUN_SPEED - authored * Player3D.RUN_CADENCE_MAX
	_check(slide > 0.0,
		"%s: the cap leaves the planted ankle sliding forwards (%.3f m/s)" % [label, slide])
	_check(absf(slide - expected_slide) <= CONTACT_TOLERANCE,
		"%s: measured slide %.3f m/s matches the cap's %.3f m/s" % [
			label, slide, expected_slide,
		])
	_check(slide / Player3D.RUN_SPEED <= SLIDE_LIMIT,
		"%s: the slide stays under %.0f%% of ground speed (%.1f%%)" % [
			label, SLIDE_LIMIT * 100.0, slide / Player3D.RUN_SPEED * 100.0,
		])
	var stance: float = EXPECTED_PLANT * cycle
	print("   %s: cadence %.2f steps/s, stance %.3f s, foot glide %.3f m per step" % [
		label, 2.0 / cycle, stance, slide * stance,
	])

	# --- diagonal speed is clamped ------------------------------------------------
	player.external_direction = Vector2(1.0, -1.0).normalized()
	await _physics_frames(RAMP_FRAMES)
	_check(player.planar_speed() <= Player3D.RUN_SPEED + SPEED_TOLERANCE,
		"%s: diagonal sprint never exceeds %.1f m/s (got %.2f)" % [
			label, Player3D.RUN_SPEED, player.planar_speed()])

	# --- jump while sprinting -----------------------------------------------------
	# _try_jump is gated on control_enabled, which the harness keeps off for deterministic input.
	player.external_direction = Vector2(0.0, -1.0)
	player.control_enabled = true
	player.jump_enabled = true
	player.external_jump = true
	await get_tree().physics_frame
	_check(player.velocity.y > 0.0,
		"%s: jump still fires while sprinting (vy %.2f)" % [label, player.velocity.y])
	player.external_jump = false
	player.control_enabled = false
	await _physics_frames(60)

	# --- release returns to the walk gear ----------------------------------------
	player.external_sprint = false
	await _physics_frames(RAMP_FRAMES)
	_check(absf(player.planar_speed() - Player3D.WALK_SPEED) <= SPEED_TOLERANCE,
		"%s: releasing RUN returns to %.2f m/s (got %.2f)" % [
			label, Player3D.WALK_SPEED, player.planar_speed(),
		])

	holder.queue_free()
	await get_tree().process_frame


## The vertical travel of the hips bone across one loop of `clip`, in metres. The original run is
## flat (well under a centimetre); a larger number would be the bounce this task must not add.
func _hips_vertical_range(player: CharacterBody3D, clip: String) -> float:
	var skeleton: Skeleton3D = player.get("_skeleton") as Skeleton3D
	var anim_player: AnimationPlayer = player.get("_animation_player") as AnimationPlayer
	if skeleton == null or anim_player == null:
		return -1.0
	var hips: int = skeleton.find_bone("Hips")
	if hips < 0:
		return -1.0
	var animation: Animation = anim_player.get_animation(clip)
	if animation == null or animation.length <= 0.01:
		return -1.0
	var low: float = INF
	var high: float = -INF
	for sample: int in 48:
		anim_player.seek(animation.length * float(sample) / 48.0, true)
		var y: float = _bone_world(skeleton, hips).y
		low = minf(low, y)
		high = maxf(high, y)
	# Seeking left the player on the sampled pose; restart the clip so the next frame continues.
	anim_player.play(clip)
	return high - low


func _posed_global(skeleton: Skeleton3D, bone: int) -> Transform3D:
	var chain: Array[int] = []
	var current: int = bone
	while current >= 0:
		chain.append(current)
		current = skeleton.get_bone_parent(current)
	var result: Transform3D = Transform3D.IDENTITY
	for index: int in range(chain.size() - 1, -1, -1):
		result = result * skeleton.get_bone_pose(chain[index])
	return result


func _bone_world(skeleton: Skeleton3D, bone: int) -> Vector3:
	return skeleton.global_transform * _posed_global(skeleton, bone).origin


func _physics_frames(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _build_floor(parent: Node3D) -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Floor"
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(400.0, 1.0, 400.0)
	collision.shape = box
	collision.position = Vector3(0.0, -0.5, 0.0)
	body.add_child(collision)
	parent.add_child(body)


func _add_capsule(player: CharacterBody3D) -> void:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.7
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	shape.shape = capsule
	player.add_child(shape)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % message)
		return
	_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _report() -> void:
	print("")
	if _failures == 0:
		print("== run speed: %d check(s), 0 failure(s) ==" % _checks)
		get_tree().quit(0)
		return
	print("== run speed: %d check(s), %d failure(s) ==" % [_checks, _failures])
	get_tree().quit(1)
