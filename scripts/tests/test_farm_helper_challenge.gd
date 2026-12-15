extends Node
## Headless regression checks for FARM / Activity 4 - PLAY: The Farm Helper Challenge.
##
## Verifies the exact supplied 20-item assessment (kind, sentence, choice order and
## answer key), the three mechanics, first-try seed awards, gentle retry on a wrong
## tap, missed-word collection, the REVIEW MISSED WORDS round (re-present, clear only
## on a correct answer, no duplicate seeds), completion, and that step4 records through
## GameState while LEARN/EXPLORE/SIMULATE keep their own records untouched.

const SCREEN_SCENE: String = "res://scenes/ui/FarmHelperChallenge.tscn"
const SCREEN_SCRIPT: String = "res://scripts/ui/farm_helper_challenge.gd"
const HUB_SCENE: String = "res://scenes/ui/WordTrailSession.tscn"
const TOTAL: int = 20

## The exact supplied assessment in presentation order. `word` is what the prompt
## asks for; `answer` is what the screen scores.
const EXPECTED: Array = [
	{"kind": "listen_choice", "word": "we", "sentence": "", "choices": ["they", "we", "are"], "answer": "we"},
	{"kind": "listen_choice", "word": "can", "sentence": "", "choices": ["help", "can", "we"], "answer": "can"},
	{"kind": "listen_choice", "word": "help", "sentence": "", "choices": ["are", "they", "help"], "answer": "help"},
	{"kind": "listen_choice", "word": "they", "sentence": "", "choices": ["they", "can", "we"], "answer": "they"},
	{"kind": "listen_choice", "word": "are", "sentence": "", "choices": ["help", "are", "they"], "answer": "are"},
	{"kind": "find_sentence", "word": "we", "sentence": "We can help.", "choices": ["can", "help", "we"], "answer": "we"},
	{"kind": "find_sentence", "word": "can", "sentence": "We can plant seeds.", "choices": ["we", "can", "are"], "answer": "can"},
	{"kind": "find_sentence", "word": "help", "sentence": "They help the farmer.", "choices": ["they", "help", "are"], "answer": "help"},
	{"kind": "find_sentence", "word": "they", "sentence": "They are working.", "choices": ["are", "they", "can"], "answer": "they"},
	{"kind": "find_sentence", "word": "are", "sentence": "They are ready.", "choices": ["they", "help", "are"], "answer": "are"},
	{"kind": "fill_blank", "word": "can", "sentence": "We ___ help.", "choices": ["can", "they", "are"], "answer": "can"},
	{"kind": "fill_blank", "word": "We", "sentence": "___ can plant seeds.", "choices": ["Help", "We", "Are"], "answer": "We"},
	{"kind": "fill_blank", "word": "help", "sentence": "They ___ the crops.", "choices": ["can", "help", "we"], "answer": "help"},
	{"kind": "fill_blank", "word": "They", "sentence": "___ are carrying baskets.", "choices": ["They", "Can", "Help"], "answer": "They"},
	{"kind": "fill_blank", "word": "are", "sentence": "We ___ ready to work.", "choices": ["help", "are", "they"], "answer": "are"},
	{"kind": "fill_blank", "word": "can", "sentence": "They ___ water the plants.", "choices": ["are", "can", "we"], "answer": "can"},
	{"kind": "find_sentence", "word": "help", "sentence": "We can help the farmer.", "choices": ["we", "help", "can"], "answer": "help"},
	{"kind": "find_sentence", "word": "are", "sentence": "They are picking vegetables.", "choices": ["they", "are", "help"], "answer": "are"},
	{"kind": "fill_blank", "word": "They", "sentence": "___ can help on the farm.", "choices": ["They", "Are", "Can"], "answer": "They"},
	{"kind": "fill_blank", "word": "can", "sentence": "We ___ gather the crops.", "choices": ["are", "they", "can"], "answer": "can"},
]

var _errors: Array[String] = []
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_farm_helper_challenge")
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	_test_route_wiring()
	await _test_intro_and_content()
	await _test_retry_and_review()
	await _test_completion_and_save()
	await _test_replay_reset()
	await _test_responsive()

	if not _save.finish():
		_errors.append("the isolated save directory was not handed back cleanly")
	if _errors.is_empty():
		print("RESULT: PASS - Farm Helper Challenge runs the exact 20 items with seeds and missed-word review.")
		get_tree().quit(0)
	else:
		for err: String in _errors:
			print("   FAIL %s" % err)
		print("RESULT: FAIL - %d Farm Helper Challenge error(s)." % _errors.size())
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


