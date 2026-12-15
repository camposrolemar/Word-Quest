extends Node
## Headless regression checks for FARM / Activity 2 - EXPLORE: The Helpful Farm Mission.
##
## Verifies the exact client 20-item listening sequence, one-submission answering, the
## read-aloud of the selected word, speaker replay, NEXT gating, progress 1/20 -> 20/20,
## and that completion records step2 through GameState without ever completing Farm.

const SCREEN_SCENE: String = "res://scenes/ui/FarmExploreSignboards.tscn"
const TOTAL: int = 20

## The exact supplied assessment: spoken target, choice A/B/C in presentation order.
const EXPECTED: Array = [
	{"spoken": "we", "choices": ["they", "we", "can"]},
	{"spoken": "can", "choices": ["help", "are", "can"]},
	{"spoken": "help", "choices": ["we", "help", "they"]},
	{"spoken": "they", "choices": ["they", "can", "are"]},
	{"spoken": "are", "choices": ["help", "we", "are"]},
	{"spoken": "we", "choices": ["can", "they", "we"]},
	{"spoken": "help", "choices": ["are", "help", "can"]},
	{"spoken": "can", "choices": ["can", "we", "they"]},
	{"spoken": "are", "choices": ["they", "are", "help"]},
	{"spoken": "they", "choices": ["we", "can", "they"]},
	{"spoken": "help", "choices": ["help", "are", "we"]},
	{"spoken": "we", "choices": ["they", "we", "help"]},
	{"spoken": "can", "choices": ["are", "can", "help"]},
	{"spoken": "they", "choices": ["can", "they", "we"]},
	{"spoken": "are", "choices": ["are", "help", "can"]},
	{"spoken": "we", "choices": ["we", "are", "they"]},
	{"spoken": "help", "choices": ["can", "they", "help"]},
	{"spoken": "can", "choices": ["we", "can", "are"]},
	{"spoken": "they", "choices": ["help", "they", "can"]},
	{"spoken": "are", "choices": ["we", "they", "are"]},
]

var _errors: Array[String] = []
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_farm_explore_signboards")
	FarmExploreSignboards.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_listening_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	FarmExploreSignboards.suppress_navigation = false
	if not _save.finish():
		_errors.append("save guard: inherited save changed during run")
	if _errors.is_empty():
		print("RESULT: PASS - Farm EXPLORE signboards deliver the exact 20 listening items.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Farm EXPLORE signboard error(s)." % _errors.size())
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


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Farm EXPLORE registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Farm EXPLORE registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_farm_explore_signboards"), "WordTrailSession has farm step2 route method")
	_check(str(session.get("FARM_EXPLORE_SCENE")) == SCREEN_SCENE, "WordTrailSession FARM_EXPLORE_SCENE points at the new screen")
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


func _choice_texts(screen: Node) -> Array[String]:
	var out: Array[String] = []
	var words: Array = screen.get("_choice_words") as Array
	for entry: Variant in words:
		out.append(str(entry))
	return out


func _click_choice(screen: Node, word: String) -> bool:
	var b: Button = _find_choice(screen, word)
	if b == null:
		return false
	b.pressed.emit()
	await get_tree().process_frame
	return true


func _click_named(screen: Node, node_name: String) -> bool:
	var button: Button = screen.find_child(node_name, true, false) as Button
	if button == null:
		return false
	button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	return true


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")


