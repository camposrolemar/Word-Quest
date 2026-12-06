extends Node3D
## TEST-ONLY. Verifies that the production avatars' shoes are aligned with the ground.
##
## The check is geometric, not a bone pose: the shoe mesh is skinned with the rig's own bind pose
## and the sole plane's angle to the world ground is measured in every phase of the authored clips,
## for both the Boy and the Girl. That is the quantity a learner sees, and it is the same in every
## camera view because it is measured in world space.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 4000 \
##     scenes/ui/test_foot_alignment_harness.tscn

const PLAYER_SCRIPT: Script = preload("res://scripts/gameplay/player/player_3d.gd")
const MEASURE: GDScript = preload("res://scripts/tests/foot_alignment_measure.gd")
const SAMPLES: int = 120
## A planted stance has to be flat. The measured idle reference itself reads ~2.5 deg because the
## shoe's rounded bottom makes the averaged sole normal slightly off vertical, so the bound is
## generous enough to be about the gait rather than about that bias.
const STANCE_TILT_MAX: float = 6.0
## Heel strike: the toes are up, but only a little. Every degree past this reads as walking on the
## heels, and the old solve measured 35-45 deg here.
const HEEL_STRIKE_MIN: float = 2.0
const HEEL_STRIKE_MAX: float = 14.0
## Toe-off: the heel is up and the toe is the last contact. The old solve could not produce this at
## all -- every phase measured toes-up.
const TOE_OFF_MIN: float = 6.0
const TOE_OFF_MAX: float = 26.0
## Contact band: the sole must be at the ground, not through it and not hovering. The measurement
## carries the shoe's own geometry, so a few millimetres is the model's flat sole, not the gait.
const PLANT_LOW_MIN: float = -0.015
const PLANT_LOW_MAX: float = 0.020
## Swing clearance: the shoe has to leave the ground.
const SWING_LIFT_MIN: float = 0.04

var _failures: int = 0
var _checks: int = 0


func _ready() -> void:
	await get_tree().process_frame
	print("== shoe alignment verification: rendered sole vs the ground ==")
	for entry: Dictionary in [
		{"id": "boy", "label": "BOY", "skin": "kenney_school_boy_v2", "hair": "", "skirt": false},
		{"id": "girl", "label": "GIRL", "skin": "kenney_school_girl_v2", "hair": "girl_long", "skirt": true},
	]:
		await _run_character(entry)
	_report()


func _run_character(entry: Dictionary) -> void:
	var label: String = str(entry["label"])
	print("")
	print("---- %s ----" % label)
	var player: CharacterBody3D = PLAYER_SCRIPT.new() as CharacterBody3D
	VillageWorld.configure_avatar(player, str(entry["id"]))
	player.control_enabled = false
	player.simulate_physics = false
	player.analyze_gait = true
	add_child(player)
	await get_tree().process_frame
	var skeleton: Skeleton3D = player._skeleton
	_check(skeleton != null, "%s: the production rig loads" % label)
	if skeleton == null:
		player.queue_free()
		return
	var idle_clip: String = player._find_clip(Player3D.IDLE_CLIPS)
	player._animation_player.play(idle_clip, 0.0)
	player._animation_player.seek(0.0, true)
	skeleton.force_update_all_bone_transforms()

	# One carrier per side, found once, used for every clip: which bone carries a shoe is a property
	# of the rig, and letting each clip pick its own was how a heel-roll control ended up standing in
	# for the foot on the slower gait.
	var walk_clip: String = player.walk_clip()
	var prepared: Dictionary = MEASURE.prepare(player, walk_clip, idle_clip)
	var shoes: Array = prepared["shoes"] if bool(prepared["ok"]) else []
	for clip: String in [walk_clip, player.stroll_clip()]:
		if clip == "":
			continue
		_check(bool(prepared["ok"]),
			"%s/%s: the shoe geometry is measurable (%s)" % [
				label, clip, str(prepared.get("reason", "ok")),
			])
		if not bool(prepared["ok"]):
			continue
		for shoe: Dictionary in shoes:
			_check(
				skeleton.get_bone_name(int(shoe["bone"])).ends_with("Foot"),
				"%s/%s: the %s shoe is carried by %s, not an IK control" % [
					label, clip, str(shoe["side"]), skeleton.get_bone_name(int(shoe["bone"])),
				],
			)
		var data: Dictionary = MEASURE.phases(player, clip, shoes, SAMPLES)
		print("   %s: clip=%s length=%.3f s" % [
			label, clip, player._animation_player.get_animation(clip).length,
		])
		for side_index: int in 2:
			_verify_side(label, clip, side_index, data)

	# Leave the avatar in its idle pose for any later test in the process.
	player._animation_player.play(idle_clip, 0.0)
	player._animation_player.seek(0.0, true)
	player.queue_free()
	await get_tree().process_frame


