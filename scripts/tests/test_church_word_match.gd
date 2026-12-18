extends Node
## Headless regression checks for CHURCH / Activity 2 - EXPLORE: Church Word Match.

const SCREEN_SCENE: String = "res://scenes/ui/ChurchWordMatch.tscn"

var _errors: Array[String] = []


func _ready() -> void:
	ChurchWordMatch.suppress_navigation = true
	ChurchWordMatch.fast_audio = true
	print("EFFECTIVE_SAVE_PATH=%s" % SaveSystem.save_path)
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_initial_state()
	await _test_exact_content()
	await _test_layout()
	await _test_part1_flow()
	await _test_part2_flow()
	await _test_audio_part1()
	await _test_audio_part2()
	await _test_audio_exit()
	await _test_resize_state()
	await _test_feedback_states()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	ChurchWordMatch.suppress_navigation = false
	ChurchWordMatch.fast_audio = false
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

func _make_screen(res: Vector2 = Vector2(1280, 720)) -> Control:
	# Host in a sized SubViewport (Safe Road test precedent): the main headless
	# window size is not the design canvas, so exact resolutions need their own
	# viewport.
	UIKit.forced_viewport_size = res
	UIKit.begin(res)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(res.x), int(res.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = load(SCREEN_SCENE).instantiate() as Control
	viewport.add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		var parent: Node = screen.get_parent()
		if parent is SubViewport:
			parent.queue_free()
		else:
			screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


func _find_choice(screen: Node, word: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b != null and b.name.begins_with("Choice_") and b.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return b
	return null


func _wait_audio_idle(screen: Node, max_frames: int = 240) -> void:
	for _i: int in max_frames:
		if not bool(screen.get("audio_busy")):
			return
		await get_tree().process_frame


func _click_choice(screen: Node, word: String) -> bool:
	await _wait_audio_idle(screen)
	var b: Button = _find_choice(screen, word)
	if b == null:
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _click_next(screen: Node) -> void:
	await _wait_audio_idle(screen)
	var next: Button = screen.find_child("NextButton", true, false) as Button
	if next != null and next.visible and not next.disabled:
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
	_check(_text_of(screen, "PromptLabel") == "Listen carefully and choose the word you hear.",
		"Part 1 shows exactly the one instruction")
	_check(screen.find_child("ListenPrompt", true, false) == null,
		"the redundant listen prompt is gone")
	_check(screen.find_child("SentenceInstruction", true, false) == null,
		"the redundant sentence instruction is gone")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible and next.disabled,
		"NEXT is visible but disabled before answering")
	var back: Button = screen.find_child("BackButton", true, false) as Button
	_check(back != null and back.get_global_rect().size.y >= 87.0,
		"BACK meets the 88px touch floor at 1280x720")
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

func _rect_of(screen: Node, node_name: String) -> Rect2:
	var n: Control = screen.find_child(node_name, true, false) as Control
	return n.get_global_rect() if n != null else Rect2()


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 1.0 \
		and inner.position.y >= outer.position.y - 1.0 \
		and inner.end.x <= outer.end.x + 1.0 \
		and inner.end.y <= outer.end.y + 1.0


func _min_font_size(node: Node) -> int:
	var smallest: int = 999
	if node is Label and (node as Label).is_visible_in_tree():
		smallest = mini(smallest, (node as Label).get_theme_font_size("font_size"))
	elif node is Button and (node as Button).is_visible_in_tree():
		smallest = mini(smallest, (node as Button).get_theme_font_size("font_size"))
	for child: Node in node.get_children():
		smallest = mini(smallest, _min_font_size(child))
	return smallest


func _choice_buttons(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	for child: Node in screen.find_children("*", "Button", true, false):
		var b: Button = child as Button
		if b != null and b.name.begins_with("Choice_"):
			out.append(b)
	out.sort_custom(func(a: Button, b: Button) -> bool:
		return a.get_global_rect().position.x < b.get_global_rect().position.x)
	return out


func _test_layout() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	for _i: int in 3:
		await get_tree().process_frame
	_check(_min_font_size(screen) >= 20, "1280x720: every visible text is at least 20px")
	for node_name: String in ["BackButton", "ListenButton", "ReplayButton", "NextButton"]:
		var btn: Button = screen.find_child(node_name, true, false) as Button
		_check(btn != null and btn.size.x >= 87.0 and btn.size.y >= 87.0,
			"1280x720: %s meets the 88px touch floor" % node_name)
		if btn != null:
			_check(_inside(btn.get_global_rect(), Rect2(Vector2.ZERO, Vector2(1280, 720))),
				"1280x720: %s fits the viewport (rect %s)" % [node_name, btn.get_global_rect()])
	var choices: Array[Button] = _choice_buttons(screen)
	_check(choices.size() == 3, "1280x720: three choices")
	for btn: Button in choices:
		_check(btn.size.x >= 87.0 and btn.size.y >= 87.0,
			"1280x720: choice '%s' meets the 88px touch floor" % btn.text)
		_check(_inside(btn.get_global_rect(), Rect2(Vector2.ZERO, Vector2(1280, 720))),
			"1280x720: choice '%s' fits the viewport (rect %s)" % [btn.text, btn.get_global_rect()])
	if choices.size() == 3:
		_check(absf(choices[0].size.x - choices[1].size.x) <= 2.0
			and absf(choices[1].size.x - choices[2].size.x) <= 2.0,
			"1280x720: choices are equally sized")
		for i: int in 2:
			var gap: float = choices[i + 1].get_global_rect().position.x \
				- choices[i].get_global_rect().end.x
			_check(gap >= 15.0, "1280x720: choice clearance is at least 16px")
	_check(not _rect_of(screen, "PromptLabel").intersects(_rect_of(screen, "ChoicesRow")),
		"1280x720: instruction never overlaps choices")
	_check(not _rect_of(screen, "ChoicesRow").intersects(_rect_of(screen, "BottomRow")),
		"1280x720: choices never overlap feedback/NEXT")

	# Part 2 layout: sentence board distinct and complete.
	screen.set("item_index", 10)
	screen.set("answered", false)
	screen.call("_rebuild")
	for _i: int in 3:
		await get_tree().process_frame
	_check(_text_of(screen, "SentenceText") == "They went to the church.",
		"Part 2 layout: sentence is exact")
	_check(_text_of(screen, "FindLabel") == "Find the word \"they\".",
		"Part 2 layout: find instruction is exact")
	var board: Control = screen.find_child("SentenceBoard", true, false) as Control
	_check(board != null and board.find_child("FindLabel", true, false) != null,
		"Part 2 layout: find instruction lives inside the sentence board")
	_check(board != null and board.find_child("SentenceText", true, false) != null,
		"Part 2 layout: sentence lives inside the sentence board")
	var strip: Control = screen.find_child("SceneStrip", true, false) as Control
	_check(board != null and strip != null
		and board.get_global_rect().size.y >= strip.get_global_rect().size.y - 2.0,
		"Part 2 layout: sentence board is at least as tall as the picture strip")
	_check(_min_font_size(screen) >= 20, "Part 2 layout: every visible text is at least 20px")
	_check(_inside(_rect_of(screen, "NextButton"), Rect2(Vector2.ZERO, Vector2(1280, 720))),
		"Part 2 layout: NEXT fits the viewport")
	await _free_screen(screen)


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
	_check(next != null and next.visible and not next.disabled,
		"NEXT visible and enabled after correct")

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
	var board: Node = screen.find_child("SentenceBoard", true, false)
	_check(board != null and board.find_child("FindLabel", true, false) != null,
		"part 2 find label is inside the sentence board")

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
		if next != null and next.visible and not next.disabled and not bool(screen.get("completed")):
			next.pressed.emit()
			await get_tree().process_frame
			await get_tree().process_frame
		else:
			await get_tree().process_frame


func _test_audio_part1() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	_check(listen != null, "audio P1: LISTEN exists")
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
		var log1: Array = screen.get("audio_log") as Array
		_check(log1.size() == 1 and str(log1[0]) == "they",
			"audio P1: LISTEN speaks only the target word")
		_check(str(screen.get("last_audio_request")) == "they",
			"audio P1: last request is the word")
		_check(bool(screen.get("last_audio_ok")),
			"audio P1: the Zira recording is available headless")
	await _wait_audio_idle(screen)
	_check(int(screen.get("score")) == 0 and not bool(screen.get("answered")),
		"audio P1: listening never answers or scores")
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		var log2: Array = screen.get("audio_log") as Array
		_check(log2.size() == 2 and str(log2[1]) == "they",
			"audio P1: REPLAY repeats only the same word")
	await _wait_audio_idle(screen)
	# Rapid presses: only the first is accepted while speech is busy.
	var listen2: Button = screen.find_child("ListenButton", true, false) as Button
	var count_before: int = int(screen.get("listen_press_count"))
	var log_before: int = (screen.get("audio_log") as Array).size()
	if listen2 != null:
		listen2.pressed.emit()
		listen2.pressed.emit()
		listen2.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("listen_press_count")) == count_before + 1,
		"audio P1: rapid presses count once while busy")
	_check((screen.get("audio_log") as Array).size() == log_before + 1,
		"audio P1: rapid presses start exactly one narration")
	await _wait_audio_idle(screen)
	await _free_screen(screen)


