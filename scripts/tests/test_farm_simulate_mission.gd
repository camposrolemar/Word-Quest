extends Node
## Headless regression checks for FARM / Activity 3 - SIMULATE: The Helpful Farm Mission.
##
## Verifies the exact client 20-item sequence (11 find_sentence + 9 fill_blank), both
## mechanics (complete sentence vs visible blank), verbatim choice order and answers
## (including capitalised We/They), one-submission locking, completed-sentence display
## and read-aloud in both outcomes, speaker replay, NEXT gating, progress 1/20 -> 20/20,
## and that completion records step3 through GameState without touching LEARN/EXPLORE.

const SCREEN_SCENE: String = "res://scenes/ui/FarmSimulateMission.tscn"
const TOTAL: int = 20

## The exact supplied assessment: kind, sentence, choices in presentation order,
## answer, and the correctly completed sentence.
const EXPECTED: Array = [
	{"kind": "find_sentence", "sentence": "They are ready to help.", "choices": ["are", "they", "help"], "answer": "they", "completed": "They are ready to help."},
	{"kind": "find_sentence", "sentence": "They are ready to help.", "choices": ["they", "help", "are"], "answer": "are", "completed": "They are ready to help."},
	{"kind": "find_sentence", "sentence": "They are ready to help.", "choices": ["help", "they", "are"], "answer": "help", "completed": "They are ready to help."},
	{"kind": "fill_blank", "sentence": "We ___ help.", "choices": ["can", "they", "are"], "answer": "can", "completed": "We can help."},
	{"kind": "fill_blank", "sentence": "___ can help.", "choices": ["are", "We", "they"], "answer": "We", "completed": "We can help."},
	{"kind": "fill_blank", "sentence": "They ___ plant seeds.", "choices": ["help", "are", "can"], "answer": "can", "completed": "They can plant seeds."},
	{"kind": "find_sentence", "sentence": "We can water the plants.", "choices": ["can", "we", "help"], "answer": "we", "completed": "We can water the plants."},
	{"kind": "find_sentence", "sentence": "We can water the plants.", "choices": ["they", "are", "can"], "answer": "can", "completed": "We can water the plants."},
	{"kind": "find_sentence", "sentence": "We can water the plants.", "choices": ["help", "we", "they"], "answer": "we", "completed": "We can water the plants."},
	{"kind": "fill_blank", "sentence": "They ___ busy on the farm.", "choices": ["can", "are", "we"], "answer": "are", "completed": "They are busy on the farm."},
	{"kind": "find_sentence", "sentence": "They help the farmer.", "choices": ["they", "help", "are"], "answer": "help", "completed": "They help the farmer."},
	{"kind": "fill_blank", "sentence": "We ___ the farmer.", "choices": ["help", "are", "they"], "answer": "help", "completed": "We help the farmer."},
	{"kind": "find_sentence", "sentence": "They are carrying baskets.", "choices": ["are", "help", "they"], "answer": "they", "completed": "They are carrying baskets."},
	{"kind": "find_sentence", "sentence": "They are carrying baskets.", "choices": ["they", "are", "can"], "answer": "are", "completed": "They are carrying baskets."},
	{"kind": "fill_blank", "sentence": "We ___ ready to work.", "choices": ["help", "are", "can"], "answer": "are", "completed": "We are ready to work."},
	{"kind": "fill_blank", "sentence": "We ___ gather the crops.", "choices": ["can", "they", "are"], "answer": "can", "completed": "We can gather the crops."},
	{"kind": "find_sentence", "sentence": "They can plant vegetables.", "choices": ["they", "help", "we"], "answer": "they", "completed": "They can plant vegetables."},
	{"kind": "find_sentence", "sentence": "They can plant vegetables.", "choices": ["are", "can", "help"], "answer": "can", "completed": "They can plant vegetables."},
	{"kind": "fill_blank", "sentence": "The farm workers ___ helpful.", "choices": ["can", "we", "are"], "answer": "are", "completed": "The farm workers are helpful."},
	{"kind": "fill_blank", "sentence": "___ can help on the farm.", "choices": ["They", "Are", "Help"], "answer": "They", "completed": "They can help on the farm."},
]

