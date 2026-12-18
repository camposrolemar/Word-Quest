extends Node
## Focused regression test for Session 2 - ROAD / Activity 1 LEARN.
##
## The Safe Road Word Trail is a pure LEARN screen (no intro gate, no quiz):
## five signposts speak their word in the consistent female Zira voice and
## mark it practiced; the round speaker chip only replays audio; the Progress
## Path + Words Practiced counter track 0/5 -> 5/5; completion records the
## canonical road/step1 record. Behind the page must sit the persistent 3D
## presentation: the production VillageWorld in hub_mode with Player3D rigs.

const SCREEN: String = "res://scenes/ui/SafeRoadWordTrail.tscn"
const TRAIL_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const TARGETS: Array = ["we", "can", "help", "said", "and"]
const INSTRUCTIONS: Array = [
	"Look at the word signposts along the village road.",
	"Tap each signpost to hear the word.",
	"Read the word aloud or repeat it after the app.",
	"Practice all five target words: we, can, help, said, and.",
	"Follow the progress path to see how many words you have practiced.",
	"Complete the activity and do your best to learn all five words!",
]
const REMINDER_TEXT: String = (
	"REMEMBER: Stay on the safe walking path with Jelian and her friends while learning new words. "
	+ "Enjoy your word adventure!")
const COMPLETION_MESSAGE: String = "Wonderful! You practiced all five words!"
const SIZES: Array = [
	Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 600), Vector2(960, 540),
	Vector2(854, 480), Vector2(800, 450), Vector2(800, 600), Vector2(600, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_safe_road_word_trail")
	get_tree().current_scene = null
	SafeRoadWordTrail.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content_and_presentation()
	await _check_speaker_only()
	await _check_signposts_and_completion()
	await _check_walking()
	await _check_live_player_mode()
	await _check_legacy_record_preserved()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	SafeRoadWordTrail.suppress_navigation = false
	if not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Safe Road Word Trail teaches five words over the real 3D road.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Safe Road error(s)." % _failures)
	get_tree().quit(1)


func _build(size: Vector2) -> Array:
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	# 14 frames: the presentation camera pitch solve + projected signpost
	# placement settle within the first few; layout assertions need the rest.
	for frame: int in 14:
		await get_tree().process_frame
	return [viewport, screen]


func _release(viewport: SubViewport) -> void:
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "Safe Road is registered in %s" % key)
	if not GameState.unlocked_locations.has("road"):
		GameState.unlocked_locations.append("road")
	var trail: Control = (load(TRAIL_SCREEN) as PackedScene).instantiate() as Control
	trail.set("entry_location", "road")
	add_child(trail)
	await get_tree().process_frame
	var card: Control = trail.find_child("StepCard_step1", true, false) as Control
	var wired: bool = false
	if card != null:
		for child: Node in card.get_children():
			if child is Button:
				for connection: Dictionary in (child as Button).pressed.get_connections():
					var callback: Callable = connection.get("callable", Callable()) as Callable
					if callback.is_valid() and callback.get_method() == "_open_step":
						wired = true
	_check(wired and trail.find_child("OpenSafeRoadWordTrail", true, false) == null,
		"ROAD LEARN card is the single route and the duplicate banner is gone")
	var path: String = str(trail.get_script().get_script_constant_map().get("SAFE_ROAD_SCENE", ""))
	_check(ResourceLoader.exists(path), "Safe Road destination exists")
	trail.queue_free()
	await get_tree().process_frame


