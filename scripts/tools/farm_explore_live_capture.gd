extends SceneTree
## TEMPORARY live-game visual QA for FARM / EXPLORE. Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Farm hub ->
## EXPLORE path with the production buttons and signals, plays through representative
## items (one wrong, the rest right) and captures the rendered window at each stop.

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/farm_explore_live"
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
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "farm")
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
	var farm_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "farm":
			farm_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not farm_entry.is_empty(), "Farm marker is registered in the village")
	if player == null or farm_entry.is_empty():
		_finish()
		return
	player.global_position = farm_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_farm")

	_world.call("_open_active_marker")
	await _frames(30)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Farm marker opens the activity overlay")
	await _shot("02_farm_hub")

	# The production EXPLORE card in the Farm hub.
	var explore_hit: Button = _find(_overlay, "Open_step2") as Button
	_check(explore_hit != null, "Farm hub has the EXPLORE card (Open_step2)")
	if explore_hit == null:
		_finish()
		return
	explore_hit.pressed.emit()
	await _frames(30)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "FarmExploreSignboards")
	_check(screen != null, "EXPLORE opens FarmExploreSignboards inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_explore_intro")
	_log_state(screen, "intro")

	# START -> item 1 speaks its target word automatically.
	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_listening")
	_log_state(screen, "item 1 unanswered")
	_check(str(screen.get("last_audio_request")) == "we", "item 1 target spoken on load")

	# Speaker replay.
	var speaker: Button = _find(screen, "SpeakerButton") as Button
	_check(speaker != null, "speaker button exists")
	if speaker != null:
		speaker.pressed.emit()
		await _frames(3)
		_check(int(screen.get("speaker_press_count")) == 1, "speaker replay registered")

	# Wrong tap on item 1 (they): locked boards, selected word read aloud, NEXT shown.
	var wrong_board: Button = _find(screen, "Choice_they") as Button
	_check(wrong_board != null, "item 1 'they' signboard exists")
	if wrong_board != null:
		wrong_board.pressed.emit()
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_wrong_feedback")
	_log_state(screen, "item 1 answered wrong")
	_check(str(screen.get("last_audio_request")) == "they", "selected wrong word read aloud")
	_check(int(screen.get("score")) == 0 and int(screen.get("incorrect")) == 1, "wrong tap scored as incorrect only")

	# Item 2 correct tap (can).
	await _press_next(screen)
	_check(str(screen.get("last_audio_request")) == "can", "item 2 target spoken on load")
	var correct_board: Button = _find(screen, "Choice_can") as Button
	_check(correct_board != null, "item 2 'can' signboard exists")
	if correct_board != null:
		correct_board.pressed.emit()
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("06_item02_correct_feedback")
	_log_state(screen, "item 2 answered correct")

	# Play to a middle state (item 10 answered), capture, then finish the mission.
	while int(screen.get("item_index")) < 9:
		await _answer_current(screen)
		await _press_next(screen)
	await _answer_current(screen)
	await _frames(6)
	await RenderingServer.frame_post_draw
	await _shot("07_item10_answered")
	_log_state(screen, "item 10 answered")

	while not bool(screen.get("completed")):
		if not bool(screen.get("answered")):
			await _answer_current(screen)
		await _press_next(screen)
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("08_completion")
	_log_state(screen, "completion")
	_check(int(screen.get("score")) == 19, "final score 19 (item 1 wrong)")
	_check(int(screen.get("incorrect")) == 1, "final incorrect total 1")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "EXPLORE awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "farm")), "EXPLORE does not complete the Farm location")
		_check(bool(gs.call("word_trail_step_completed", "farm", "step2")), "step2 recorded complete")
		var rec: Dictionary = gs.call("word_trail_step", "farm", "step2") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("total", 0)) == 20, "step2 stored 19 / 20")

	# BACK TO FARM returns to the Farm hub inside the same overlay.
	var back: Button = _find(screen, "BackToFarmButton") as Button
	_check(back != null, "completion card has BACK TO FARM")
	if back != null:
		back.pressed.emit()
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("09_back_to_farm")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO FARM returns to the Farm hub")
	_finish()


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	var board: Button = _find(screen, "Choice_%s" % answer) as Button
	if board != null:
		board.pressed.emit()
	await _frames(3)


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		next_button.pressed.emit()
	await _frames(6)


func _log_state(screen: Node, label: String) -> void:
	var progress: Label = _find(screen, "ProgressLabel") as Label
	var feedback: Label = _find(screen, "FeedbackLabel") as Label
	var words: Array = screen.get("_choice_words") as Array if screen.has_method("_current_item") else []
	print("   %s | progress='%s' | words=%s | feedback='%s' | audio_request='%s'" % [
		label,
		progress.text if progress != null else "?",
		str(words),
		feedback.text if feedback != null else "",
		str(screen.get("last_audio_request")),
	])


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
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL - %d" % _failures))
	quit(0 if _failures == 0 else 1)