var _errors: Array[String] = []
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_farm_simulate_mission")
	FarmSimulateMission.suppress_navigation = true
	GameState.reset_progress()
	GameState.set_profile("Tester", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_mechanics_flow()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	FarmSimulateMission.suppress_navigation = false
	if not _save.finish():
		_errors.append("save guard: inherited save changed during run")
	if _errors.is_empty():
		print("RESULT: PASS - Farm SIMULATE mission delivers both mechanics across the exact 20 items.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Farm SIMULATE mission error(s)." % _errors.size())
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
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE), "Farm SIMULATE registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE), "Farm SIMULATE registered in SELF_NAVIGATING_SCREENS")
	var session: Node = load("res://scenes/ui/WordTrailSession.tscn").instantiate()
	_check(session.has_method("_open_farm_simulate"), "WordTrailSession has farm step3 route method")
	_check(str(session.get("FARM_SIMULATE_SCENE")) == SCREEN_SCENE, "WordTrailSession FARM_SIMULATE_SCENE points at the new screen")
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


func _sentence_text(screen: Node) -> String:
	var tokens: Node = screen.find_child("SentenceTokens", true, false)
	if tokens == null:
		return ""
	var out: String = ""
	for child: Node in tokens.get_children():
		if child is Label:
			out += (child as Label).text
	return out.strip_edges()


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

	# Introduction and discussion: session/step/title, discussion with separate vocab
	# and target words, example sentences, Think and Answer, eight instructions.
	_check(_text_of(screen, "IntroSessionLabel") == "SESSION 6: FARM", "intro shows SESSION 6: FARM")
	_check(_text_of(screen, "IntroStepLabel").find("STEP 3") != -1, "intro shows STEP 3")
	_check(_text_of(screen, "IntroTitleLabel").find("Helpful Farm Mission") != -1, "intro shows the mission title")
	var discussion: String = _text_of(screen, "DiscussionText")
	_check(discussion.find("helping in the community") != -1, "discussion text about helping is present")
	_check(discussion.find("farm, crops, basket, and workers") != -1, "discussion names the farm vocabulary")
	for vocab_word: String in ["farm", "crops", "basket", "workers"]:
		_check(screen.find_child("FarmVocab_%s" % vocab_word, true, false) != null,
			"farm vocab chip '%s' exists" % vocab_word)
	for target_word: String in ["we", "can", "help", "they", "are"]:
		_check(screen.find_child("TargetWord_%s" % target_word, true, false) != null,
			"target word chip '%s' exists" % target_word)
	_check(_text_of(screen, "ExampleSentence1") == "They are ready to help.", "example sentence 1 shown")
	_check(_text_of(screen, "ExampleSentence2") == "We can help.", "example sentence 2 shown")
	_check(_text_of(screen, "ThinkQuestion1").find("Who is helping on the farm?") != -1, "Think and Answer question 1 present")
	_check(_text_of(screen, "ThinkQuestion2").find("What can the people do to help?") != -1, "Think and Answer question 2 present")
	_check(_text_of(screen, "InstructionText1").find("They are ready to help") != -1, "instruction 1 shown")
	_check(_text_of(screen, "InstructionText8").find("try again") != -1, "instruction 8 shown")
	_check(_text_of(screen, "StartButton") == "START SIMULATION", "START SIMULATION button exists")
	_check(bool(screen.get("started")) == false, "activity has not started before START")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "intro progress reads 0 / 20")

	# Exact content loaded from the session data, both kinds interleaved.
	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	var find_count: int = 0
	var fill_count: int = 0
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("kind", "")) == str(exp.get("kind", "")), "item %d kind" % (i + 1))
		_check(str(item.get("sentence", "")) == str(exp.get("sentence", "")), "item %d sentence preserved" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("answer", "")), "item %d answer key (case-exact)" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])), "item %d choices keep the exact supplied order and case" % (i + 1))
		var answer_in_choices: bool = false
		for choice: Variant in choices:
			if str(choice).strip_edges().to_lower() == str(exp.get("answer", "")).strip_edges().to_lower():
				answer_in_choices = true
		_check(answer_in_choices, "item %d answer is among its choices" % (i + 1))
		if str(item.get("kind", "")) == "find_sentence":
			find_count += 1
			_check(not str(item.get("sentence", "")).contains("___"), "item %d find sentence is complete (no blank)" % (i + 1))
			_check(str(item.get("sentence", "")).to_lower().contains(str(exp.get("answer", "")).to_lower()),
				"item %d target word occurs in its sentence" % (i + 1))
		else:
			fill_count += 1
			_check(str(item.get("sentence", "")).contains("___"), "item %d fill sentence shows a blank" % (i + 1))
	_check(find_count == 11, "11 find-the-word items (got %d)" % find_count)
	_check(fill_count == 9, "9 complete-the-sentence items (got %d)" % fill_count)
	await _free_screen(screen)