func _check_content_and_presentation() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var table: Dictionary = screen.get_script().get_script_constant_map()
	_check(str(table.get("TARGETS", [])) == str(TARGETS), "five target words are exact and ordered")
	_check(str(table.get("DESTINATION_TEXT", "")) == "DESTINATION: ROAD", "destination text is exact")
	_check(str(table.get("TITLE_TEXT", "")) == "The Safe Road Word Trail", "title text is exact")
	var instructions: Array = table.get("INSTRUCTIONS", []) as Array
	_check(instructions.size() == 6, "six instructions exist")
	for index: int in mini(instructions.size(), INSTRUCTIONS.size()):
		_check(str(instructions[index]) == str(INSTRUCTIONS[index]),
			"instruction %d is exact" % (index + 1))
		_check(_text_of(screen, "InstructionStep%d" % (index + 1)) == str(INSTRUCTIONS[index]),
			"instruction %d is shown on screen" % (index + 1))
	_check(str(table.get("REMINDER_TEXT", "")) == REMINDER_TEXT, "reminder is exact")
	_check(str(table.get("COMPLETION_MESSAGE", "")) == COMPLETION_MESSAGE,
		"completion message is exact")
	_check(screen.find_child("StartButton", true, false) == null,
		"no intro gate: signposts are live on entry")
	_check(screen.find_child("ListenButton", true, false) == null
		and screen.find_child("NextButton", true, false) == null
		and screen.find_child("HintButton", true, false) == null
		and _buttons_named(screen, "Choice_").is_empty(),
		"no quiz controls exist on the LEARN screen")
	var toggle: Button = screen.find_child("InstructionsToggle", true, false) as Button
	_check(toggle != null, "instructions toggle exists")
	var steps_box: Control = screen.find_child("InstructionSteps", true, false) as Control
	_check(steps_box != null and steps_box.visible,
		"fallback starts with instructions expanded")
	if toggle != null and steps_box != null:
		toggle.pressed.emit()
		await get_tree().process_frame
		_check(not steps_box.visible, "toggle collapses the step list")
		toggle.pressed.emit()
		await get_tree().process_frame
		_check(steps_box.visible, "toggle re-expands the step list")
	_check(_text_of(screen, "PracticeCount") == "0 / 5", "counter starts at 0 / 5")
	_check(_text_of(screen, "WordsPracticedLabel") == "Words Practiced:", "counter heading is exact")
	_check(not (screen.find_child("CompletionPanel", true, false) as Control).visible,
		"completion panel starts hidden")
	for word: String in TARGETS:
		_check(Session1Audio.has_simulate_word(word),
			"female Zira recording exists for '%s'" % word)
	_check_presentation(screen)
	await _release(viewport)


func _check_presentation(screen: Control) -> void:
	var backdrop: Control = screen.find_child("Road3DBackdrop", true, false) as Control
	_check(backdrop != null, "persistent 3D road presentation exists")
	if backdrop == null:
		return
	var viewport3d: SubViewport = backdrop.find_child("RoadBackdropViewport", true, false) \
		as SubViewport
	_check(viewport3d != null and viewport3d.own_world_3d, "road presentation has its own 3D viewport")
	if viewport3d == null:
		return
	var village: Node3D = viewport3d.get_node_or_null("VillageWorld") as Node3D
	_check(village != null, "production VillageWorld is instanced in the presentation")
	if village == null:
		return
	_check(bool(village.get("hub_mode")), "presentation village is in hub_mode (scenery only)")
	_check(village.get_node_or_null("Road") != null, "production road mesh is present")
	_check(village.get_node_or_null("Player") == null, "no gameplay player inside the presentation")
	var rigs: Array[Player3D] = []
	for avatar_name: String in ["LearnerAvatar", "CompanionBoyAvatar", "CompanionGirlAvatar"]:
		var rig: Player3D = village.get_node_or_null(avatar_name) as Player3D
		_check(rig != null, "presentation rig %s exists" % avatar_name)
		if rig != null:
			rigs.append(rig)
			_check(rig.visible and not rig.control_enabled and not rig.simulate_physics,
				"rig %s idles in presentation mode" % avatar_name)
	_check(rigs.size() == 3, "learner plus two companions stand on the road shoulder")
	var cam: Camera3D = village.find_child("RoadCamera", true, false) as Camera3D
	_check(cam != null and cam.current, "presentation camera is the active road view")
	var dressing: Node3D = village.get_node_or_null("RoadLearnPresentationProps") as Node3D
	_check(dressing != null, "roadside dressing root exists (slab/planting/fence)")
	if dressing != null:
		_check(dressing.get_node_or_null("SidewalkWest0") != null
			and dressing.get_node_or_null("CrossingStripe0") != null,
			"sidewalk slab and zebra crossing are dressed beside the road")
	var learner: Player3D = village.get_node_or_null("LearnerAvatar") as Player3D
	_check(learner != null and learner.get_node_or_null("LearnerArmPose") != null,
		"learner carries the pointing ArmPose toward the signposts")
	# The five 3D word signs stand in ONE receding sequence on the grass
	# verge: same x (parallel to the road), z strictly decreasing we->and,
	# x east of the sidewalk slab (west of -4.60) yet west of the asphalt
	# (west of -3.50) -- off the path AND off the road.
	var prev_z: float = 1e9
	for i: int in TARGETS.size():
		var holder: Node3D = null
		if dressing != null:
			holder = dressing.get_node_or_null("WordSign_%s" % TARGETS[i]) as Node3D
		_check(holder != null, "3D word sign '%s' exists in the verge" % TARGETS[i])
		if holder == null:
			continue
		_check(holder.position.x < -3.88 and holder.position.x > -4.60,
			"sign '%s' post is in the verge strip (off path, off road)" % TARGETS[i])
		_check(holder.position.z < prev_z, "sign '%s' recedes behind the previous" % TARGETS[i])
		prev_z = holder.position.z
		_check(holder.get_node_or_null("Face") != null
			and holder.get_node_or_null("WordLabel") != null,
			"sign '%s' has a coloured face and word label" % TARGETS[i])