func _find_choice(screen: Node, word: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with("Choice_") \
				and button.text.strip_edges().to_lower() == word.strip_edges().to_lower():
			return button
	return null


func _click_choice(screen: Node, word: String) -> bool:
	var button: Button = _find_choice(screen, word)
	if button == null:
		return false
	button.pressed.emit()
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


func _reset_player() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")


func _current_answer(screen: Node) -> String:
	var items: Array = screen.get("items") as Array
	var index: int = int(screen.get("item_index"))
	if index < 0 or index >= items.size():
		return ""
	return str((items[index] as Dictionary).get("answer", ""))


func _answer_current_correctly(screen: Node) -> bool:
	var answer: String = _current_answer(screen)
	if answer.is_empty():
		return false
	return await _click_choice(screen, answer)


func _test_route_wiring() -> void:
	_check(ActivityOverlay3D.HOSTED_SCREENS.has(SCREEN_SCENE),
		"Farm PLAY registered in HOSTED_SCREENS")
	_check(ActivityOverlay3D.SELF_NAVIGATING_SCREENS.has(SCREEN_SCENE),
		"Farm PLAY registered in SELF_NAVIGATING_SCREENS")
	_check(ResourceLoader.exists(SCREEN_SCENE), "Farm PLAY scene file exists")
	var session: Node = load(HUB_SCENE).instantiate()
	_check(session.has_method("_open_farm_play"), "WordTrailSession has the farm step4 route method")
	_check(str(session.get("FARM_PLAY_SCENE")) == SCREEN_SCENE,
		"WordTrailSession FARM_PLAY_SCENE points at the new screen")
	session.free()


func _test_intro_and_content() -> void:
	_reset_player()
	var screen: Control = await _make_screen()

	_check(not bool(screen.get("started")), "the activity has not started before START")
	_check(_text_of(screen, "ProgressLabel") == "0 / 20", "intro progress reads 0 / 20")
	_check(_text_of(screen, "IntroSessionLabel") == "SESSION 6: FARM", "intro shows SESSION 6: FARM")
	_check(_text_of(screen, "IntroStepLabel").find("STEP 4") != -1, "intro shows STEP 4")
	_check(_text_of(screen, "IntroTitleLabel").find("Helpful Farm Mission") != -1,
		"intro shows the mission title")
	_check(_text_of(screen, "IntroSubtitleLabel").find("Farm Helper Challenge") != -1,
		"intro names the Farm Helper Challenge")
	_check(_text_of(screen, "StartButton") == "START CHALLENGE", "START CHALLENGE button exists")
	_check(_text_of(screen, "InstructionText1").find("Tap the Word") != -1, "instruction 1 shown")
	_check(_text_of(screen, "InstructionText2").find("Find the Word") != -1, "instruction 2 shown")
	_check(_text_of(screen, "InstructionText3").find("Complete the Sentence") != -1, "instruction 3 shown")
	_check(_text_of(screen, "InstructionText4").find("seed icon") != -1, "instruction 4 mentions seeds")
	_check(_text_of(screen, "InstructionText5").find("Review Missed Words") != -1, "instruction 5 shown")
	_check(_text_of(screen, "InstructionText6").find("finish all the challenges") != -1, "instruction 6 shown")
	for word: String in ["we", "can", "help", "they", "are"]:
		_check(screen.find_child("TargetWord_%s" % word, true, false) != null,
			"target word chip '%s' exists" % word)
	_check(_text_of(screen, "ChallengeText").find("collect seed icons") != -1, "challenge text present")
	_check(_text_of(screen, "RememberText").find("we, can, help, they, and are") != -1,
		"remember text names the five words")

	var loaded: Array = screen.get("items") as Array
	_check(loaded.size() == TOTAL, "exactly 20 items loaded (got %d)" % loaded.size())
	for i: int in mini(loaded.size(), TOTAL):
		var item: Dictionary = loaded[i] as Dictionary
		var exp: Dictionary = EXPECTED[i] as Dictionary
		var choices: Array = item.get("choices", []) as Array
		_check(str(item.get("kind", "")) == str(exp.get("kind", "")), "item %d kind" % (i + 1))
		_check(str(item.get("sentence", "")) == str(exp.get("sentence", "")),
			"item %d sentence preserved" % (i + 1))
		_check(str(item.get("answer", "")) == str(exp.get("answer", "")),
			"item %d answer key (case-exact)" % (i + 1))
		_check(str(item.get("word", "")) == str(exp.get("word", "")),
			"item %d target word" % (i + 1))
		_check(choices.size() == 3, "item %d has exactly three choices" % (i + 1))
		_check(str(choices) == str(exp.get("choices", [])),
			"item %d choices keep the supplied order and case" % (i + 1))
		var answer_in_choices: bool = false
		for choice: Variant in choices:
			if str(choice).strip_edges().to_lower() == str(exp.get("answer", "")).strip_edges().to_lower():
				answer_in_choices = true
		_check(answer_in_choices, "item %d answer is among its choices" % (i + 1))
		if str(exp.get("kind", "")) == "find_sentence":
			_check(str(item.get("sentence", "")).to_lower().contains(
				str(exp.get("answer", "")).to_lower()),
				"item %d target occurs in its sentence" % (i + 1))
	await _free_screen(screen)


func _test_retry_and_review() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")

	_check(bool(screen.get("started")), "START begins the challenge")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "progress starts at 1 / 20")
	_check(_text_of(screen, "BoardPrompt").find("Tap the word") != -1
		and _text_of(screen, "BoardPrompt").find("we") != -1, "item 1 asks for we")
	_check(_choice_texts(screen) == ["they", "we", "are"], "item 1 choices are they / we / are")
	_check(_text_of(screen, "WordDisplay") == "we", "item 1 shows the requested word")
	_check(screen.find_child("Avatar", true, false) != null,
		"the real player avatar guides the challenge")
	var next: Button = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT is unavailable before a correct answer")

	# Wrong tap on item 1: gentle retry, no seed, no revealed answer.
	await _click_choice(screen, "they")
	_check(not bool(screen.get("answered")), "a wrong tap keeps the item open")
	_check(int(screen.get("seeds")) == 0, "a wrong tap earns no seed")
	_check(int(screen.get("incorrect")) == 1, "a wrong tap counts one incorrect item")
	var missed_items: Array = screen.get("missed_items") as Array
	_check(missed_items.has(0), "the missed challenge is queued for review")
	var missed: Array = screen.get("missed") as Array
	_check(missed.has("we"), "the missed target word is remembered")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and not next.visible, "NEXT stays hidden after a wrong tap")
	_check(_text_of(screen, "FeedbackLabel").to_lower().find("try again") != -1,
		"wrong feedback invites another try")
	var wrong_button: Button = _find_choice(screen, "they")
	_check(wrong_button != null and wrong_button.disabled, "the wrong card locks")
	_check(_find_choice(screen, "we") != null and not (_find_choice(screen, "we") as Button).disabled,
		"the other cards stay tappable")
	_check(_sentence_text(screen) == "we", "the requested word is still shown, not the answer set")

	# Correct on the retry: completes the item but earns no seed.
	await _click_choice(screen, "we")
	_check(bool(screen.get("answered")), "the retry can complete the item")
	_check(int(screen.get("seeds")) == 0, "a retry earns no seed")
	_check(int(screen.get("submission_count")) == 2, "two taps were submitted")
	next = screen.find_child("NextButton", true, false) as Button
	_check(next != null and next.visible, "NEXT appears once the item is correct")
	await _click_choice(screen, "we")
	_check(int(screen.get("seeds")) == 0, "a duplicate tap cannot award a seed")
	_check(int(screen.get("submission_count")) == 2, "a locked item cannot resubmit")

	# Item 2 first try: one seed.
	await _click_named(screen, "NextButton")
	_check(int(screen.get("item_index")) == 1, "advanced to item 2")
	_check(_text_of(screen, "ProgressLabel") == "2 / 20", "progress reads 2 / 20")
	await _answer_current_correctly(screen)
	_check(int(screen.get("seeds")) == 1, "a first-try answer earns one seed")
	_check(_text_of(screen, "SeedCountLabel") == "1 / 20", "the seed counter updates")
	await _click_named(screen, "NextButton")

	# Item 3 is a tap item; item 6 is the first find-the-word sentence item.
	for item_number: int in range(3, 7):
		_check(int(screen.get("item_index")) == item_number - 1,
			"on item %d" % item_number)
		if item_number == 6:
			_check(_sentence_text(screen) == "We can help.",
				"item 6 shows the supplied sentence")
			_check(_text_of(screen, "BoardPrompt").find("Find the word") != -1,
				"item 6 asks the learner to find a word")
			_check(screen.find_child("BlankToken", true, false) == null,
				"find items have no blank")
			_check(screen.find_child("TargetToken0", true, false) == null,
				"the target is not highlighted before answering")
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")

	# Items 7-10 finish the find-the-word block; item 11 is the first fill item.
	for item_number: int in range(7, 11):
		_check(int(screen.get("item_index")) == item_number - 1,
			"on item %d" % item_number)
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")

	# Item 11 is the first complete-the-sentence item.
	_check(int(screen.get("item_index")) == 10, "on item 11")
	_check(_text_of(screen, "BoardPrompt").find("Complete the sentence") != -1,
		"item 11 asks to complete the sentence")
	_check(screen.find_child("BlankToken", true, false) != null,
		"item 11 shows a visible blank")
	_check(_sentence_text(screen).contains("_____"), "the blank is rendered in the sentence")
	await _click_choice(screen, "can")
	_check(_sentence_text(screen) == "We can help.", "the chosen word fills the blank")
	_check(screen.find_child("BlankToken", true, false) == null, "the blank is gone after answering")
	_check(screen.find_child("TargetToken1", true, false) != null,
		"the inserted word is highlighted after a correct answer")

	# Finish the initial 20: item 1 already needed a retry, everything else is right.
	await _click_named(screen, "NextButton")
	for _i: int in range(12, TOTAL + 1):
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")

	_check(bool(screen.get("review_intro")), "the missed-word review opens after item 20")
	_check(not bool(screen.get("completed")), "the activity is not complete before the review")
	_check(_text_of(screen, "ReviewTitle").find("REVIEW MISSED WORDS") != -1,
		"the review card is shown")
	_check(screen.find_child("ReviewWord_we", true, false) != null,
		"the missed word can be practiced")
	_check(_text_of(screen, "ProgressLabel").find("REVIEW") != -1,
		"the header switches to the review round")
	_check(int(screen.get("seeds")) == 19, "19 first-try seeds were earned")

	await _click_named(screen, "ReviewStartButton")
	_check(bool(screen.get("in_review")), "the review round starts")
	_check(int(screen.get("item_index")) == 0, "the missed challenge is presented again")
	var queue: Array = screen.get("review_queue") as Array
	_check(queue.size() == 1 and int(queue[0]) == 0, "one challenge is pending in review")

	# A wrong answer in review keeps the item pending, without seeds.
	await _click_choice(screen, "are")
	_check(not bool(screen.get("answered")), "a wrong review tap keeps the item open")
	_check(int(screen.get("seeds")) == 19, "the review cannot award another seed")
	queue = screen.get("review_queue") as Array
	_check(queue.size() == 1, "the challenge stays in the review queue")

	await _click_choice(screen, "we")
	_check(bool(screen.get("answered")), "a correct review answer completes the challenge")
	_check(int(screen.get("seeds")) == 19, "the correct review answer still awards no seed")
	await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "the activity completes after the review is cleared")
	await _free_screen(screen)


