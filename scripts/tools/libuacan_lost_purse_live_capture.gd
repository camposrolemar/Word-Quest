extends SceneTree
## Live-game visual QA for SESSION 7 LIBUACAN / Activity 3 - SIMULATE. Not part of the suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Libuacan
## hub -> SIMULATE path with the production buttons and signals, plays representative
## items (retry on item 1, blank completion, a comprehension question, the sequence
## timeline, the final challenge) and captures the rendered window at each stop.
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/libuacan_lost_purse_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/libuacan_lost_purse_live/local `
##       --capture-tag=1280x720

const OUT_BASE: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/libuacan_lost_purse_live"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null
var _out: String = OUT_BASE


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-tag="):
			_out = OUT_BASE + "_" + arg.trim_prefix("--capture-tag=")
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		ActivityReviewMode.set_test_override(false)
		gs.call("reset_progress")
		gs.call("set_profile", "Ana", "girl")
		gs.call("unlock_location", "libuacan_cold_spring")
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
	var spring_entry: Dictionary = {}
	for entry: Dictionary in markers:
		if str(entry.get("id", "")) == "libuacan_cold_spring":
			spring_entry = entry
			break
	_check(player != null, "production Player exists")
	_check(not spring_entry.is_empty(), "Libuacan marker is registered in the village")
	if player == null or spring_entry.is_empty():
		_finish()
		return
	player.global_position = spring_entry.get("anchor", Vector3.ZERO) as Vector3
	await _frames(12)
	_world.call("_update_interaction")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("01_village_libuacan")

	_world.call("_open_active_marker")
	await _frames(20)
	await RenderingServer.frame_post_draw
	_overlay = _world.get_node_or_null("ActivityOverlay")
	_check(_overlay != null and bool(_overlay.call("is_open")), "Libuacan marker opens the activity overlay")
	await _shot("02_libuacan_hub")

	var simulate_hit: Button = _find(_overlay, "Open_step3") as Button
	_check(simulate_hit != null, "Libuacan hub has the SIMULATE card (Open_step3)")
	if simulate_hit == null:
		_finish()
		return
	simulate_hit.pressed.emit()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "LibuacanLostPurse")
	_check(screen != null, "SIMULATE opens LibuacanLostPurse inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_simulate_intro")
	_log_state(screen, "intro")
	_check(_find(screen, "PassageText") != null, "intro shows the Lost Purse passage")
	_check(_find(screen, "SpringWater") != null, "3D spring backdrop is built")
	_check(_find(screen, "GuideAvatar") != null, "3D guide avatar is built")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START STORY HUNT button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_blank")
	_log_state(screen, "item 1 blank")
	_check(_find(screen, "BlankToken") != null, "item 1 shows the highlighted blank")
	_check(_find(screen, "GuideFlank") != null, "GuideFlank reserve exists in the layout")

	# Wrong tap on item 1 (found): retry feedback, item stays open, nothing revealed.
	await _click_choice(screen, "found")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_wrong_retry")
	_log_state(screen, "item 1 after wrong tap")
	_check(not bool(screen.get("answered")), "wrong tap keeps item 1 open for a retry")
	_check(str(screen.get("displayed_sentence")) == "", "wrong tap reveals no completed sentence")

	# Correct tap (we) after the retry: completed sentence shown, locked.
	await _click_choice(screen, "we")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("06_item01_correct_completed")
	_log_state(screen, "item 1 correct after retry")
	_check(str(screen.get("displayed_sentence")) == "We found a purse near the Libuacan Cold Spring.", "completed sentence capitalises the opening word")

	# Item 3 blank (was).
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("07_item03_blank")
	_log_state(screen, "item 3 blank")
	_check(int(screen.get("item_index")) == 2, "reached item 3")

	# Item 5 blank (said, the widest target word) proves dynamic slot width.
	await _answer_current(screen)
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("07b_item05_blank_widest")
	_log_state(screen, "item 5 blank")
	_check(int(screen.get("item_index")) == 4, "reached item 5")

	# Item 8 comprehension question with its story hint.
	await _go_to(screen, 8)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08_item08_question")
	_log_state(screen, "item 8 question")
	_check(_find(screen, "QuestionLabel") != null, "item 8 shows the question layout")
	_check(_find(screen, "StoryHintLabel") != null, "item 8 shows its story sentence hint")

	# Item 8 answered and item 12 answered: banner + NEXT must sit in frame.
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08b_item08_answered")
	_log_state(screen, "item 8 answered")
	await _go_to(screen, 12)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08c_item12_question")
	_log_state(screen, "item 12 question")
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08d_item12_answered")
	_log_state(screen, "item 12 answered")

	# Item 13 sequence: timeline strip before and after placing the first event.
	await _go_to(screen, 13)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("09_item13_sequence_start")
	_log_state(screen, "item 13 sequence")
	_check(_find(screen, "SequenceStrip") != null, "sequence timeline strip is shown")
	_check(int(screen.get("sequence_progress")) == 0, "no event lit before item 13")
	await _answer_current(screen)
	await _frames(8)
	await _shot("10_item13_event_lit")
	_check(int(screen.get("sequence_progress")) == 1, "first event lit after item 13")

	# Item 15 answered: timeline complete.
	await _press_next(screen)
	await _answer_current(screen)
	await _press_next(screen)
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("11_item15_timeline_complete")
	_log_state(screen, "item 15 answered")
	_check(int(screen.get("sequence_progress")) == 3, "all three events lit after item 15")

	# Item 20 final challenge and completion.
	await _go_to(screen, 20)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("12_item20_final")
	_log_state(screen, "item 20 final")
	await _answer_current(screen)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("13_item20_answered")
	await _press_next(screen)
	await _frames(14)
	await RenderingServer.frame_post_draw
	await _shot("14_completion")
	_log_state(screen, "completion")
	_check(bool(screen.get("completed")), "mission completed after item 20")
	_check(int(screen.get("score")) == 19, "final score 19 (item 1 needed a retry)")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	_check(stars_after == stars_before, "SIMULATE awards no stars (%d -> %d)" % [stars_before, stars_after])
	if gs != null:
		_check(not bool(gs.call("is_mission_completed", "libuacan_cold_spring")), "SIMULATE does not complete Libuacan")
		_check(bool(gs.call("word_trail_step_completed", "libuacan_cold_spring", "step3")), "step3 recorded complete")
		var rec: Dictionary = gs.call("word_trail_step", "libuacan_cold_spring", "step3") as Dictionary
		_check(int(rec.get("correct", 0)) == 19 and int(rec.get("total", 0)) == 20, "step3 stored 19 / 20")

	var back: Button = _find(screen, "BackToLibuacanButton") as Button
	_check(back != null, "completion card has BACK TO LIBUACAN")
	if back != null:
		back.pressed.emit()
		await _frames(30)
		await RenderingServer.frame_post_draw
		await _shot("15_back_to_libuacan")
		# The overlay swaps back to the hub, or closes to the village marker;
		# either hosted screen proves the return path worked.
		var hub: Node = _find(_overlay, "WordTrailSession")
		_check(hub != null or _overlay == null or not bool(_overlay.call("is_open")), "BACK TO LIBUACAN leaves the SIMULATE screen")
	_finish()


func _choice_answer_text(b: Button) -> String:
	for node: Node in b.find_children("*", "Label", true, false):
		var lbl: Label = node as Label
		if lbl != null and lbl.name.begins_with("ChoiceText_"):
			return lbl.text.replace("\n", " ").strip_edges()
	return b.text.replace("\n", " ").strip_edges()


func _click_choice(screen: Node, word: String) -> bool:
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b == null or not b.name.begins_with("Choice"):
			continue
		var key: String = _choice_answer_text(b) if (b.name == "ChoiceA" or b.name == "ChoiceB" or b.name == "ChoiceC") else b.text.strip_edges()
		if key.to_lower() == word.strip_edges().to_lower():
			b.pressed.emit()
			await _frames(3)
			return true
	_fail("choice '%s' not found" % word)
	return false


func _answer_current(screen: Node) -> void:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	await _click_choice(screen, answer)


func _press_next(screen: Node) -> void:
	var next_button: Button = _find(screen, "NextButton") as Button
	if next_button != null:
		next_button.pressed.emit()
	await _frames(8)


func _go_to(screen: Node, number: int) -> void:
	var guard: int = 0
	while int(screen.get("item_index")) < number - 1 and guard < 30:
		guard += 1
		if bool(screen.get("answered")):
			await _press_next(screen)
		else:
			await _answer_current(screen)
			await _frames(3)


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
	image.save_png("%s/%s.png" % [_out, shot_name])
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