func _check_speaker_only() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for word: String in TARGETS:
		var speaker: Button = screen.find_child("Speaker_%s" % word, true, false) as Button
		_check(speaker != null, "speaker chip for '%s' exists" % word)
		if speaker == null:
			continue
		speaker.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_word")) == word,
			"speaker '%s' requests the correct word audio" % word)
		_check(bool(screen.get("last_audio_ok")),
			"speaker '%s' plays a real recording" % word)
		_check(_voice_stream() == Session1Audio.simulate_word_stream(word),
			"speaker '%s' plays its female Zira recording (not Joanna/default TTS)" % word)
		_check((screen.get("practiced") as Array).is_empty(),
			"speaker '%s' marks nothing practiced" % word)
		_check(_text_of(screen, "PracticeCount") == "0 / 5",
			"speaker '%s' leaves the counter at 0 / 5" % word)
	_check(not bool(screen.get("completed")), "speakers alone never complete the activity")
	_check(int(screen.get("home_press_count")) == 0, "speakers never navigate")
	await _release(viewport)


func _check_signposts_and_completion() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var practiced_count: int = 0
	for word: String in TARGETS:
		var sign: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
		_check(sign != null and sign.text == word, "signpost '%s' is visible with its word" % word)
		if sign == null:
			continue
		sign.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_word")) == word,
			"signpost '%s' requests the correct word audio" % word)
		_check(bool(screen.get("last_audio_ok")), "signpost '%s' plays audio" % word)
		_check(_voice_stream() == Session1Audio.simulate_word_stream(word),
			"signpost '%s' plays its female Zira recording" % word)
		practiced_count += 1
		_check((screen.get("practiced") as Array).has(word),
			"signpost '%s' is marked practiced after a tap" % word)
		_check(_text_of(screen, "PracticeCount") == "%d / 5" % practiced_count,
			"counter increments to %d / 5" % practiced_count)
		var marker: Control = screen.find_child("ProgressMarker_%s" % word, true, false) as Control
		_check(marker != null and bool(marker.get_meta("practiced", false)),
			"progress marker for '%s' reflects practice" % word)
		# Duplicate board tap + speaker replay must not inflate the counter.
		var again: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
		if again != null:
			again.pressed.emit()
			await get_tree().process_frame
		var speaker: Button = screen.find_child("Speaker_%s" % word, true, false) as Button
		if speaker != null:
			speaker.pressed.emit()
			await get_tree().process_frame
		_check((screen.get("practiced") as Array).size() == practiced_count,
			"replays cannot award extra practice for '%s'" % word)
		_check(_text_of(screen, "PracticeCount") == "%d / 5" % practiced_count,
			"counter is stable after replays of '%s'" % word)
		if practiced_count < TARGETS.size():
			_check(not bool(screen.get("completed")),
				"activity is not complete before all five words")
	_check((screen.get("practiced") as Array).size() == TARGETS.size(), "all five words are practiced")
	_check(bool(screen.get("completed")), "completion triggers at 5/5")
	var panel: Control = screen.find_child("CompletionPanel", true, false) as Control
	_check(panel != null and panel.visible, "completion panel shows at 5/5")
	_check(_text_of(screen, "CompletionMessage") == COMPLETION_MESSAGE,
		"completion encouragement is exact")
	_check(_text_of(screen, "CompletionPracticed") == "Words Practiced: 5 / 5",
		"completion reports five practiced words")
	_check(_text_of(screen, "PracticeCount") == "5 / 5", "counter reads 5 / 5 at completion")
	var saved: Dictionary = GameState.word_trail.get("road_activity1_learn", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 5
		and int(saved.get("total", 0)) == 5
		and str(saved.get("practiced", [])) == str(TARGETS),
		"Activity 1 saves its additive completion record (5/5, words in order)")
	_check(GameState.word_trail_step_completed("road", "step1"),
		"Activity 1 writes the canonical record the Road hub reads")
	var record: Dictionary = GameState.word_trail_step("road", "step1")
	_check(int(record.get("correct", 0)) == 5 and int(record.get("total", 0)) == 5,
		"canonical record is 5/5 for a fresh learner")
	_check(not (GameState.home_word_corner as Dictionary).has("step1")
		or str((GameState.home_word_corner as Dictionary).get("step1", "")) == "",
		"Session 1 records are untouched")
	screen.call("_finish")
	await get_tree().process_frame
	var record2: Dictionary = GameState.word_trail_step("road", "step1")
	_check(int(record2.get("attempts", 0)) == int(record.get("attempts", 0)),
		"repeated completion stays idempotent (no extra attempt)")
	var back: Button = screen.find_child("BackToRoad", true, false) as Button
	_check(back != null and back.visible, "BACK TO ROAD is shown at completion")
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 1, "BACK TO ROAD is wired")
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null, "HOME button exists")
	if home != null:
		home.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("home_press_count")) >= 2, "HOME is wired")
	await _release(viewport)