func _verify_side(label: String, clip: String, side_index: int, data: Dictionary) -> void:
	var side: String = "left" if side_index == 0 else "right"
	var tilt: Array = data["tilt"][side_index]
	var low: Array = data["low"][side_index]
	var ankle: Array = data["ankle"][side_index]
	var planted: Array[int] = MEASURE.stance(ankle)
	_check(planted.size() >= SAMPLES / 8,
		"%s/%s: the %s foot has a real stance (%d of %d samples)" % [
			label, clip, side, planted.size(), SAMPLES,
		])
	if planted.is_empty():
		return
	# The middle half of the stance is the flat part: after the heel has settled and before the
	# heel starts to lift.
	var first: int = planted[planted.size() / 4]
	var last: int = planted[planted.size() * 3 / 4]
	var worst_stance: float = 0.0
	var planted_low_min: float = INF
	var planted_low_max: float = -INF
	for index: int in range(first, last + 1):
		worst_stance = maxf(worst_stance, absf(float(tilt[index])))
		planted_low_min = minf(planted_low_min, float(low[index]))
		planted_low_max = maxf(planted_low_max, float(low[index]))
	_check(worst_stance <= STANCE_TILT_MAX,
		"%s/%s: the %s shoe is flat through mid-stance (worst %.1f deg, cap %.0f)" % [
			label, clip, side, worst_stance, STANCE_TILT_MAX,
		])
	_check(planted_low_min >= PLANT_LOW_MIN and planted_low_max <= PLANT_LOW_MAX,
		"%s/%s: the %s sole touches the ground without sinking (%.3f..%.3f m)" % [
			label, clip, side, planted_low_min, planted_low_max,
		])
	# Heel strike is the most toes-up moment of the contact window and toe-off the most toes-down,
	# both selected from the shoe's own contact. The stance band above is deliberately tight (4 mm),
	# so it ends before the heel lifts; the contact window is what includes the roll onto the toe.
	var heel: float = -INF
	var toe_off: float = INF
	var contact_low: float = 0.0
	for index: int in SAMPLES:
		if float(low[index]) > PLANT_LOW_MAX:
			continue
		contact_low = maxf(contact_low, float(low[index]))
		heel = maxf(heel, float(tilt[index]))
		toe_off = minf(toe_off, float(tilt[index]))
	_check(heel >= HEEL_STRIKE_MIN and heel <= HEEL_STRIKE_MAX,
		"%s/%s: the %s heel strikes with the toes only slightly up (%+.1f deg)" % [
			label, clip, side, heel,
		])
	_check(toe_off <= -TOE_OFF_MIN and toe_off >= -TOE_OFF_MAX,
		"%s/%s: the %s heel lifts at toe-off with the toe last (%+.1f deg)" % [
			label, clip, side, toe_off,
		])
	var swing_low: float = INF
	var swing_high: float = -INF
	for index: int in SAMPLES:
		if planted.has(index):
			continue
		swing_low = minf(swing_low, float(low[index]))
		swing_high = maxf(swing_high, float(low[index]))
	if swing_high != -INF:
		_check(swing_high - swing_low >= SWING_LIFT_MIN or swing_low > PLANT_LOW_MAX,
			"%s/%s: the %s shoe clears the ground in swing (%.3f..%.3f m)" % [
				label, clip, side, swing_low, swing_high,
			])
	print("   %s %s: stance tilt %+.1f..%+.1f deg, sole %.3f..%.3f m, heel %+.1f, toe-off %+.1f" % [
		clip, side,
		float(tilt[first]), float(tilt[last]),
		planted_low_min, planted_low_max, heel, toe_off,
	])


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if condition:
		print("   ok   %s" % label)
		return
	_failures += 1
	print("   FAIL %s" % label)


func _report() -> void:
	print("")
	print("%d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - both avatars' shoes are flat when planted, roll through heel strike and toe-off, and stay out of the ground.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d shoe alignment check(s) failed." % _failures)
	get_tree().quit(1)
