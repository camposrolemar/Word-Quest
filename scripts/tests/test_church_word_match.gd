extends Node
## Headless regression checks for CHURCH / Activity 2 - EXPLORE: Church Word Match.

const SCREEN_SCENE: String = "res://scenes/ui/ChurchWordMatch.tscn"

var _errors: Array[String] = []


func _ready() -> void:
	ChurchWordMatch.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_initial_state()
	await _test_exact_content()
	await _test_part1_flow()
	await _test_part2_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	ChurchWordMatch.suppress_navigation = false
	if _errors.is_empty():
		print("RESULT: PASS - Church Word Match covers 15 items across 2 parts.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Church Word Match error(s)." % _errors.size())
		get_tree().quit(1)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_errors.append(msg)


func _text_of(screen: Node, node_name: String) -> String:
	var n: Node = screen.find_child(node_name, true, false)
	if n is Label:
		return (n as Label).text
	if n is Button:
		return (n as Button).text
	return ""


func _visible(node: Node) -> bool:
	return node is CanvasItem and (node as CanvasItem).visible


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Church Word Match registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Church Word Match registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_church_word_match"), "WordTrailSession has church step2 route method")
	session.free()

func _make_screen() -> Control:
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _find_choice(screen: Node, word: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b != null and b.name.begins_with("Choice_") and b.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return b
	return null


func _click_choice(screen: Node, word: String) -> bool:
	var b: Button = _find_choice(screen, word)
	if b == null:
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _click_next(screen: Node) -> void:
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible:
		next.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame


func _test_initial_state() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	_check(_text_of(screen, "TitleLabel").find("Church Word Match") != -1, "title shows Church Word Match")
	_check(_text_of(screen, "DestinationLabel") == "CHURCH", "destination is CHURCH")
	_check(_text_of(screen, "QuestionCounter") == "1 / 15", "initial counter 1 / 15")
	_check(_text_of(screen, "ScoreLabel").find("0 / 15") != -1, "initial score 0 / 15")
	_check(_text_of(screen, "StarLabel").find("0 / 15") != -1, "initial stars 0 / 15")
	_check(screen.find_child("ListenButton", true, false) != null, "LISTEN exists")
	_check(screen.find_child("ReplayButton", true, false) != null, "REPLAY exists")
	_check(screen.find_child("BackButton", true, false) != null, "BACK exists")
	_check(_text_of(screen, "PartLabel").find("Part 1") != -1, "Part 1 label shown")
	await _free_screen(screen)

func _test_exact_content() -> void:
	var all_items: Array = []
	all_items.append_array(ChurchWordMatch.PART1)
	all_items.append_array(ChurchWordMatch.PART2)
	_check(all_items.size() == 15, "total 15 items")
	_check(ChurchWordMatch.PART1.size() == 10, "Part 1 has 10")
	_check(ChurchWordMatch.PART2.size() == 5, "Part 2 has 5")
	var expected_p1: Array = [
		{"spoken":"they","choices":["went","they","we"],"answer":"they"},
		{"spoken":"went","choices":["to","went","the"],"answer":"went"},
		{"spoken":"to","choices":["they","the","to"],"answer":"to"},
		{"spoken":"the","choices":["we","went","the"],"answer":"the"},
		{"spoken":"we","choices":["they","to","we"],"answer":"we"},
		{"spoken":"they","choices":["the","they","went"],"answer":"they"},
		{"spoken":"to","choices":["to","we","the"],"answer":"to"},
		{"spoken":"went","choices":["they","went","we"],"answer":"went"},
		{"spoken":"we","choices":["went","the","we"],"answer":"we"},
		{"spoken":"the","choices":["to","the","they"],"answer":"the"},
	]
	for i: int in expected_p1.size():
		var got: Dictionary = ChurchWordMatch.PART1[i]
		var exp: Dictionary = expected_p1[i]
		_check(str(got.get("spoken","")) == str(exp.get("spoken","")), "P1.%d spoken" % (i+1))
		_check(str(got.get("answer","")) == str(exp.get("answer","")), "P1.%d answer" % (i+1))
		_check(str(got.get("choices",[])) == str(exp.get("choices",[])), "P1.%d choices" % (i+1))
	var expected_p2: Array = [
		{"sentence":"They went to the church.","target":"they","choices":["went","they","church"],"answer":"they"},
		{"sentence":"They went to the church.","target":"went","choices":["to","went","the"],"answer":"went"},
		{"sentence":"They went to the church.","target":"to","choices":["they","church","to"],"answer":"to"},
		{"sentence":"They went to the church.","target":"the","choices":["went","the","they"],"answer":"the"},
		{"sentence":"We went to the church.","target":"we","choices":["the","we","went"],"answer":"we"},
	]
	for i: int in expected_p2.size():
		var got: Dictionary = ChurchWordMatch.PART2[i]
		var exp: Dictionary = expected_p2[i]
		_check(str(got.get("sentence","")) == str(exp.get("sentence","")), "P2.%d sentence" % (i+1))
		_check(str(got.get("target","")) == str(exp.get("target","")), "P2.%d target" % (i+1))
		_check(str(got.get("answer","")) == str(exp.get("answer","")), "P2.%d answer" % (i+1))
		_check(str(got.get("choices",[])) == str(exp.get("choices",[])), "P2.%d choices" % (i+1))

func _test_part1_flow() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	# Q1 correct answer is they, wrong choice went
	await _click_choice(screen, "went")
	await get_tree().process_frame
	_check(screen.get("answered") == false, "wrong answer does not set answered")
	_check(int(screen.get("score")) == 0, "wrong answer no score")
	_check(int(screen.get("stars_earned")) == 0, "wrong answer no stars")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("try again") != -1, "wrong feedback shown")
	_check(_text_of(screen, "QuestionCounter") == "1 / 15", "counter unchanged on wrong")

	# retry correct
	await _click_choice(screen, "they")
	await get_tree().process_frame
	_check(screen.get("answered") == true, "correct sets answered")
	_check(int(screen.get("score")) == 1, "correct gives score")
	_check(int(screen.get("stars_earned")) == 1, "correct gives star")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("correct") != -1 or _text_of(screen, "FeedbackLabel").to_lower().find("great job") != -1, "correct feedback shown")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible, "NEXT visible after correct")

	# duplicate click on another choice should not change score
	var other: Button = _find_choice(screen, "we")
	if other != null:
		other.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("score")) == 1, "no duplicate score")
	_check(int(screen.get("stars_earned")) == 1, "no duplicate star")

	await _click_next(screen)
	_check(int(screen.get("item_index")) == 1, "advanced to item 2")
	_check(_text_of(screen, "QuestionCounter") == "2 / 15", "counter 2 / 15")
	await _free_screen(screen)