func _check_walking() -> void:
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var pres: Node = screen.find_child("Road3DBackdrop", true, false)
	_check(pres != null and pres.has_method("stop_for_word"), "presentation exposes the walker API")
	if pres == null:
		await _release(viewport)
		return
	var learner: Player3D = pres.get("learner_avatar") as Player3D
	_check(learner != null, "walking learner rig exists")
	if learner == null:
		await _release(viewport)
		return
	var z_start: float = learner.position.z
	await get_tree().create_timer(0.8).timeout
	_check(float(pres.call("walk_speed_now")) > 0.8, "group is walking on entry")
	_check(learner.position.z > z_start + 0.4,
		"group actually translates south along the sidewalk (dz=%.2f)" % (learner.position.z - z_start))
	var ap: AnimationPlayer = learner.find_child("PrototypeAnimPlayer", true, false) \
		as AnimationPlayer
	_check(ap != null and ap.current_animation.ends_with("WalkStroll"),
		"stroll clip is playing while walking (clip=%s)" % (ap.current_animation if ap != null else "?"))
	if ap != null:
		var expected_rate: float = clampf(float(pres.call("walk_speed_now")) / 1.2, 0.45, 3.0)
		_check(absf(ap.speed_scale - expected_rate) < 0.2,
			"cadence matched to ground speed (scale=%.2f expected %.2f)" % [ap.speed_scale, expected_rate])
	# Speaker replay must not stop the group.
	var speaker: Button = screen.find_child("Speaker_we", true, false) as Button
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().create_timer(0.5).timeout
		_check(float(pres.call("walk_speed_now")) > 0.8,
			"speaker replay does not stop the group")
	# Board tap: decelerate, stop, point at the sign, hold, resume.
	var board: Button = screen.find_child("Signpost_can", true, false) as Button
	_check(board != null, "can board exists for the stop test")
	if board != null:
		board.pressed.emit()
		await get_tree().create_timer(1.4).timeout
		_check(float(pres.call("walk_speed_now")) < 0.05, "board tap stops the group")
		_check(str(pres.call("walk_state_name")) == "learn", "group is in the learn hold")
		_check(ap != null and ap.current_animation.ends_with("Idle"),
			"stopped rigs settle to idle (clip=%s)" % (ap.current_animation if ap != null else "?"))
		var sp: Vector3 = Vector3(-4.25, 1.5, -21.0)
		var want_yaw: float = atan2(sp.x - learner.position.x, sp.z - learner.position.z)
		var yaw_err: float = absf(wrapf(learner.rotation.y - want_yaw, -PI, PI))
		_check(yaw_err < 0.35, "learner turns toward the tapped sign (err=%.2f rad)" % yaw_err)
		# Bounded wait: after the hold the group may first turn at the route
		# end (0.9 s) before speeding up, so a fixed 2.6 s was a knife-edge.
		# Seconds-based, because the hold and turn are game time, not frames.
		# The assertion below still fails if it never resumes.
		var waited: float = 0.0
		while waited < 10.0 and not (
			str(pres.call("walk_state_name")) == "walk"
				and float(pres.call("walk_speed_now")) > 0.8):
			await get_tree().create_timer(0.05).timeout
			waited += 0.05
		_check(float(pres.call("walk_speed_now")) > 0.8,
			"group resumes walking after the listening hold")
	await _release(viewport)


