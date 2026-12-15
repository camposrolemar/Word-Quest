extends SceneTree
## Live-game visual QA for SESSION 7 LIBUACAN / Activity 4 - PLAY. Not part of the suite.
##
## Launches the production VillageWorld, walks the real marker -> overlay -> Libuacan
## hub -> PLAY path, plays representative items of every kind (listen, find, fill,
## illustrated comprehension, sequencing, review) and captures the rendered window.
## Run twice for the two result panels: default (19/20 pass) and --capture-below=1
## (15/20 below target).
##
##   & "C:\dev\godot\Godot.exe" --path "C:\Maglambing-Word-Quest" --resolution 1280x720 `
##       --script res://scripts/tools/libuacan_word_quest_live_capture.gd -- `
##       --test-save-dir=user://__test_saves__/libuacan_word_quest_live/local `
##       --capture-tag=1280x720 [--capture-below=1]

const OUT_BASE: String = "C:/Users/Rolemar Campos/AppData/Local/Temp/opencode/libuacan_word_quest_live"
const VILLAGE_SCENE: String = "res://scenes/gameplay/VillageWorld.tscn"

var _failures: int = 0
var _world: Node = null
var _overlay: Node = null
var _out: String = OUT_BASE
var _below: bool = false


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-tag="):
			_out = OUT_BASE + "_" + arg.trim_prefix("--capture-tag=")
		if arg == "--capture-below=1":
			_below = true
	if _below:
		_out += "_below"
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

	var play_hit: Button = _find(_overlay, "Open_step4") as Button
	_check(play_hit != null, "Libuacan hub has the PLAY card (Open_step4)")
	if play_hit == null:
		_finish()
		return
	play_hit.pressed.emit()
	await _frames(40)
	await RenderingServer.frame_post_draw
	var screen: Node = _find(_overlay, "LibuacanWordQuest")
	_check(screen != null, "PLAY opens LibuacanWordQuest inside the overlay")
	if screen == null:
		_finish()
		return
	await _shot("03_play_intro")
	_log_state(screen, "intro")
	_check(_find(screen, "PassageText") != null, "intro shows the short story")
	_check(_find(screen, "DropCountLabel") != null, "header shows the drop counter")
	_check(_find(screen, "SpringWater") != null, "3D spring backdrop is built")

	var start_button: Button = _find(screen, "StartButton") as Button
	_check(start_button != null, "intro START CHALLENGE button exists")
	if start_button != null:
		start_button.pressed.emit()
	await _frames(12)
	await RenderingServer.frame_post_draw
	await _shot("04_item01_listen")
	_log_state(screen, "item 1 listen")
	_check(_find(screen, "BigWordLabel") != null, "item 1 shows the big target word")

	# Wrong tap on item 1 (was): retry banner, item stays open, no drop.
	await _click_choice(screen, "was")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("05_item01_wrong_retry")
	_log_state(screen, "item 1 after wrong tap")
	_check(not bool(screen.get("answered")), "wrong tap keeps item 1 open")
	await _click_choice(screen, "the")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("06_item01_correct_retry")
	_log_state(screen, "item 1 correct after retry")
	_check(int(screen.get("drops")) == 0, "retry correct earns no drop")

	if _below:
		# Items 2-5 also wrong-first: final score 15/20 (below target).
		for number: int in [2, 3, 4, 5]:
			await _press_next(screen)
			var items_below: Array = screen.get("items") as Array
			var item_below: Dictionary = items_below[number - 1] as Dictionary
			var answer_below: String = str(item_below.get("answer", ""))
			var wrong_below: String = ""
			for choice: Variant in item_below.get("choices", []) as Array:
				if str(choice) != answer_below:
					wrong_below = str(choice)
					break
			await _click_choice(screen, wrong_below)
			await _click_choice(screen, answer_below)

	# Item 6 find-the-word: full sentence with highlighted target.
	await _go_to(screen, 6)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("07_item06_find")
	_log_state(screen, "item 6 find")
	_check(_find(screen, "TargetToken0") != null, "find target word highlighted")

	# Item 11 fill-the-blank: continuous underline.
	await _go_to(screen, 11)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("08_item11_fill_blank")
	_log_state(screen, "item 11 fill")
	_check(_find(screen, "BlankToken") != null, "fill blank slot shown")

	# Item 16 illustrated comprehension cards.
	await _go_to(screen, 16)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("09_item16_illustrated")
	_log_state(screen, "item 16 illustrated")
	_check(_find(screen, "ChoiceBadge_A") != null, "illustrated cards carry letter badges")

	# Item 17 problem cards.
	await _go_to(screen, 17)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("09b_item17_problem")
	_log_state(screen, "item 17 problem")
	_check(_find(screen, "ChoicePicture_B") != null, "dry spring picture shown")

	# Item 18 people cards.
	await _go_to(screen, 18)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("10_item18_people")
	_log_state(screen, "item 18 people")
	_check(_find(screen, "ChoicePicture_A") != null, "caretaker picture shown")

	# Item 19 honesty action cards.
	await _go_to(screen, 19)
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("10b_item19_actions")
	_log_state(screen, "item 19 actions")
	_check(_find(screen, "ChoicePicture_B") != null, "returning picture shown")

	# Item 20 sequencing: place B-A-C, CHECK.
	await _go_to(screen, 20)
	await _click_named(screen, "EventCard_B")
	await _click_named(screen, "EventCard_A")
	await _click_named(screen, "EventCard_C")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("11_item20_placed")
	_log_state(screen, "item 20 placed")
	await _click_named(screen, "CheckButton")
	await _frames(8)
	await RenderingServer.frame_post_draw
	await _shot("12_item20_checked")
	_log_state(screen, "item 20 checked")
	_check(bool(screen.get("answered")), "correct sequence locks item 20")

	await _press_next(screen)
	await _frames(14)
	await RenderingServer.frame_post_draw
	await _shot("13_result_panel")
	_log_state(screen, "result")
	_check(bool(screen.get("completed")), "run completes")
	var expected_drops: int = 15 if _below else 19
	_check(int(screen.get("drops")) == expected_drops, "drops %d as expected" % expected_drops)
	_check(bool(screen.get("passed")) == not _below, "pass flag matches the threshold")

	if gs != null:
		if _below:
			_check(not bool(gs.call("word_trail_step_completed", "libuacan_cold_spring", "step4")), "below target records no step4 completion")
			_check(not bool(gs.call("is_location_unlocked", "school")), "below target keeps School locked")
		else:
			_check(bool(gs.call("word_trail_step_completed", "libuacan_cold_spring", "step4")), "pass records step4")
			_check(bool(gs.call("is_mission_completed", "libuacan_cold_spring")), "pass completes Libuacan")
			_check(bool(gs.call("is_location_unlocked", "school")), "pass unlocks School")

	var review: Button = _find(screen, "ReviewMistakesButton") as Button
	_check(review != null, "result panel offers Review Mistakes")
	if review != null:
		review.pressed.emit()
		await _frames(20)
		await RenderingServer.frame_post_draw
		await _shot("14_review_mistakes")
		_log_state(screen, "review list")
		_check(_find(screen, "ReviewMistakesPanel") != null, "review list opens")
		var try_button: Button = _find(screen, "MistakeTry1") as Button
		if try_button != null:
			try_button.pressed.emit()
			await _frames(14)
			await RenderingServer.frame_post_draw
			await _shot("15_review_practice")
			_log_state(screen, "review practice item 1")
			_check(bool(screen.get("in_practice")), "TRY enters practice mode")
			_check(int(screen.get("drops")) == expected_drops, "practice changed no drops")

	var stars_after: int = int(gs.get("stars")) if gs != null else 0
	print("   stars %d -> %d (below=%s)" % [stars_before, stars_after, str(_below)])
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


func _click_named(screen: Node, node_name: String) -> bool:
	var b: Button = _find(screen, node_name) as Button
	if b == null:
		_fail("button '%s' not found" % node_name)
		return false
	b.pressed.emit()
	await _frames(6)
	return true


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
