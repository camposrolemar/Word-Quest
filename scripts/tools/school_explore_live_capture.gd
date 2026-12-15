extends SceneTree
## Live-game visual QA for SESSION 8 SCHOOL / Activity 2 - EXPLORE. Not part of the suite.
##
## Launches the production VillageWorld, walks marker -> hub -> EXPLORE, plays
## questions (wrong + correct), missed-word practice, and completion, capturing
## the rendered window at each stop.
##
##   & "C:\dev\Godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/school_explore_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/school_explore_live_capture/local

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/school_explore_live"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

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
		for location_id: String in ["home", "road", "church", "sari_sari_store", "farm", "gymnasium"]:
			gs.call("record_attempt", location_id, 18, 20)
		gs.call("unlock_location", "school")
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
	var school_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "school":
			school_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not school_entry.is_empty(), "School marker is registered in the village")
	if player == null or school_entry.is_empty():
		_finish()
		return
	player.global_position = school_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_school")

	_world.call("_open_active_marker")
	await _frames(20)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "School marker opens the activity overlay")
	await _shot("02_school_hub")

	var explore_hit: Button = _find(_overlay, "Open_step2") as Button
	_check(explore_hit != null, "School hub has the EXPLORE card (Open_step2)")
	if explore_hit == null:
		_finish()
		return
	explore_hit.pressed.emit()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "SchoolWordExplore")
	_check(screen != null, "EXPLORE opens SchoolWordExplore inside the overlay")
	if screen == null:
		_finish()
		return
	# Tool-only hold length: long enough that the correct-hold shot/check at
	# 6 frames lands inside the hold even on a slow capture machine (the old
	# 0.35 s expired under load and produced a false FAIL + a Q2 frame).
	screen.set("correct_hold_seconds", 1.5)
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("03_explore_item01")
	_log_state(screen, "item 1")
	print("   autoplay -> request='%s' ok=%s count=%s" % [
		str(screen.get("last_audio_request")), str(screen.get("last_audio_ok")), str(screen.get("auto_speak_count"))])

	# Wrong tap on question 1: stays, feedback, locked card.
	var answer_slot: int = int((screen.call("current_question") as Dictionary).get("answer_index", 0))
	var wrong_slot: int = (answer_slot + 1) % 3
	(_find(screen, "ChoiceCard_%s" % ["A", "B", "C"][wrong_slot]) as Button).pressed.emit()
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("04_explore_wrong")
	_check(int(screen.get("item_index")) == 0, "wrong tap keeps the question")
	_check(int(screen.get("score")) == 0, "wrong first tap scores nothing")

	# Speaker replay, then correct tap + hold shot.
	(_find(screen, "SpeakerButton") as Button).pressed.emit()
	await _frames(4)
	_check(str(screen.get("last_audio_request")) == "I", "replay speaks the target")
	(_find(screen, "ChoiceCard_%s" % ["A", "B", "C"][answer_slot]) as Button).pressed.emit()
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("05_explore_correct_hold")
	_check(str(screen.get("feedback_kind")) == "correct", "correct hold feedback state")
	await _wait_hold_clear(screen)

	# Walk the main pass; miss question 13 (index 12) as well so practice has 2.
	var guard: int = 0
	while not bool(screen.get("completed")) and str(screen.get("phase")) == "main" and guard < 40:
		guard += 1
		var index: int = int(screen.get("item_index"))
		if index in [1, 2, 3, 4, 5, 6, 19]:
			await _frames(8)
			await RenderingServer.frame_post_draw
			await _shot("10_q%02d_initial" % (index + 1))
		await _answer_current(screen, index == 12)
	_check(str(screen.get("phase")) == "practice", "missed-word practice begins (2 words)")
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("06_practice_first")
	_log_state(screen, "practice")

	# Finish practice: item 1 correct; item 2 miss-then-correct.
	await _answer_current(screen, false)
	await _answer_current(screen, true)
	await _frames(12)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "practice completion reaches the celebration")
	await _shot("07_complete")
	print("   score=%s missed=%s practice_first=%s" % [
		str(screen.get("score")), str(screen.get("missed")), str(screen.get("practice_first_try"))])

	if gs != null:
		_check(int(gs.get("stars")) == stars_before, "EXPLORE awards no stars")
		_check(not bool(gs.call("is_mission_completed", "school")), "EXPLORE does not complete School")
		_check(not bool(gs.call("is_journey_complete")), "journey not complete after step2")
		var rec: Dictionary = gs.call("word_trail_step", "school", "step2") as Dictionary
		_check(int(rec.get("correct", 0)) == 18 and int(rec.get("total", 0)) == 20,
			"step2 recorded 18/20 first-attempt (got %s/20)" % str(rec.get("correct", -1)))

	var back: Button = _find(screen, "BackToSchoolButton") as Button
	_check(back != null, "completion card has BACK TO SCHOOL")
	if back != null:
		back.pressed.emit()
		await _frames(25)
		await RenderingServer.frame_post_draw
		await _shot("08_back_to_school")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO SCHOOL returns to the School hub")
	_finish()


func _answer_current(screen: Node, miss_first: bool) -> void:
	var answer_slot: int = int((screen.call("current_question") as Dictionary).get("answer_index", 0))
	if miss_first:
		(_find(screen, "ChoiceCard_%s" % ["A", "B", "C"][(answer_slot + 1) % 3]) as Button).pressed.emit()
		await _frames(4)
	(_find(screen, "ChoiceCard_%s" % ["A", "B", "C"][answer_slot]) as Button).pressed.emit()
	await _wait_hold_clear(screen)


func _wait_hold_clear(screen: Node) -> void:
	var guard: int = 0
	while bool(screen.get("_correct_hold_pending")) and guard < 4000:
		guard += 1
		await _frames(2)


func _log_state(screen: Node, label: String) -> void:
	var progress: Label = _find(screen, "ProgressLabel") as Label
	var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
	print("   %s | %s | fits=%s content=%s avail=%s | target='%s'" % [
		label,
		progress.text if progress != null else "?",
		str(metrics.get("fits", "?")),
		str(metrics.get("content_height", "?")),
		str(metrics.get("available_height", "?")),
		str(screen.call("current_target_word"))])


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