## Live player-controlled mode: the real VillageWorld + overlay path. The
## learner walks the live Player3D with keyboard/joystick along the clamped
## sidewalk corridor; board taps practice (soft proximity guidance), speaker
## taps stay audio-only, and overlay close restores village control.
func _check_live_player_mode() -> void:
	GameState.reset_progress()
	GameState.set_profile("AWD", "girl")
	GameState.unlock_location("road")
	var packed: PackedScene = load("res://scenes/gameplay/VillageWorld.tscn") as PackedScene
	_check(packed != null, "live: VillageWorld loads")
	if packed == null:
		return
	var village: Node3D = packed.instantiate() as Node3D
	add_child(village)
	for i: int in 30:
		await get_tree().process_frame
	var player: Player3D = village.get_node_or_null("Player") as Player3D
	var overlay: ActivityOverlay3D = village.get_node_or_null("ActivityOverlay") \
		as ActivityOverlay3D
	_check(player != null and overlay != null, "live: player and overlay exist")
	if player == null or overlay == null:
		village.queue_free()
		await get_tree().process_frame
		return
	player.global_position = Vector3(-5.8, 0.0, -14.0)
	player.velocity = Vector3.ZERO
	player.rotation.y = PI
	for i: int in 5:
		await get_tree().process_frame
	_check(bool(overlay.open("road")), "live: overlay opens the Road hub")
	for i: int in 20:
		await get_tree().process_frame
	var hub: Node = overlay.get("_screen") as Node
	var learn_hit: Button = hub.find_child("Open_step1", true, false) as Button if hub != null else null
	_check(learn_hit != null, "live: hub LEARN card exists")
	if learn_hit == null:
		overlay.close()
		village.queue_free()
		await get_tree().process_frame
		return
	learn_hit.pressed.emit()
	for i: int in 30:
		await get_tree().process_frame
	var screen: Control = overlay.get("_screen") as Control
	_check(screen != null and str(screen.name) == "SafeRoadWordTrail",
		"live: LEARN screen hosted over the live village")
	if screen == null:
		overlay.close()
		village.queue_free()
		await get_tree().process_frame
		return
	_check(bool(screen.get("_live_mode")), "live: screen detected live mode")
	_check(screen.get("_presentation") == null, "live: no presentation vignette in live mode")
	var props: Node = village.get_node_or_null("RoadLearnLiveProps")
	_check(props != null and props.get_node_or_null("WordSign_we") != null,
		"live: 3D word signs stand in the live world")
	var and_holder: Node3D = props.get_node_or_null("WordSign_and") as Node3D if props != null else null
	_check(and_holder != null and and_holder.position.z >= -52.0,
		"live: AND sign is within the walkable route (z=%.1f)" % (and_holder.position.z if and_holder != null else 0.0))
	var live_steps: Control = screen.find_child("InstructionSteps", true, false) as Control
	_check(live_steps != null and not live_steps.visible,
		"live: instructions start collapsed for a clear exploring view")
	var live_toggle: Button = screen.find_child("InstructionsToggle", true, false) as Button
	if live_toggle != null and live_steps != null:
		live_toggle.pressed.emit()
		await get_tree().process_frame
		_check(live_steps.visible, "live: toggle expands instructions on demand")
	var spawn_arm: ArmPose = screen.get("_live_arm") as ArmPose
	_check(spawn_arm != null and not spawn_arm.active_pose,
		"live: no raised pointing arm without a tap (proximity never raises it)")
	_check(bool(player.control_enabled) and bool(player.simulate_physics),
		"live: player control enabled by the screen")
	var gate_arm: CollisionShape3D = village.find_child("RoadGateArmWest", true, false) \
		as CollisionShape3D
	var trunk: CollisionShape3D = village.find_child("FallenTreeTrunkCollider", true, false) \
		as CollisionShape3D
	_check(gate_arm != null and gate_arm.disabled,
		"live: invisible gate arms are suppressed during LEARN")
	_check(trunk != null and not trunk.disabled,
		"live: fallen-tree trunk stays solid (Step-4 gate not unlocked)")
	var live_rig: FollowCamera3D = village.get_node_or_null("CameraRig") as FollowCamera3D
	_check(live_rig != null and live_rig.min_pitch_degrees == 16.0
		and live_rig.max_pitch_degrees == 30.0,
		"live: camera pitch boxed to [16,30] deg")
	_check(live_rig != null and live_rig.orbit_yaw >= 0.388 and live_rig.orbit_yaw <= 0.788,
		"live: establishing yaw inside the clamp box (%.3f)" % (live_rig.orbit_yaw if live_rig != null else 0.0))
	var joystick: Control = screen.find_child("RoadJoystick", true, false) as Control
	_check(joystick != null, "live: virtual joystick present")
	# Keyboard walk north along the corridor.
	var z0: float = player.global_position.z
	Input.action_press("move_up")
	await get_tree().create_timer(1.0).timeout
	Input.action_release("move_up")
	for i: int in 5:
		await get_tree().process_frame
	_check(player.global_position.z < z0 - 0.5,
		"live: keyboard walks the player north (dz=%.2f)" % (player.global_position.z - z0))
	_check(player.global_position.x <= -4.90 and player.global_position.x >= -6.0,
		"live: player stayed in the sidewalk corridor (x=%.2f)" % player.global_position.x)
	# Corridor clamp: teleport onto the asphalt, physics must pull back in.
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(-3.0, 0.0, -10.0)
	await get_tree().create_timer(0.4).timeout
	_check(player.global_position.x <= -4.90,
		"live: corridor clamp keeps the player off the road (x=%.2f)" % player.global_position.x)
	# Joystick touch drives direction.
	player.global_position = Vector3(-5.8, 0.0, -14.0)
	player.velocity = Vector3.ZERO
	for i: int in 5:
		await get_tree().process_frame
	if joystick != null:
		var centre: Vector2 = joystick.get_global_rect().get_center()
		var press: InputEventScreenTouch = InputEventScreenTouch.new()
		press.index = 0
		press.pressed = true
		press.position = centre + Vector2(0.0, -35.0)
		screen.get_viewport().push_input(press, true)
		await get_tree().create_timer(0.35).timeout
		var joy_dir: Vector2 = joystick.call("direction") as Vector2
		_check(joy_dir.y < -0.15, "live: joystick touch drives direction (dir=%s)" % str(joy_dir))
		var release: InputEventScreenTouch = InputEventScreenTouch.new()
		release.index = 0
		release.pressed = false
		release.position = centre
		screen.get_viewport().push_input(release, true)
		await get_tree().process_frame
	# Soft proximity: far board tap still practices but tells the learner to
	# walk closer; near board tap practices beside the sign.
	player.global_position = Vector3(-5.8, 0.0, -14.0)
	player.velocity = Vector3.ZERO
	for i: int in 5:
		await get_tree().process_frame
	var and_board: Button = screen.find_child("Signpost_and", true, false) as Button
	if and_board != null:
		and_board.pressed.emit()
		await get_tree().process_frame
		_check(bool(screen.get("last_audio_ok")), "live: far sign tap still plays its word")
		_check(_text_of(screen, "AudioStatus").contains("Walk closer"),
			"live: far tap shows walk-closer guidance")
	var we_board: Button = screen.find_child("Signpost_we", true, false) as Button
	if we_board != null:
		we_board.pressed.emit()
		await get_tree().process_frame
		_check((screen.get("practiced") as Array).has("we"),
			"live: near sign tap practices 'we'")
	# Pointing is a timed post-tap gesture, never proximity-stuck.
	var live_arm: ArmPose = screen.get("_live_arm") as ArmPose
	_check(live_arm != null and live_arm.active_pose,
		"live: board tap raises the pointing arm")
	await get_tree().create_timer(2.6).timeout
	_check(live_arm != null and not live_arm.active_pose,
		"live: pointing arm releases after the hold (no stuck pose)")
	# Camera yaw clamp: a hard right drag must stop at the box edge.
	if live_rig != null:
		live_rig.look_by_pixels(Vector2(500.0, 0.0))
		await get_tree().create_timer(0.4).timeout
		_check(live_rig.orbit_yaw >= 0.378 and live_rig.orbit_yaw <= 0.798,
			"live: yaw clamp holds after a hard drag (yaw=%.3f)" % live_rig.orbit_yaw)
	# Walk THROUGH the previous obstruction: teleport just south of the gate
	# line and walk north past z=-20 (arms suppressed, trunk/root solid but
	# west of the lane).
	player.velocity = Vector3.ZERO
	player.global_position = Vector3(-5.45, 0.0, -18.5)
	for i: int in 5:
		await get_tree().process_frame
	Input.action_press("move_up")
	await get_tree().create_timer(1.6).timeout
	Input.action_release("move_up")
	for i: int in 5:
		await get_tree().process_frame
	_check(player.global_position.z < -19.9,
		"live: player walked past the old gate line (z=%.2f)" % player.global_position.z)
	_check(player.global_position.x >= -5.95 and player.global_position.x <= -5.20,
		"live: player stayed in the corridor while passing (x=%.2f)" % player.global_position.x)
	# Overlay close: village restores control (screen must not re-freeze it),
	# arms re-solidify, and the guard settles the player south of the gate.
	overlay.close()
	for i: int in 8:
		await get_tree().process_frame
	_check(bool(player.control_enabled) and bool(player.simulate_physics),
		"live: village restored control after overlay close")
	_check(gate_arm != null and not gate_arm.disabled,
		"live: gate arms restored solid after exit (Step-4 gate intact)")
	_check(player.global_position.z > -19.0,
		"live: exit guard settled the player south of the gate (z=%.2f)" % player.global_position.z)
	village.queue_free()
	for i: int in 5:
		await get_tree().process_frame