func _test_completion_and_save() -> void:
	_reset_player()
	# Earlier Farm steps must survive a PLAY run untouched.
	GameState.record_word_trail_step("farm", "step1", 20, 20, [])
	GameState.record_word_trail_step("farm", "step2", 19, 20, ["we"])
	GameState.record_word_trail_step("farm", "step3", 18, 20, ["they"])

	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	# Item 1 wrong then right; the other 19 first try.
	await _click_choice(screen, "they")
	await _click_choice(screen, "we")
	await _click_named(screen, "NextButton")
	for _i: int in range(2, TOTAL + 1):
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	await _click_named(screen, "ReviewStartButton")
	await _answer_current_correctly(screen)
	await _click_named(screen, "NextButton")

	_check(bool(screen.get("completed")), "completed after the review")
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"the completion card is shown")
	_check(_text_of(screen, "CompletionTitle").find("GREAT JOB, FARM HELPER!") != -1,
		"completion congratulates the farm helper")
	_check(_text_of(screen, "CompletionProgress") == "20 / 20 challenges completed",
		"completion shows 20 / 20")
	_check(_text_of(screen, "CompletionSeeds").find("19 / 20") != -1,
		"completion shows the seeds collected")
	_check(_text_of(screen, "CompletionMessage").find("Keep practicing") != -1,
		"completion keeps an encouraging message")
	for word: String in ["we", "can", "help", "they", "are"]:
		_check(screen.find_child("CompletionWord_%s" % word, true, false) != null,
			"completion shows the practiced word '%s'" % word)
	_check(screen.find_child("BackToFarmButton", true, false) != null,
		"BACK TO FARM exists")

	# Progression: step4 recorded, step1-3 untouched.
	_check(GameState.word_trail_step_completed("farm", "step4"), "step4 recorded as completed")
	var rec: Dictionary = GameState.word_trail_step("farm", "step4")
	_check(int(rec.get("correct", 0)) == 19, "step4 stored correct is 19")
	_check(int(rec.get("total", 0)) == 20, "step4 stored total is 20")
	var missed_stored: Array = rec.get("missed", []) as Array
	_check(missed_stored.has("we"), "step4 stored missed names we")
	var step1: Dictionary = GameState.word_trail_step("farm", "step1")
	_check(int(step1.get("correct", 0)) == 20 and int(step1.get("total", 0)) == 20,
		"LEARN keeps its 20 / 20 record")
	var step2: Dictionary = GameState.word_trail_step("farm", "step2")
	_check(int(step2.get("correct", 0)) == 19, "EXPLORE keeps its 19 / 20 record")
	var step3: Dictionary = GameState.word_trail_step("farm", "step3")
	_check(int(step3.get("correct", 0)) == 18, "SIMULATE keeps its 18 / 20 record")
	_check(GameState.attempts_for("farm") >= 1, "the PLAY attempt is recorded")
	await _free_screen(screen)


