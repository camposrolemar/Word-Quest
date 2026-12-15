extends SceneTree
## Live-game visual QA for SESSION 8 SCHOOL / Activity 1 - LEARN. Not part of the suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay ->
## School hub -> LEARN path, taps cards, walks NEXT, plays/stops Replay All,
## finishes to completion, and captures the rendered window at each stop.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/school_learn_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/school_live_capture/local

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/school_learn_live"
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
		# Seed a truthful mid-journey save so the Journey board shows real state.
		# Unlock AFTER seeding: record_attempt reconciles unlocks from completed
		# ids, which would otherwise re-lock the school.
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

	var learn_hit: Button = _find(_overlay, "Open_step1") as Button
	_check(learn_hit != null, "School hub has the LEARN card (Open_step1)")
	if learn_hit == null:
		_finish()
		return
	learn_hit.pressed.emit()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "SchoolWordCards")
	_check(screen != null, "LEARN opens SchoolWordCards inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_learn_item01")
	_log_state(screen, "item 1")

	var i_card: Button = _find(screen, "WordCard_i") as Button
	var said_card: Button = _find(screen, "WordCard_said") as Button
	_check(i_card != null, "I word card exists")
	_check(said_card != null, "said word card exists")
	if i_card != null:
		i_card.pressed.emit()
		await _frames(4)
		print("   I card     -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])
	if said_card != null:
		said_card.pressed.emit()
		await _frames(4)
		print("   said card  -> request='%s' audio_ok=%s" % [screen.get("last_audio_request"), str(screen.get("last_audio_ok"))])
		await RenderingServer.frame_post_draw
		await _shot("04_learn_card_said")

	# Walk NEXT to a midway stop.
	while int(screen.get("item_index")) < 4:
		(_find(screen, "NextButton") as Button).pressed.emit()
		await _frames(3)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("05_learn_item05")
	_log_state(screen, "item 5")

	# Replay All: start, capture mid-sequence, stop by tapping a card.
	screen.set("replay_gap_seconds", 0.35)
	(_find(screen, "ReplayAllButton") as Button).pressed.emit()
	await _frames(50)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("replay_playing")), "Replay All is playing")
	await _shot("06_replay_all_playing")
	(_find(screen, "WordCard_the") as Button).pressed.emit()
	await _frames(6)
	_check(bool(screen.get("replay_playing")) == false, "card tap stops Replay All")
	_check(str(screen.get("last_audio_request")) == "the", "tapped word owns the voice")

	# Walk to the last item and FINISH.
	while int(screen.get("item_index")) < 9:
		(_find(screen, "NextButton") as Button).pressed.emit()
		await _frames(3)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("07_learn_item10")
	_log_state(screen, "item 10")
	(_find(screen, "NextButton") as Button).pressed.emit()
	await _frames(15)
	await RenderingServer.frame_post_draw
	_check(bool(screen.get("completed")), "FINISH reaches the completion card")
	await _shot("08_complete")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "LEARN awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "school")), "LEARN does not complete the School destination")
		_check(not bool(gs.call("is_journey_complete")), "journey not complete after step1 alone")

	var back: Button = _find(screen, "BackToSchoolButton") as Button
	_check(back != null, "completion card has BACK TO SCHOOL")
	if back != null:
		back.pressed.emit()
		await _frames(25)
		await RenderingServer.frame_post_draw
		await _shot("09_back_to_school")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO SCHOOL returns to the School hub")
	_finish()


func _log_state(screen: Node, label: String) -> void:
	var progress: Label = _find(screen, "ProgressLabel") as Label
	var metrics: Dictionary = screen.get("layout_metrics") as Dictionary
	print("   %s | %s | fits=%s content=%s avail=%s | review='%s'" % [
		label,
		progress.text if progress != null else "?",
		str(metrics.get("fits", "?")),
		str(metrics.get("content_height", "?")),
		str(metrics.get("available_height", "?")),
		_font_text(screen, "ReviewWordLabel")])


func _font_text(screen: Node, node_name: String) -> String:
	var n: Node = _find(screen, node_name)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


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
