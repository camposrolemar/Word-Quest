extends SceneTree
## Live-game visual QA for SESSION 2 ROAD / Activity 1 LEARN. Not part of the suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Road
## hub -> LEARN path with the production buttons and signals, taps the speaker
## chip and signposts, completes all five words, and captures the rendered
## window at each stop. Also proves LEARN awards no stars and does not complete
## the Road location or unlock the next one.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 \
##       --windowed --script res://scripts/tools/road_learn_live_capture.gd -- \
##       --test-save-dir=user://__test_saves__/road_learn_live/local

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/road_learn_live"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"
const TARGETS: Array[String] = ["we", "can", "help", "said", "and"]

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		ActivityReviewMode.set_test_override(false)
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "road")
	var stars_before: int = int(gs.get("stars")) if gs != null else 0

	var packed: PackedScene = load(VILLAGE_SCENE)
	if packed == null:
		_fail("VillageWorld.tscn does not load")
		_finish()
		return
	_world = packed.instantiate()
	root.add_child(_world)
	await _frames(150)
	await RenderingServer.frame_post_draw

	var player: Node3D = _world.get_node_or_null("Player") as Node3D
	var markers: Array = _world.get("_markers") as Array
	var road_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "road":
			road_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not road_entry.is_empty(), "Road marker is registered in the village")
	if player == null or road_entry.is_empty():
		_finish()
		return
	player.global_position = road_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_road")

	_world.call("_open_active_marker")
	await _frames(40)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Road marker opens the activity overlay")
	await _shot("02_road_hub")

	var learn_hit: Button = _find(_overlay, "Open_step1") as Button
	_check(learn_hit != null, "Road hub has the LEARN card (Open_step1)")
	if learn_hit == null:
		_finish()
		return
	learn_hit.pressed.emit()
	await _frames(60)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "SafeRoadWordTrail")
	_check(screen != null, "LEARN opens SafeRoadWordTrail inside the overlay over the live village")
	if screen == null:
		_finish()
		return
	await _shot("03_learn_initial")
	_check(_find(screen, "Road3DBackdrop") == null, "live mode: no presentation vignette covers the village")
	_check(_find(screen, "RoadJoystick") != null, "virtual joystick is on screen")
	_check(_find(screen, "StartButton") == null, "no intro gate before the signposts")
	var live_player: Node3D = _world.get_node_or_null("Player") as Node3D
	_check(live_player != null and bool(live_player.get("control_enabled"))
		and bool(live_player.get("simulate_physics")), "live player control is enabled")

	# Player-controlled walking: hold W (move_up) and walk north along the
	# sidewalk; the character must translate with feet planted (stroll gait).
	if live_player != null:
		var z0: float = live_player.global_position.z
		Input.action_press("move_up")
		await _frames(55)
		await RenderingServer.frame_post_draw
		await _shot("03b_keyboard_walk_north")
		Input.action_release("move_up")
		await _frames(10)
		_check(live_player.global_position.z < z0 - 0.5,
			"keyboard walk moved the player north (dz=%.2f)" % (live_player.global_position.z - z0))
		await _frames(40)

	# Speaker chip: audio only, counter untouched.
	var speaker: Button = _find(screen, "Speaker_help") as Button
	_check(speaker != null, "speaker chip for 'help' exists")
	if speaker != null:
		speaker.pressed.emit()
		await _frames(6)
		_check(str(screen.get("last_audio_word")) == "help" and bool(screen.get("last_audio_ok")),
			"speaker plays 'help' in the female voice")
		_check(int((screen.get("practiced") as Array).size()) == 0,
			"speaker tap alone practices nothing")
		await RenderingServer.frame_post_draw
		await _shot("04_speaker_only")

	# Practice two words, then the rest.
	for index: int in 2:
		(_find(screen, "Signpost_%s" % TARGETS[index]) as Button).pressed.emit()
		await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("05_practice_partial")
	_check(int((screen.get("practiced") as Array).size()) == 2, "two signpost taps practiced two words")

	for index: int in range(2, TARGETS.size()):
		(_find(screen, "Signpost_%s" % TARGETS[index]) as Button).pressed.emit()
		await _frames(6)
	await _frames(10)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "fifth practiced word completes LEARN")
	await _shot("06_completion")

	if gs != null:
		var stars_after: int = int(gs.get("stars"))
		_check(stars_after == stars_before, "LEARN awards no stars (%d -> %d)" % [stars_before, stars_after])
		_check(not bool(gs.call("is_mission_completed", "road")), "LEARN does not complete Road")
		_check(not bool(gs.call("is_location_unlocked", "church")), "LEARN does not unlock Church")
		_check(bool(gs.call("word_trail_step_completed", "road", "step1")),
			"canonical road/step1 record is saved")

	# BACK TO ROAD returns to the hub inside the same overlay.
	var back: Button = _find(screen, "BackToRoad") as Button
	_check(back != null, "completion panel has BACK TO ROAD")
	if back != null:
		back.pressed.emit()
		await _frames(40)
		await RenderingServer.frame_post_draw
		await _shot("07_back_to_road_hub")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO ROAD returns to the Road hub in the same overlay")
		_check(bool(_overlay.call("is_open")), "overlay (and live village) survived the round trip")
	_finish()


func _find(node: Node, target: String) -> Node:
	if node == null:
		return null
	if str(node.name) == target:
		return node
	for child: Node in node.get_children():
		var found: Node = _find(child, target)
		if found != null:
			return found
	return null


func _frames(count: int) -> void:
	for _i: int in count:
		await process_frame


func _shot(shot_name: String) -> void:
	var image: Image = root.get_texture().get_image()
	if image == null:
		_fail("no viewport image for '%s'" % shot_name)
		return
	image.save_png("%s/%s.png" % [OUT, shot_name])
	print("   shot %s (%dx%d)" % [shot_name, image.get_width(), image.get_height()])


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
	else:
		_fail(message)


func _fail(message: String) -> void:
	_failures += 1
	print("   FAIL %s" % message)


func _finish() -> void:
	ActivityReviewMode.clear_test_override()
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