func _drive_to_part2(screen: Control) -> void:
	for i: int in ChurchWordMatch.PART1.size():
		var item: Dictionary = ChurchWordMatch.PART1[i]
		await _click_choice(screen, str(item.get("answer", "")))
		await _click_next(screen)


func _test_audio_part2() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	await _drive_to_part2(screen)
	_check(int(screen.get("item_index")) == 10, "audio P2: entered Part 2 item 1")
	var busy_seen: bool = bool(screen.get("audio_busy"))
	var any_disabled: bool = false
	for btn: Button in _choice_buttons(screen):
		any_disabled = any_disabled or btn.disabled
	_check(busy_seen or any_disabled,
		"audio P2: choices are locked while the prompt speaks")
	await _wait_audio_idle(screen)
	var log: Array = screen.get("audio_log") as Array
	_check(log.size() >= 2 and str(log[log.size() - 2]) == "They went to the church."
		and str(log[log.size() - 1]) == "Find the word they.",
		"audio P2: sentence is spoken BEFORE the find instruction")
	_check(bool(screen.get("voice_unavailable")),
		"audio P2: headless missing voice is reported honestly")
	_check(_text_of(screen, "AudioStatus") == "No voice available - read the words yourself.",
		"audio P2: the no-voice notice is shown")
	_check(_text_of(screen, "SentenceText") == "They went to the church."
		and _text_of(screen, "FindLabel") == "Find the word \"they\".",
		"audio P2: written sentence and instruction stay visible without a voice")
	var enabled_after: bool = true
	for btn: Button in _choice_buttons(screen):
		enabled_after = enabled_after and not btn.disabled
	_check(enabled_after, "audio P2: choices enable after the prompt finishes")
	# REPLAY repeats the same ordered pair and scores nothing.
	var replay: Button = screen.find_child("ReplayButton", true, false) as Button
	var score_before: int = int(screen.get("score"))
	if replay != null:
		replay.pressed.emit()
		await _wait_audio_idle(screen)
	var log_after: Array = screen.get("audio_log") as Array
	_check(log_after.size() >= 2 and str(log_after[log_after.size() - 2]) == "They went to the church."
		and str(log_after[log_after.size() - 1]) == "Find the word they.",
		"audio P2: REPLAY repeats sentence then instruction")
	_check(int(screen.get("score")) == score_before,
		"audio P2: replay scores nothing")
	await _free_screen(screen)