func _test_part2_flow() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	# Answer all Part 1 correctly
	for i: int in ChurchWordMatch.PART1.size():
		var item: Dictionary = ChurchWordMatch.PART1[i]
		var ans: String = str(item.get("answer", ""))
		var ok: bool = await _click_choice(screen, ans)
		_check(ok, "P1.%d answer clicked" % (i + 1))
		await get_tree().process_frame
		if i < ChurchWordMatch.PART1.size() - 1 or true:
			# after 10th correct (index 9), NEXT should move to part 2 (index 10)
			await _click_next(screen)
	# Should be at Part 2 item 1 (overall index 10)
	_check(int(screen.get("item_index")) == 10, "after part 1 at item index 10")
	_check(_text_of(screen, "PartLabel").find("Part 2") != -1, "Part 2 label shown")
	_check(screen.find_child("SentenceBoard", true, false) != null, "sentence board shown in part 2")
	var find_label: String = _text_of(screen, "FindLabel").to_lower()
	_check(find_label.find("they") != -1, "part 2 first find label mentions they")

	# P2 Q1 wrong then correct
	await _click_choice(screen, "went")
	await get_tree().process_frame
	_check(int(screen.get("score")) == 10, "P2 wrong no score change")
	_check(screen.get("answered") == false, "P2 wrong not answered")
	await _click_choice(screen, "they")
	await get_tree().process_frame
	_check(int(screen.get("score")) == 11, "P2 correct score 11")
	_check(int(screen.get("stars_earned")) == 11, "P2 correct stars 11")
	await _click_next(screen)
	await _free_screen(screen)

func _play_to_completion(screen: Control) -> void:
	var guard: int = 0
	while not bool(screen.get("completed")) and guard < 60:
		guard += 1
		if not bool(screen.get("answered")):
			var idx: int = int(screen.get("item_index"))
			var items: Array = []
			items.append_array(ChurchWordMatch.PART1)
			items.append_array(ChurchWordMatch.PART2)
			if idx >= 0 and idx < items.size():
				var ans: String = str((items[idx] as Dictionary).get("answer", ""))
				await _click_choice(screen, ans)
				await get_tree().process_frame
		var next: Button = screen.find_child("NextButton", true, false) as Button
		if next != null and next.visible and not bool(screen.get("completed")):
			next.pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
		else:
			await get_tree().process_frame


func _test_completion_and_save() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	await _play_to_completion(screen)
	_check(bool(screen.get("completed")), "completed after 15 items")
	_check(int(screen.get("score")) == 15, "final score 15")
	_check(int(screen.get("stars_earned")) == 15, "final stars 15")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel shown")
	_check(_text_of(screen, "CompletionTitle").find("CHURCH WORD MATCH COMPLETED") != -1, "completion title")
	_check(screen.find_child("ReplayActivityButton", true, false) != null, "REPLAY ACTIVITY exists")
	_check(screen.find_child("BackToChurchButton", true, false) != null, "BACK TO CHURCH exists")
	# Save
	_check(GameState.word_trail_step_completed("church", "step2"), "step2 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("church", "step2")
	_check(int(rec.get("correct", 0)) == 15, "step2 correct 15")
	_check(int(rec.get("total", 0)) == 15, "step2 total 15")
	_check(int(rec.get("attempts", 0)) >= 1, "step2 attempts recorded")
	await _free_screen(screen)

func _test_replay_reset() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	await _play_to_completion(screen)
	var rec1: Dictionary = GameState.word_trail_step("church", "step2")
	var attempts1: int = int(rec1.get("attempts", 0))
	var replay: Button = screen.find_child("ReplayActivityButton", true, false) as Button
	_check(replay != null, "replay button found")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	_check(bool(screen.get("completed")) == false, "replay clears completed")
	_check(int(screen.get("item_index")) == 0, "replay resets index")
	_check(int(screen.get("score")) == 0, "replay resets score")
	_check(int(screen.get("stars_earned")) == 0, "replay resets stars")
	# Complete again - best preserved, attempts increment
	await _play_to_completion(screen)
	var rec2: Dictionary = GameState.word_trail_step("church", "step2")
	_check(int(rec2.get("correct", 0)) == 15, "best score preserved after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "attempts increment on replay completion")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		var screen: Control = await _make_screen()
		for name_str: String in ["TitleLabel", "QuestionCounter", "ListenButton", "ReplayButton", "BackButton"]:
			var n: Node = screen.find_child(name_str, true, false)
			_check(n != null, "%dx%d: %s exists" % [int(res.x), int(res.y), name_str])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