func _check_legacy_record_preserved() -> void:
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	GameState.word_trail = {
		"road": {"steps": {"step1": {
			"completed": true, "correct": 20, "total": 20, "attempts": 3, "missed": [],
		}}},
	}
	var built: Array = await _build(Vector2(1280, 720))
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	for word: String in TARGETS:
		var sign: Button = screen.find_child("Signpost_%s" % word, true, false) as Button
		if sign != null:
			sign.pressed.emit()
			await get_tree().process_frame
	_check(bool(screen.get("completed")), "legacy learner still completes the LEARN screen")
	var record: Dictionary = GameState.word_trail_step("road", "step1")
	_check(int(record.get("correct", 0)) == 20 and int(record.get("total", 0)) == 20,
		"a legacy 20/20 step1 record is never rewritten as 20/5")
	var saved: Dictionary = GameState.word_trail.get("road_activity1_learn", {}) as Dictionary
	_check(bool(saved.get("completed", false)) and int(saved.get("score", 0)) == 5,
		"additive LEARN record still updates for a legacy learner")
	await _release(viewport)
	GameState.reset_progress()
	GameState.set_profile("AWD", "boy")
	await get_tree().process_frame


func _check_layout(size: Vector2) -> void:
	var built: Array = await _build(size)
	var viewport: SubViewport = built[0] as SubViewport
	var screen: Control = built[1] as Control
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	var landscape: bool = size.x > size.y
	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	_check(scroll != null and scroll.vertical_scroll_mode == (
		ScrollContainer.SCROLL_MODE_DISABLED if landscape
		else ScrollContainer.SCROLL_MODE_AUTO),
		"%s: correct scroll mode (landscape never scrolls)" % tag)
	for node_name: String in ["DestinationSign", "InstructionsPanel", "HomeButton",
			"SignpostLayer", "ProgressStrip", "PracticeCounter", "PracticeCount"]:
		var node: Control = screen.find_child(node_name, true, false) as Control
		_check(node != null, "%s: %s exists" % [tag, node_name])
		if landscape and node != null:
			_check(_rect_inside(node.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: %s fits the viewport" % [tag, node_name])
	var home: Button = screen.find_child("HomeButton", true, false) as Button
	_check(home != null and home.size.x >= 44.0 and home.size.y >= 44.0,
		"%s: HOME is tappable" % tag)
	var sign_rects: Array[Rect2] = []
	# Landscape boards keep the >=44px floor; the portrait fallback canvas
	# (540 logical px) uses 34px so receding boards cannot overlap.
	var min_touch: float = 44.0 if landscape else 34.0
	for sign: Button in _buttons_named(screen, "Signpost_"):
		_check(sign.size.x >= min_touch and sign.size.y >= 44.0,
			"%s: signpost '%s' is tappable" % [tag, sign.text])
		if landscape:
			_check(_rect_inside(sign.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: signpost '%s' is on screen" % [tag, sign.text])
		if not sign.name.begins_with("SignpostMount"):
			sign_rects.append(sign.get_global_rect())
	for index: int in sign_rects.size():
		for other: int in range(index + 1, sign_rects.size()):
			_check(sign_rects[index].end.x <= sign_rects[other].position.x + 1.0
				or sign_rects[other].end.x <= sign_rects[index].position.x + 1.0,
				"%s: signposts %d/%d do not overlap" % [tag, index, other])
	for speaker: Button in _buttons_named(screen, "Speaker_"):
		_check(speaker.size.x >= 40.0 and speaker.size.y >= 40.0,
			"%s: speaker '%s' is tappable" % [tag, speaker.name])
		if landscape:
			_check(_rect_inside(speaker.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: speaker '%s' is on screen" % [tag, speaker.name])
	for word: String in TARGETS:
		var marker: Control = screen.find_child("ProgressMarker_%s" % word, true, false) as Control
		_check(marker != null, "%s: progress marker '%s' exists" % [tag, word])
		if landscape and marker != null:
			_check(_rect_inside(marker.get_global_rect(), Rect2(Vector2.ZERO, size)),
				"%s: progress marker '%s' is on screen" % [tag, word])
	# Interaction must not move the projected signboards.
	var we_rect: Rect2 = _rect_of(screen, "Signpost_we")
	var sign_we: Button = screen.find_child("Signpost_we", true, false) as Button
	if sign_we != null:
		sign_we.pressed.emit()
		await get_tree().process_frame
		_check(we_rect != Rect2() and _rect_of(screen, "Signpost_we") == we_rect,
			"%s: practicing a word does not move the signposts" % tag)
		# Stagger: nearer signs sit lower and larger than farther ones.
		var and_rect: Rect2 = _rect_of(screen, "Signpost_and")
		_check(and_rect != Rect2() and we_rect.size.x > and_rect.size.x
			and we_rect.position.y > and_rect.position.y,
			"%s: signs stagger with road perspective (near lower+larger)" % tag)
		_check(_text_of(screen, "PracticeCount") == "1 / 5", "%s: counter moved to 1 / 5" % tag)
	var speaker_can: Button = screen.find_child("Speaker_can", true, false) as Button
	if speaker_can != null:
		speaker_can.pressed.emit()
		await get_tree().process_frame
		_check(_text_of(screen, "PracticeCount") == "1 / 5",
			"%s: speaker replay leaves the counter alone" % tag)
	await _release(viewport)


# ---------- helpers ----------

func _buttons_named(node: Node, prefix: String) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in node.get_children():
		if child is Button and (child as Button).name.begins_with(prefix):
			out.append(child as Button)
		out.append_array(_buttons_named(child, prefix))
	return out


func _voice_stream() -> AudioStream:
	var player: AudioStreamPlayer = AudioManager.get_node_or_null("VoicePlayer") \
		as AudioStreamPlayer
	return player.stream if player != null else null


func _text_of(screen: Control, node_name: String) -> String:
	var label: Label = screen.find_child(node_name, true, false) as Label
	return label.text if label != null else "<missing>"


func _rect_of(screen: Control, node_name: String) -> Rect2:
	var node: Control = screen.find_child(node_name, true, false) as Control
	return node.get_global_rect() if node != null else Rect2()


func _rect_inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)