func _test_audio_exit() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	var listen: Button = screen.find_child("ListenButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
	_check(AudioManager.is_voice_playing(), "audio exit: narration is playing after LISTEN")
	screen.queue_free()
	for _i: int in 5:
		await get_tree().process_frame
	_check(not AudioManager.is_voice_playing(),
		"audio exit: leaving the screen stops narration")


func _test_resize_state() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	await _click_choice(screen, "went")
	var wrong_btn: Button = _find_choice(screen, "went")
	_check(wrong_btn != null and wrong_btn.disabled, "resize: wrong sign starts disabled")
	var vp: SubViewport = screen.get_parent() as SubViewport
	if vp != null:
		vp.size = Vector2i(960, 540)
	await get_tree().process_frame
	screen.call("_on_viewport_resized")
	for _i: int in 3:
		await get_tree().process_frame
	var wrong_after: Button = _find_choice(screen, "went")
	_check(wrong_after != null and wrong_after.disabled,
		"resize: wrong sign stays disabled after rebuild")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("try again") != -1,
		"resize: retry feedback is restored after rebuild")
	_check(int(screen.get("score")) == 0, "resize: no score change")
	if vp != null:
		vp.size = Vector2i(1280, 720)
	await get_tree().process_frame
	screen.call("_on_viewport_resized")
	await _free_screen(screen)


func _choice_bg(screen: Node, word: String) -> Color:
	var btn: Button = _find_choice(screen, word)
	if btn == null:
		return Color(-1, -1, -1)
	var box: StyleBoxFlat = btn.get_theme_stylebox("normal") as StyleBoxFlat
	return box.bg_color if box != null else Color(-1, -1, -1)


func _is_pink(c: Color) -> bool:
	var pink: Color = Color(1.0, 0.76, 0.78)
	return absf(c.r - pink.r) + absf(c.g - pink.g) + absf(c.b - pink.b) < 0.05


