extends SceneTree
## TEMPORARY live-game visual QA for FARM / SIMULATE. Not part of the test suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Farm hub ->
## SIMULATE path with the production buttons and signals, plays representative items of
## both mechanics (one wrong find, the rest right) and captures the rendered window.

const OUT: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/farm_simulate_live"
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

	var simulate_hit: Button = _find(_overlay, "Open_step3") as Button
	_check(simulate_hit != null, "Farm hub has the SIMULATE card (Open_step3)")
	if simulate_hit == null:
		_finish()
		return
	simulate_hit.pressed.emit()
	await _frames(30)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "FarmSimulateMission")
	_check(screen != null, "SIMULATE opens FarmSimulateMission inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_simulate_intro")
	_log_state(screen, "intro")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START SIMULATION button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(10)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_find")
	_log_state(screen, "item 1 find unanswered")
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "item 1 sentence spoken on load")
	_check(_find(screen, "BlankToken") == null, "item 1 has no blank")

	# Wrong tap on item 1 (are instead of they): correct sentence shown/read, locked.
	var wrong_board: Button = _find(screen, "Choice_are") as Button
	_check(wrong_board != null, "item 1 'are' choice exists")
	if wrong_board != null:
		wrong_board.pressed.emit()
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_wrong_feedback")
	_log_state(screen, "item 1 answered wrong")
	_check(str(screen.get("displayed_sentence")) == "They are ready to help.", "correct sentence shown after wrong tap")
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "correct sentence read aloud after wrong tap")
	_check(int(screen.get("score")) == 0 and int(screen.get("incorrect")) == 1, "wrong tap scored as incorrect only")

	# Items 2-3 correct, then item 4 shows its blank.
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("06_item04_fill_blank")
	_log_state(screen, "item 4 fill unanswered")
	_check(int(screen.get("item_index")) == 3, "reached item 4")
	_check(_find(screen, "BlankToken") != null, "item 4 shows its blank")
	_check(str(screen.get("last_audio_request")) == "We ___ help.", "item 4 prompt spoken on load")

	# Correct fill on item 4 (can): blank replaced, completed sentence shown/read.
	var can_board: Button = _find(screen, "Choice_can") as Button
	_check(can_board != null, "item 4 'can' choice exists")
	if can_board != null:
		can_board.pressed.emit()
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("07_item04_correct_feedback")
	_log_state(screen, "item 4 answered correct")
	_check(str(screen.get("displayed_sentence")) == "We can help.", "can inserted into the sentence")
	_check(str(screen.get("last_audio_request")) == "We can help.", "completed sentence read aloud")

	# Middle state: answer through item 10 (fill_blank are).
	await _press_next(screen)
	while int(screen.get("item_index")) < 9:
		await _answer_current(screen)
		await _press_next(screen)
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08_item10_answered")
	_log_state(screen, "item 10 answered")
	_check(str(screen.get("displayed_sentence")) == "They are busy on the farm.", "item 10 completed sentence")

	# Later state: answer through item 18 (find can).
	await _press_next(screen)
	while int(screen.get("item_index")) < 17:
		await _answer_current(screen)
		await _press_next(screen)
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("09_item18_answered")
	_log_state(screen, "item 18 answered")

	# Finish items 19-20 and open the completion card.
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _answer_current(screen)
	await _frames(6)
	await _press_next(screen)
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("10_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "mission completed after item 20")
	_check(int(screen.get("score")) == 19, "final score 19 (item 1 wrong)")
	_check(int(screen.get("incorrect")) == 1, "final incorrect total 1")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "SIMULATE awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "farm")), "SIMULATE does not complete the Farm location")
		_check(bool(gs.call("word_trail_step_completed", "farm", "step3")), "step3 recorded complete")
		var rec: Dictionary = gs.call("word_trail_step", "farm", "step3") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("total", 0)) == 20, "step3 stored 19 / 20")

	var back: Button = _find(screen, "BackToFarmButton") as Button
	_check(back != null, "completion card has BACK TO FARM")
	if back != null:
		back.pressed.emit()
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("11_back_to_farm")
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null, "BACK TO FARM returns to the Farm hub")
	_finish()


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	var board: Button = _find(screen, "Choice_%s" % answer.strip_edges().to_lower()) as Button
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
	var prompt: Label = _find(screen, "BoardPrompt") as Label
	var feedback: Label = _find(screen, "FeedbackLabel") as Label
	print("   %s | progress='%s' | prompt='%s' | displayed='%s' | feedback='%s' | audio_request='%s'" % [
		label,
		progress.text if progress != null else "?",
		prompt.text if prompt != null else "",
		str(screen.get("displayed_sentence")),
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