func _test_replay_reset() -> void:
	_reset_player()
	var screen: Control = await _make_screen()
	await _click_named(screen, "StartButton")
	for _i: int in TOTAL:
		await _answer_current_correctly(screen)
		await _click_named(screen, "NextButton")
	_check(bool(screen.get("completed")), "a perfect run completes without review")
	_check(int(screen.get("seeds")) == 20, "a perfect run earns all 20 seeds")
	_check(_text_of(screen, "CompletionSeeds").find("20 / 20") != -1,
		"the perfect completion shows 20 seeds")

	await _click_named(screen, "PracticeAgainButton")
	_check(not bool(screen.get("completed")), "replay clears completion")
	_check(int(screen.get("seeds")) == 0, "replay resets seeds")
	_check(int(screen.get("item_index")) == 0, "replay resets to item 1")
	_check(not bool(screen.get("in_review")), "replay clears the review round")
	_check(_text_of(screen, "ProgressLabel") == "1 / 20", "replay progress restarts at 1 / 20")
	await _free_screen(screen)


func _test_responsive() -> void:
	var resolutions: Array[Vector2] = [Vector2(1280, 720), Vector2(1024, 600), Vector2(854, 480)]
	for res: Vector2 in resolutions:
		get_viewport().content_scale_size = Vector2i(int(res.x), int(res.y))
		await get_tree().process_frame
		await get_tree().process_frame
		_reset_player()
		var screen: Control = await _make_screen()

		for node_name: String in ["HomeButton", "ProgressLabel", "ProgressBar", "SeedCountLabel",
				"IntroPanel", "StartButton", "InstructionText1"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists on the intro" % [int(res.x), int(res.y), node_name])

		await _click_named(screen, "StartButton")
		for node_name: String in ["InstructionsPanel", "MissionBoard", "BoardPrompt",
				"SpeakerButton", "SentenceTokens", "ChoicesRow", "FeedbackLabel", "NextButton",
				"CharacterDisplay", "Avatar"]:
			_check(screen.find_child(node_name, true, false) != null,
				"%dx%d: %s exists in play" % [int(res.x), int(res.y), node_name])
		_check(_choice_texts(screen).size() == 3,
			"%dx%d: three choices are shown" % [int(res.x), int(res.y)])
		var speaker: Button = screen.find_child("SpeakerButton", true, false) as Button
		if speaker != null:
			_check(speaker.custom_minimum_size.x >= 88.0 and speaker.custom_minimum_size.y >= 88.0,
				"%dx%d: speaker meets the 88px touch target" % [int(res.x), int(res.y)])
		var choice: Button = _find_choice(screen, "we")
		if choice != null:
			_check(choice.custom_minimum_size.x >= 88.0 and choice.custom_minimum_size.y >= 88.0,
				"%dx%d: choices meet the 88px touch target" % [int(res.x), int(res.y)])
		if res == Vector2(1280, 720):
			for _i: int in 3:
				await get_tree().process_frame
			var metrics: Dictionary = screen.get("layout_metrics")
			_check(not metrics.is_empty(), "1280x720 layout metrics captured")
			_check(bool(metrics.get("fits", false)),
				"1280x720 layout fits without scrolling (content %.0f / available %.0f)" % [
					float(metrics.get("content_height", 0.0)),
					float(metrics.get("available_height", 0.0))])
		await _free_screen(screen)
	get_viewport().content_scale_size = Vector2i(1280, 720)