func _test_feedback_states() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	var screen: Control = await _make_screen()
	_check(_text_of(screen, "FeedbackLabel") == "", "feedback: no feedback before answering")
	# Two incorrect answers in a row (Q1 answer is "they").
	await _click_choice(screen, "went")
	_check(_text_of(screen, "FeedbackLabel") == "Try again! Listen carefully.",
		"feedback: first wrong shows the retry message")
	_check(_is_pink(_choice_bg(screen, "went")), "feedback: first wrong sign is pink")
	await _click_choice(screen, "we")
	_check(_is_pink(_choice_bg(screen, "we")), "feedback: second wrong sign is pink")
	_check(int(screen.get("score")) == 0 and int(screen.get("stars_earned")) == 0,
		"feedback: two wrongs score nothing")
	var next_off: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_off != null and next_off.disabled, "feedback: NEXT disabled after wrongs")
	# Correct answer replaces all incorrect feedback.
	await _click_choice(screen, "they")
	var feedback: String = _text_of(screen, "FeedbackLabel")
	_check(feedback == "Correct! You heard \"they\". Great job!",
		"feedback: correct message replaces the retry message")
	_check(feedback.to_lower().find("try again") == -1,
		"feedback: no incorrect message remains after correct")
	var green: Color = Color(0.70, 0.90, 0.66)
	var they_bg: Color = _choice_bg(screen, "they")
	_check(absf(they_bg.r - green.r) + absf(they_bg.g - green.g) + absf(they_bg.b - green.b) < 0.05,
		"feedback: correct sign is green")
	_check(not _is_pink(_choice_bg(screen, "went")),
		"feedback: first wrong sign is no longer pink after correct")
	_check(not _is_pink(_choice_bg(screen, "we")),
		"feedback: second wrong sign is no longer pink after correct")
	_check(int(screen.get("score")) == 1 and int(screen.get("stars_earned")) == 1,
		"feedback: correct after wrongs scores and stars exactly once")
	var next_on: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_on != null and not next_on.disabled,
		"feedback: NEXT enabled once resolved")
	# Duplicate taps after answering change nothing.
	await _click_choice(screen, "went")
	await _click_choice(screen, "they")
	_check(int(screen.get("score")) == 1 and int(screen.get("stars_earned")) == 1,
		"feedback: duplicate taps after correct award nothing more")
	# Resize preserves the correct state (message, colours, NEXT).
	var vp: SubViewport = screen.get_parent() as SubViewport
	if vp != null:
		vp.size = Vector2i(960, 540)
	await get_tree().process_frame
	screen.call("_on_viewport_resized")
	for _i: int in 3:
		await get_tree().process_frame
	_check(_text_of(screen, "FeedbackLabel") == "Correct! You heard \"they\". Great job!",
		"feedback: correct message survives resize")
	_check(not _is_pink(_choice_bg(screen, "went")),
		"feedback: wrong sign does not return to pink after resize")
	var they_bg2: Color = _choice_bg(screen, "they")
	_check(absf(they_bg2.r - green.r) + absf(they_bg2.g - green.g) + absf(they_bg2.b - green.b) < 0.05,
		"feedback: correct sign stays green after resize")
	var next_resized: Button = screen.find_child("NextButton", true, false) as Button
	_check(next_resized != null and not next_resized.disabled,
		"feedback: NEXT stays enabled after resize")
	if vp != null:
		vp.size = Vector2i(1280, 720)
	await get_tree().process_frame
	screen.call("_on_viewport_resized")
	await _click_next(screen)
	_check(int(screen.get("item_index")) == 1, "feedback: NEXT advances to item 2")
	_check(_text_of(screen, "FeedbackLabel") == "",
		"feedback: previous question feedback is cleared on NEXT")
	_check(not _is_pink(_choice_bg(screen, "went")),
		"feedback: new question signs carry no old pink state")
	await _free_screen(screen)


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
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(960, 540), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		var screen: Control = await _make_screen(res)
		for _i: int in 3:
			await get_tree().process_frame
		var tag: String = "%dx%d" % [int(res.x), int(res.y)]
		for name_str: String in ["TitleLabel", "QuestionCounter", "ListenButton", "ReplayButton", "BackButton"]:
			var n: Node = screen.find_child(name_str, true, false)
			_check(n != null, "%s: %s exists" % [tag, name_str])
		_check(_min_font_size(screen) >= 20, "%s: every visible text is at least 20px" % tag)
		for node_name: String in ["BackButton", "ListenButton", "ReplayButton", "NextButton"]:
			_check(_inside(_rect_of(screen, node_name), Rect2(Vector2.ZERO, res)),
				"%s: %s fits the viewport (rect %s)" % [tag, node_name, _rect_of(screen, node_name)])
		for btn: Button in _choice_buttons(screen):
			_check(_inside(btn.get_global_rect(), Rect2(Vector2.ZERO, res)),
				"%s: choice '%s' fits the viewport (rect %s)" % [tag, btn.text, btn.get_global_rect()])
		await _free_screen(screen)