func _test_intro_and_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	# Introduction sign: session, step, title, instructions, START.
	_check(_text_of(screen, "IntroSessionLabel") == "SESSION 6: FARM", "intro shows SESSION 6: FARM")
	_check(_text_of(screen, "IntroStepLabel").find("STEP 2") != -1, "intro shows STEP 2")
	_check(_text_of(screen, "IntroTitleLabel").find("Helpful Farm Mission") != -1, "intro shows the mission title")
	_check(screen.find_child("StartButton", true, false) != null, "START button exists on the intro")
	_check(screen.find_child("InstructionText1", true, false) != null, "instruction 1 is shown")
	_check(screen.find_child("InstructionText5", true, false) != null, "instruction 5 is shown")
	_check(bool(screen.get("started")) == false, "activity has not started before START")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "intro progress reads 0 / 20")

	# Exact content loaded from the session data.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("spoken", "")) == str(exp.get("spoken", "")), "item %d spoken target" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("spoken", "")), "item %d answer key equals target" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(choices.has(str(exp.get("spoken", ""))), "item %d target is among its choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])), "item %d choices keep the exact supplied order" % (i + 1))

	# The answer is always the spoken word itself, never a position.
	for i: int in loaded.size():
		var item: Dictionary = loaded[i] as Dictionary
		_check(str(item.get("answer", "")) == str(item.get("spoken", "")), "item %d answer determined by target word" % (i + 1))

	# No picture clue stands in for a printed word anywhere on this screen.
	_check(screen.find_child("PictureClueFrame", true, false) == null, "no picture-clue frame on the EXPLORE screen")
	await _free_screen(screen)


func _test_listening_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 loads, speaks its target, shows three signboards, and hides NEXT.
	_check(bool(screen.get("started")), "START begins the activity")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_choice_texts(screen) == ["they", "we", "can"], "item 1 signboards show they / we / can")
	_check(str(screen.get("last_audio_request")) == "we", "item 1 target word is spoken when the item loads")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT is unavailable before an answer is submitted")
	var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
	_check(speaker != null and not speaker.disabled, "speaker replay is available before answering")

	# Speaker replay re-requests the spoken target word.
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("speaker_press_count")) == 1, "speaker replay counts one press")
	_check(str(screen.get("last_audio_request")) == "we", "speaker replay speaks the target word again")

	# Wrong answer on item 1: no score, selected word still read aloud, NEXT appears.
	await _click_choice(screen, "they")
	_check(bool(screen.get("answered")), "a tap answers the item")
	_check(int(screen.get("score")) == 0, "a wrong answer is not scored as correct")
	_check(int(screen.get("incorrect")) == 1, "a wrong answer counts as incorrect")
	_check(str(screen.get("selected_word")) == "they", "the selected word is remembered")
	_check(str(screen.get("last_audio_request")) == "they", "the selected word is read aloud even when wrong")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible, "NEXT appears after answering")
	var feedback: String = _text_of(screen, "FeedbackLabel")
	_check(feedback.find("they") != -1 and feedback.find("we") != -1, "wrong feedback names both the tapped word and the word heard")
	for word: String in ["they", "we", "can"]:
		var board: Button = _find_choice(screen, word)
		_check(board != null and board.disabled, "signboard '%s' locks after answering" % word)

	# Further taps cannot submit the same question twice.
	await _click_choice(screen, "we")
	await _click_choice(screen, "they")
	_check(int(screen.get("submission_count")) == 1, "multiple taps cannot resubmit one item")
	_check(int(screen.get("score")) == 0, "locked taps cannot change the score")
	_check(int(screen.get("incorrect")) == 1, "locked taps cannot recount the miss")

	# NEXT advances to item 2, which speaks its own target and hides NEXT again.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 1, "NEXT advances to item 2")
	_check(_text_of(screen, "ProgressLabel") == "2 / 20", "progress reads 2 / 20")
	_check(_choice_texts(screen) == ["help", "are", "can"], "item 2 signboards show help / are / can")
	_check(str(screen.get("last_audio_request")) == "can", "item 2 target word is spoken on load")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT hides again on the new item")

	# Correct answer on item 2: scored, and the selected word is read aloud.
	await _click_choice(screen, "can")
	_check(int(screen.get("score")) == 1, "a correct answer scores one point")
	_check(int(screen.get("incorrect")) == 1, "a correct answer leaves the miss count alone")
	_check(str(screen.get("last_audio_request")) == "can", "the selected correct word is read aloud")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("correct") != -1, "correct feedback is shown")
	_check(_text_of(screen, "ScoreLabel").begins_with("1"), "score indicator shows 1 correct")
	await _free_screen(screen)