func _test_mechanics_flow() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 (find_sentence): complete sentence, find prompt, spoken sentence, no NEXT.
	_check(bool(screen.get("started")), "START SIMULATION begins the activity")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_text_of(screen, "BoardPrompt").find("Find the word") != -1
		and _text_of(screen, "BoardPrompt").find("they") != -1, "find prompt names the target word")
	_check(_choice_texts(screen) == ["are", "they", "help"], "item 1 choices are / they / help")
	_check(_sentence_text(screen) == "They are ready to help.", "item 1 shows the complete sentence")
	_check(screen.find_child("BlankToken", true, false) == null, "item 1 has no blank")
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "item 1 sentence is spoken on load")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT is unavailable before an answer is submitted")
	var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
	_check(speaker != null and not speaker.disabled, "speaker replay is available before answering")
	_check(screen.find_child("FarmPicture", true, false) != null, "farm picture is visible in play")
	_check(str((screen.find_child("FarmPicture", true, false)).get("kind")) == "garden_helpers",
		"farm picture shows the garden helpers scene")

	# Speaker replay re-reads the prompt sentence.
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("speaker_press_count")) == 1, "speaker replay counts one press")
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "speaker replay speaks the sentence again")

	# Wrong tap on item 1: no score, correct sentence shown and read, boards lock.
	await _click_choice(screen, "are")
	_check(bool(screen.get("answered")), "a tap answers the item")
	_check(int(screen.get("score")) == 0, "a wrong answer is not scored as correct")
	_check(int(screen.get("incorrect")) == 1, "a wrong answer counts as incorrect")
	_check(str(screen.get("displayed_sentence")) == "They are ready to help.", "correct sentence is shown after a wrong tap")
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "correct sentence is read aloud after a wrong tap")
	var feedback: String = _text_of(screen, "FeedbackLabel")
	_check(feedback.find("are") != -1 and feedback.find("they") != -1, "wrong feedback names the tap and the target word")
	_check(screen.find_child("TargetToken0", true, false) != null, "target token is highlighted after answering")
	for word: String in ["are", "they", "help"]:
		var board: Button = _find_choice(screen, word)
		_check(board != null and board.disabled, "choice '%s' locks after answering" % word)

	# Further taps cannot submit the same question twice (speaker replay still works).
	await _click_choice(screen, "they")
	_check(int(screen.get("submission_count")) == 1, "multiple taps cannot resubmit one item")
	_check(int(screen.get("score")) == 0, "locked taps cannot change the score")
	speaker = screen.find_child("SpeakerButton", true, false) as Button
	if speaker != null:
		speaker.pressed.emit()
		await get_tree().process_frame
	_check(str(screen.get("last_audio_request")) == "They are ready to help.", "speaker replay after answering reads the correct sentence")

	# Items 2-3 correct (find), then item 4 (fill_blank) shows a blank.
	await _click_named(screen, "NextButton")
	_check(_text_of(screen, "BoardPrompt").find("are") != -1, "item 2 prompt asks for are")
	await _click_choice(screen, "are")
	_check(int(screen.get("score")) == 1, "correct find answer scores")
	await _click_named(screen, "NextButton")
	await _click_choice(screen, "help")
	_check(int(screen.get("score")) == 2, "item 3 correct find answer scores")
	await _click_named(screen, "NextButton")

	_check(int(screen.get("item_index")) == 3, "advanced to item 4")
	_check(_text_of(screen, "ProgressLabel") == "4 / 20", "progress reads 4 / 20")
	_check(_text_of(screen, "BoardPrompt").find("complete the sentence") != -1, "fill prompt asks to complete the sentence")
	_check(_choice_texts(screen) == ["can", "they", "are"], "item 4 choices can / they / are")
	_check(screen.find_child("BlankToken", true, false) != null, "item 4 shows a visible blank")
	_check(_sentence_text(screen).contains("_____"), "item 4 blank is rendered in the sentence")
	_check(str(screen.get("last_audio_request")) == "We ___ help.", "item 4 prompt sentence is spoken on load")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT hides again on the fill item")

	# Correct fill: blank replaced by the chosen word, completed sentence read aloud.
	await _click_choice(screen, "can")
	_check(int(screen.get("score")) == 3, "correct fill answer scores")
	_check(str(screen.get("displayed_sentence")) == "We can help.", "selected word is inserted into the sentence")
	_check(_sentence_text(screen) == "We can help.", "completed sentence is displayed")
	_check(screen.find_child("BlankToken", true, false) == null, "blank is replaced after answering")
	_check(screen.find_child("TargetToken1", true, false) != null, "inserted word is highlighted")
	_check(str(screen.get("last_audio_request")) == "We can help.", "completed sentence is read aloud")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("correct") != -1, "correct feedback is shown")

	# Item 5: capitalised choice We completes the sentence with its case preserved.
	await _click_named(screen, "NextButton")
	await _click_choice(screen, "We")
	_check(int(screen.get("score")) == 4, "capitalised We answer scores (case-insensitive identity)")
	_check(str(screen.get("displayed_sentence")) == "We can help.", "capitalised We is inserted with its case")

	# Item 6 wrong fill: correct completed sentence shown and read, no score.
	await _click_named(screen, "NextButton")
	await _click_choice(screen, "help")
	_check(int(screen.get("score")) == 4, "wrong fill answer does not score")
	_check(int(screen.get("incorrect")) == 2, "wrong fill answer counts as incorrect")
	_check(str(screen.get("displayed_sentence")) == "They can plant seeds.", "correct completed sentence is shown after a wrong fill")
	_check(str(screen.get("last_audio_request")) == "They can plant seeds.", "correct completed sentence is read aloud after a wrong fill")
	_check(_text_of(screen, "FeedbackLabel").find("They can plant seeds.") != -1, "wrong feedback shows the correct sentence")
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
	# Earlier Farm steps must survive a SIMULATE run untouched.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("farm", "step2", 19, 20, ["we"])
	var stars_before: int = GameState.stars

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	# Item 1 wrong (are instead of they), everything else right: final score 19 / 20.
	await _click_choice(screen, "are")
	for item_number: int in range(2, TOTAL + 1):
		await _click_named(screen, "NextButton")
		_check(_text_of(screen, "ProgressLabel") == "%d / 20" % item_number,
			"progress reads %d / 20" % item_number)
		var ok: bool = await _answer_current_correctly(screen)
		_check(ok, "item %d correct choice tapped" % item_number)

	_check(bool(screen.get("completed")) == false, "not complete before item 20 is finished")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible and next.text == "FINISH", "item 20 offers FINISH after answering")
	await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "completed after item 20")
	_check(int(screen.get("score")) == 19, "final score is 19 with one wrong answer")
	_check(int(screen.get("incorrect")) == 1, "final incorrect total is 1")
	_check(screen.find_child("CompletionPanel", true, false) != null, "completion panel is shown")
	_check(_text_of(screen, "CompletionTitle").find("SIMULATION COMPLETED!") != -1, "completion title")
	_check(_text_of(screen, "CompletionActivityTitle").find("Helpful Farm Mission") != -1, "completion shows the activity title")
	_check(_text_of(screen, "CompletionProgress") == "20 / 20", "completion progress reads 20 / 20")
	_check(_text_of(screen, "CompletionScore").find("19 / 20") != -1, "completion shows the final score")
	_check(_text_of(screen, "CompletionCorrect").find("19") != -1, "completion shows the correct total")
	_check(_text_of(screen, "CompletionIncorrect").find("1") != -1, "completion shows the incorrect total")
	_check(_text_of(screen, "CompletionPractice").find("they") != -1, "completion lists the word to practice")
	_check(screen.find_child("BackToFarmButton", true, false) != null, "BACK TO FARM return action exists")
	_check(screen.find_child("PracticeAgainButton", true, false) != null, "PRACTICE AGAIN action exists")

	# Save/progression integration: step3 recorded, nothing else changed.
	_check(GameState.word_trail_step_completed("farm", "step3"), "step3 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("farm", "step3")
	_check(int(rec.get("correct", 0)) == 19, "step3 stored correct is 19")
	_check(int(rec.get("total", 0)) == 20, "step3 stored total is 20")
	_check(int(rec.get("attempts", 0)) >= 1, "step3 attempts recorded")
	var missed_stored: Array = rec.get("missed", []) as Array
	_check(missed_stored.has("they"), "step3 stored missed names the wrong target word")
	_check(GameState.stars == stars_before, "SIMULATE awards no stars")
	_check(not GameState.is_mission_completed("farm"), "SIMULATE does not complete the Farm location")
	var step1: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(step1.get("correct", 0)) == 20 and int(step1.get("total", 0)) == 20, "LEARN record keeps its 20 / 20")
	var step2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(step2.get("correct", 0)) == 19 and int(step2.get("total", 0)) == 20, "EXPLORE record keeps its 19 / 20")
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
	var rec1_sim: Dictionary = GameState.word_trail_step("farm", "step3")
	_check(int(rec1_sim.get("correct", 0)) == 20, "step3 stored 20 on the perfect run")
	_check(int(rec1.get("correct", 0)) == 0, "SIMULATE run leaves step2 untouched")
	var attempts1: int = int(rec1_sim.get("attempts", 0))

	await _click_named(screen, "PracticeAgainButton")
	_check(bool(screen.get("completed")) == false, "replay clears completion")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(int(screen.get("score")) == 0, "replay resets the score")
	_check(int(screen.get("incorrect")) == 0, "replay resets the miss count")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "replay progress restarts at 1 / 20")

	for item_number: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	var rec2: Dictionary = GameState.word_trail_step("farm", "step3")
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
		for node_name: String in ["IntroSessionLabel", "StartButton", "ProgressLabel", "ScoreLabel",
				"HomeButton", "DiscussionText", "ThinkQuestion1", "ExampleSentence1"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists on the intro" % [int(res.x), int(res.y), node_name])
		await _click_named(screen, "StartButton")
		for node_name: String in ["SpeakerButton", "NextButton", "BoardPrompt", "SentenceTokens",
				"FarmPictureFrame", "FarmPicture", "InstructionsPanel"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists in play" % [int(res.x), int(res.y), node_name])
		_check(_choice_texts(screen).size() == 3,
			"%dx%d: three choices are shown" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var choice: Button = _find_choice(screen, "are")
		if choice != null:
			_check(choice.custom_minimum_size.x >= 88.0 and choice.custom_minimum_size.y >= 88.0,
				"%dx%d: choice buttons meet the 88px touch target" % [int(res.x), int(res.y)])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