func _answer_current_correctly(screen: Control) -> bool:
	var items: Array = screen.get("items") as Array
	var idx: int = int(screen.get("item_index"))
	if idx < 0 or idx >= items.size():
		return false
	var answer: String = str((items[idx] as Dictionary).get("answer", ""))
	return await _click_choice(screen, answer)


func _test_completion_and_save() -> void:
	_reset_player()
	# A finished LEARN step must survive an EXPLORE run untouched.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 wrong, everything else right: final score 19 / 20.
	await _click_choice(screen, "they")
	for item_number: int in range(2, TOTAL + 1):
		await _click_named(screen, "NextButton")
		_check(_text_of(screen, "ProgressLabel") == "%d / 20" % item_number,
			"progress reads %d / 20" % item_number)
		var ok: bool = await _answer_current_correctly(screen)
		_check(ok, "item %d correct signboard tapped" % item_number)

	# Completion happens only after item 20 is answered AND finished.
	_check(bool(screen.get("completed")) == false, "not complete before item 20 is finished")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible and next.text == "FINISH", "item 20 offers FINISH after answering")
	await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "completed after item 20")
	_check(int(screen.get("score")) == 19, "final score is 19 with one wrong answer")
	_check(int(screen.get("incorrect")) == 1, "final incorrect total is 1")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionActivityTitle").find("Helpful Farm Mission") != -1, "completion shows the activity title")
	_check(_text_of(screen, "CompletionProgress") == "20 / 20", "completion progress reads 20 / 20")
	_check(_text_of(screen, "CompletionScore").find("19 / 20") != -1, "completion shows the final score")
	_check(_text_of(screen, "CompletionCorrect").find("19") != -1, "completion shows the correct total")
	_check(_text_of(screen, "CompletionIncorrect").find("1") != -1, "completion shows the incorrect total")
	_check(screen.find_child("BackToFarmButton", true, false) != null, "BACK TO FARM return action exists")
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN action exists")

	# Save/progression integration: step2 recorded, nothing unlocked or completed beyond it.
	_check(GameState.word_trail_step_completed("farm", "step2"), "step2 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(rec.get("correct", 0)) == 19, "step2 stored correct is 19")
	_check(int(rec.get("total", 0)) == 20, "step2 stored total is 20")
	_check(int(rec.get("attempts", 0)) >= 1, "step2 attempts recorded")
	_check(GameState.stars == stars_before, "EXPLORE awards no stars")
	_check(not GameState.is_mission_completed("farm"), "EXPLORE does not complete the Farm location")
	_check(GameState.word_trail_step_completed("farm", "step1"), "the earlier LEARN record is untouched")
	var step1: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(step1.get("correct", 0)) == 20 and int(step1.get("total", 0)) == 20, "LEARN record keeps its 20 / 20")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	for item_number: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "perfect run completes")
	_check(int(screen.get("score")) == 20, "perfect run scores 20")
	var rec1: Dictionary = GameState.word_trail_step("farm", "step2")
	var attempts1: int = int(rec1.get("attempts", 0))

	# PRACTICE AGAIN resets the run without erasing the stored best.
	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets the score")
	_check(int(screen.get("incorrect")) == 0, "replay resets the miss count")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "replay progress restarts at 1 / 20")

	for item_number: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	var rec2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(rec2.get("correct", 0)) == 20, "best stored score stays 20 after replay")
	_check(int(rec2.get("attempts", 0)) >= attempts1 + 1, "replay increments stored attempts")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480), Vector2(800, 600)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()
		for node_name: String in ["IntroSessionLabel", "StartButton", "ProgressLabel", "ScoreLabel", "HomeButton"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists on the intro" % [int(res.x), int(res.y), node_name])
		await _click_named(screen, "StartButton")
		for node_name: String in ["SpeakerButton", "NextButton", "BoardPrompt"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists in play" % [int(res.x), int(res.y), node_name])
		_check(_choice_texts(screen).size() == 3,
			"%dx%d: three signboard choices are shown" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
