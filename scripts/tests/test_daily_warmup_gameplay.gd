extends Node
## TEST-ONLY. My Daily Word Warm-Up gameplay against the client specification.
##
## WHAT THIS PROVES
##   * The shipped DAILY table is the official 10 items, in order, with the official
##     answer key, target words and the exact sentence "It is a bag.".
##   * START opens item 1 once; Part A starts the word; REPLAY plays the same word.
##   * A wrong answer allows a retry without advancing; a correct answer advances once.
##   * First-attempt results are kept separate from eventual success.
##   * Part B offers one independent button per sentence word, then the word cards.
##   * The results screen reports per-word recognition and the 4-of-5 readiness rule.
##   * PRACTICE AGAIN starts a fresh attempt without erasing the saved record.
##   * The screen stays read-only outside the official record_daily() save.
##
## WHAT THIS DOES NOT PROVE
##   Real Android rendering, touch or audible pronunciation. Runs headless with a
##   disposable save.
##
## Run:
##   Godot --headless --path C:\Maglambing-Word-Quest --quit-after 2400 \
##       res://scenes/ui/test_daily_warmup_gameplay_harness.tscn \
##       -- --test-save-dir=user://__test_saves__/daily_gameplay/local

const SCREEN: String = "res://scenes/ui/HomeWordCorner.tscn"
const TARGET_WORDS: Array = ["the", "a", "to", "is", "it"]
const ANSWER_KEY: Array = ["the", "a", "to", "is", "it", "it", "is", "a", "the", "to"]
const NAV_CAPTIONS: Array = [
	"NEXT", "TRY AGAIN", "BACK", "START", "PRACTICE AGAIN", "CONTINUE",
	"PLAY THE WORD", "REPLAY", "TURN VOICE ON",
]

var _checks: int = 0
var _failures: int = 0
var _save: TestSaveGuard = null
var _screen: Control = null


func _ready() -> void:
	Engine.max_fps = 60
	_save = TestSaveGuard.new("test_daily_warmup_gameplay")
	print("== Daily Word Warm-Up gameplay ==")
	await get_tree().process_frame
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _open_daily()
	_test_spec_data()
	await _test_intro()
	await _test_part_a_and_retry()
	await _test_part_b()
	await _test_results_and_readiness()
	await _test_practice_again()
	await _test_persistence()
	await _test_navigation_and_save()
	_report()


# --- A. the shipped specification -------------------------------------------

func _test_spec_data() -> void:
	print("")
	print("== A. Official specification data ==")
	var map: Dictionary = _screen.get_script().get_script_constant_map()
	var words: Array = map.get("TARGET_WORDS") as Array
	_check(words == TARGET_WORDS, "the five target words are exactly %s (%s)" % [
		str(TARGET_WORDS), str(words)])
	var table: Array = map.get("DAILY") as Array
	_check(table.size() == 10, "there are exactly ten official questions (%d)" % table.size())
	if table.size() != 10:
		return
	for index: int in 10:
		var item: Dictionary = table[index]
		_check(str(item["answer"]) == ANSWER_KEY[index],
			"item %d keeps the official answer '%s'" % [index + 1, ANSWER_KEY[index]])
	var kinds: Array = ["listen", "listen", "listen", "listen", "listen",
		"find", "find", "find", "cards", "cards"]
	for index: int in 10:
		_check(str((table[index] as Dictionary)["kind"]) == kinds[index],
			"item %d is a %s item" % [index + 1, kinds[index]])
	var sentences: int = 0
	for index: int in [5, 6, 7]:
		if str((table[index] as Dictionary).get("sentence", "")) == "It is a bag.":
			sentences += 1
	_check(sentences == 3, "items 6-8 use exactly 'It is a bag.' (%d)" % sentences)
	_check(str((table[8] as Dictionary)["target"]) == "the"
			and (table[8] as Dictionary)["cards"] == ["the", "a"],
		"item 9 asks for THE from the cards the / a")
	_check(str((table[9] as Dictionary)["target"]) == "to"
			and (table[9] as Dictionary)["cards"] == ["to", "is"],
		"item 10 asks for TO from the cards to / is")


# --- B. intro and START ------------------------------------------------------

func _test_intro() -> void:
	print("")
	print("== B. Intro and START ==")
	var text: String = _collect_text(_screen)
	_check(text.contains("MY DAILY WORD WARM-UP"), "the official title is shown")
	_check(text.contains("HOME - 5 MINUTES"), "the destination and duration are shown")
	_check(text.contains("the   a   to   is   it"), "the five target words are shown")
	var instructions: int = 0
	for step: int in range(1, 6):
		if _find_by_name(_screen, "IntroStep%d" % step) != null:
			instructions += 1
	_check(instructions == 5, "all five official instructions are shown (%d)" % instructions)
	for object_name: String in ["Home", "Bag", "Book", "Toy"]:
		_check(_find_by_name(_screen, "IntroPicture_%s" % object_name) != null,
			"the intro shows the '%s' household picture" % object_name)

	# Full-screen existing HOME presentation, no large cream shell behind Daily.
	_check(_find_by_name(_screen, "ActivityShell") == null,
		"the daily view has no large cream activity shell")
	var presentation: Node = _find_by_name(_screen, "HomePresentation")
	_check(presentation != null, "the existing HOME presentation backs the daily view")
	if presentation != null:
		_check(presentation.get("guide_avatar") == null,
			"no guide avatar is built for Daily")
		var viewport: SubViewport = presentation.get("backdrop_viewport") as SubViewport
		_check(viewport != null
				and int(viewport.render_target_update_mode) == SubViewport.UPDATE_DISABLED,
			"the presentation viewport is parked after rendering")
	var start: Button = _find_by_name(_screen, "StartDaily") as Button
	_check(start != null, "the intro offers START")
	_check(_find_by_name(_screen, "PlayWord") == null, "no question is shown before START")
	if start == null:
		return
	# START then a second call on the same screen: it must still be item 1.
	start.pressed.emit()
	_screen.call("_start_daily")
	await _frames(3)
	_check(int(_screen.get("_daily_index")) == 0, "START opens item 1 exactly once")
	_check(bool(_screen.get("_daily_started")), "the activity is marked as started")
	_check(_collect_text(_screen).contains("Item 1 of 10"), "the progress label reads item 1 of 10")
	var part: Label = _find_by_name(_screen, "PartHeading") as Label
	_check(part != null and part.text == "PART A - LISTEN AND CHOOSE",
		"Part A is titled and labelled")


# --- C. Part A: listen, retry, first attempt ---------------------------------

func _test_part_a_and_retry() -> void:
	print("")
	print("== C. Part A listening, retry and first attempt ==")
	var play: Button = _find_by_name(_screen, "PlayWord") as Button
	var replay: Button = _find_by_name(_screen, "ReplayWord") as Button
	_check(play != null and replay != null, "PLAY THE WORD and REPLAY exist")
	_check(_find_by_name(_screen, "PartAContextPicture") == null,
		"Part A needs no context icon: the full-screen room is the context")
	var voice_player: AudioStreamPlayer = AudioManager.get_node_or_null("VoicePlayer") as AudioStreamPlayer
	_check(voice_player != null and voice_player.stream == Session1Audio.word_stream("the"),
		"item 1 automatically speaks 'the'")
	if replay != null:
		AudioManager.stop_voice()
		replay.pressed.emit()
		await _frames(3)
		_check(voice_player != null and voice_player.stream == Session1Audio.word_stream("the"),
			"REPLAY plays the same word again")

	var choices: Array[Button] = _answer_buttons()
	_check(choices.size() == 2, "the listening item offers two choices (%d)" % choices.size())

	# Wrong first: no advance, no NEXT, retry offered.
	var wrong: Button = _first_wrong_button("the")
	_check(wrong != null, "there is a wrong choice to press")
	if wrong != null:
		wrong.pressed.emit()
		await _frames(2)
		var feedback: Label = _find_by_name(_screen, "Feedback") as Label
		_check(feedback != null and feedback.text == "Not quite. Listen again, then tap the word you hear.",
			"wrong feedback asks for a retry without naming the answer")
		_check(_find_button_text(_screen, "NEXT") == null, "a wrong answer offers no NEXT")
		var retry: Button = _find_button_text(_screen, "TRY AGAIN") as Button
		_check(retry != null, "a wrong answer offers TRY AGAIN")
		if retry != null:
			retry.pressed.emit()
			await _frames(2)
			_check(int(_screen.get("_daily_index")) == 0, "TRY AGAIN keeps the same item")

	# Correct now: item completes, but the first attempt was wrong.
	_check(_press_answer("the"), "the correct word is tappable after the retry")
	await _frames(2)
	_check(int((_screen.get("_daily_attempts") as Array)[0]) == 2, "two attempts were recorded for item 1")
	_check(not bool((_screen.get("_daily_first_attempt") as Array)[0]),
		"the first attempt stays recorded as wrong")
	_check(int(_screen.get("_daily_correct")) == 0, "the retry adds no first-attempt point")
	_check(int(_screen.get("_daily_final_correct")) == 1, "the item still counts as finished")
	_check(_find_by_name(_screen, "ReadPrompt") != null, "the learner is asked to read the word aloud")
	var next: Button = _find_button_text(_screen, "NEXT") as Button
	_check(next != null, "a correct answer offers NEXT")
	if next != null:
		# A double tap advances exactly one item.
		next.pressed.emit()
		next.pressed.emit()
		await _frames(3)
		_check(int(_screen.get("_daily_index")) == 1, "NEXT advances exactly one item")

	# Items 2-5, all correct on the first attempt.
	for index: int in range(1, 5):
		_check(_press_answer(ANSWER_KEY[index]), "item %d answers correctly" % (index + 1))
		await _frames(2)
		_check(bool((_screen.get("_daily_first_attempt") as Array)[index]),
			"item %d is recorded as a first-attempt success" % (index + 1))
		var nxt: Button = _find_button_text(_screen, "NEXT") as Button
		if nxt != null:
			nxt.pressed.emit()
			await _frames(2)


# --- D. Part B: sentence words and word cards --------------------------------

func _test_part_b() -> void:
	print("")
	print("== D. Part B sentence words and word cards ==")
	_check(int(_screen.get("_daily_index")) == 5, "item 6 follows Part A")
	_check(_find_by_name(_screen, "PartTransition") != null,
		"the Part B hand-off message is shown")
	var part: Label = _find_by_name(_screen, "PartHeading") as Label
	_check(part != null and part.text == "PART B - LOOK AND FIND", "Part B is titled")

	# One independent button per word, in the official order.
	var words: Array[String] = []
	for button: Button in _answer_buttons():
		words.append(button.text)
	_check(words == ["It", "is", "a", "bag."],
		"every sentence word is its own control, in order, with punctuation (%s)" % str(words))
	_check(_find_by_name(_screen, "BagPicture") != null,
		"the bag illustration supports the official sentence")

	# Wrong word first: the sentence stays and another word can be tried.
	var wrong: Button = _first_wrong_button("it")
	if wrong != null:
		wrong.pressed.emit()
		await _frames(2)
		_check(int(_screen.get("_daily_index")) == 5, "a wrong sentence word does not advance")
		_check(_page_overflow() <= 1.0,
			"TRY AGAIN is fully on screen without scrolling (%.0fpx over)" % _page_overflow())
		var retry: Button = _find_button_text(_screen, "TRY AGAIN") as Button
		if retry != null:
			retry.pressed.emit()
			await _frames(2)
	_check(_press_answer("it"), "tapping IT completes item 6")
	await _frames(2)
	_check(_page_overflow() <= 1.0,
		"NEXT is fully on screen without scrolling (%.0fpx over)" % _page_overflow())
	var next: Button = _find_button_text(_screen, "NEXT") as Button
	if next != null:
		next.pressed.emit()
		await _frames(2)
	for index: int in [6, 7]:
		_check(_press_answer(ANSWER_KEY[index]), "item %d answers correctly" % (index + 1))
		await _frames(2)
		var nxt: Button = _find_button_text(_screen, "NEXT") as Button
		if nxt != null:
			nxt.pressed.emit()
			await _frames(2)
	for index: int in [8, 9]:
		_check(_press_answer(ANSWER_KEY[index]), "item %d answers correctly" % (index + 1))
		await _frames(2)
		var nxt: Button = _find_button_text(_screen, "NEXT") as Button
		if nxt != null:
			nxt.pressed.emit()
			await _frames(2)


# --- E. results and readiness ------------------------------------------------

func _test_results_and_readiness() -> void:
	print("")
	print("== E. Results and readiness ==")
	var text: String = _collect_text(_screen)
	_check(text.contains("Daily Task Complete!"), "the results screen appears after item 10")
	# Items 1 and 6 were answered wrongly first, so 8 of 10 were right first time.
	_check(text.contains("First-attempt correct: 8 / 10"),
		"the first-attempt score is reported (8 of 10)")
	_check(text.contains("Completed items: 10 / 10"), "the eventual result is reported separately")
	_check(text.contains("Step 1 - LEARN: NEEDS PRACTICE"),
		"3 of 5 recognized words is NEEDS PRACTICE")
	_check(not text.contains("You are ready to begin"),
		"the READY encouragement is not shown for NEEDS PRACTICE")
	var recognized: int = _count_occurrences(text, "- Recognized")
	_check(recognized == 3, "three words are recognized (%d)" % recognized)
	_check(_count_occurrences(text, "- Needs practice") == 2, "two words need practice")
	_check(text.contains("Words to practice: the, it"), "the words needing practice are named")
	_check(_find_by_name(_screen, "PracticeAgain") != null, "PRACTICE AGAIN is offered")
	_check(_find_by_name(_screen, "ContinueButton") != null,
		"CONTINUE is still offered, so the main game is never locked")

	# Four recognized words -> READY.
	await _force_recognized(["the", "a", "to", "is"])
	text = _collect_text(_screen)
	_check(text.contains("Step 1 - LEARN: READY"), "4 of 5 recognized words is READY")

	# Five recognized words -> READY.
	await _force_recognized(["the", "a", "to", "is", "it"])
	text = _collect_text(_screen)
	_check(text.contains("Step 1 - LEARN: READY"), "5 of 5 recognized words is READY")

	# Exactly three recognized -> NEEDS PRACTICE.
	await _force_recognized(["the", "a", "to"])
	text = _collect_text(_screen)
	_check(text.contains("Step 1 - LEARN: NEEDS PRACTICE"),
		"3 of 5 recognized words is NEEDS PRACTICE")


## Renders the results after a run in which exactly these words were recognized,
## marking both official items of each word as first-attempt successes.
func _force_recognized(words: Array) -> void:
	_screen.call("_reset_view_state", "daily")
	var attempts: Array = []
	attempts.resize(10)
	attempts.fill(false)
	for word: String in words:
		for index: Variant in _screen.call("_daily_items_for_word", word):
			attempts[int(index)] = true
	var first_try: int = 0
	for value: Variant in attempts:
		if bool(value):
			first_try += 1
	_screen.set("_daily_first_attempt", attempts)
	_screen.set("_daily_index", 10)
	_screen.set("_daily_correct", first_try)
	_screen.set("_daily_final_correct", 10)
	_screen.set("_daily_recorded", false)
	_screen.call("_render")
	await _frames(3)


# --- F. practice again and persistence ---------------------------------------

func _test_practice_again() -> void:
	print("")
	print("== F. PRACTICE AGAIN and the saved record ==")
	var record_before: Dictionary = GameState.daily_record("home")
	_check(bool(record_before.get("completed", false)), "the finished attempt is saved")
	var again: Button = _find_by_name(_screen, "PracticeAgain") as Button
	_check(again != null, "PRACTICE AGAIN exists")
	if again == null:
		return
	again.pressed.emit()
	await _frames(3)
	_check(int(_screen.get("_daily_index")) == 0, "PRACTICE AGAIN restarts at item 1")
	_check(bool(_screen.get("_daily_started")), "PRACTICE AGAIN goes straight into the questions")
	_check((_screen.get("_daily_attempts") as Array)[0] == 0, "attempt counters are reset")
	_check(GameState.daily_record("home") == record_before,
		"the previous attempt's saved record is kept")
	_check(_collect_text(_screen).contains("PART A - LISTEN AND CHOOSE"),
		"the fresh attempt uses the same official questions")


# --- G. saved learning results ------------------------------------------------

func _test_persistence() -> void:
	print("")
	print("== G. First-attempt and word-recognition results are saved ==")
	await _force_recognized(["the", "a", "to", "is", "it"])
	var record: Dictionary = GameState.daily_record("home")
	_check(bool(record.get("completed", false)), "the daily task is recorded as completed")
	_check(int(record.get("first_attempt_correct", -1)) == 10, "the first-attempt score is saved")
	_check(int(record.get("final_correct", -1)) == 10, "the final score is saved")
	var first_results: Array = record.get("first_attempt_results", [])
	_check(first_results.size() == 10, "a first-attempt result is saved for each of the 10 items")
	var item_attempts: Array = record.get("item_attempts", [])
	_check(item_attempts.size() == 10, "an attempt count is saved for each of the 10 items")
	var recognized: Dictionary = record.get("recognized_words", {})
	_check(recognized.size() == 5, "all five words carry a recognition result")
	var all_words: bool = true
	for word: String in TARGET_WORDS:
		if not bool(recognized.get(word, false)):
			all_words = false
	_check(all_words, "the saved recognition follows the paired-item rule")
	_check(int(record.get("recognized_count", -1)) == 5, "the recognized count is saved")
	_check(bool(record.get("ready", false)), "the READY result is saved")
	_check(int(record.get("attempts", 0)) >= 1, "the completed-attempt count is kept")

	# An older save has none of the new keys: the real load path must still accept it.
	GameState.save_progress()
	var payload: Dictionary = SaveSystem.read_save()
	_check(payload.has("home_word_corner"), "the record is in the real save payload")
	var older: Dictionary = payload.duplicate(true)
	var older_daily: Dictionary = (older["home_word_corner"] as Dictionary)["daily"] as Dictionary
	for key: String in ["first_attempt_results", "item_attempts", "recognized_words",
			"recognized_count", "ready", "first_attempt_correct", "final_correct"]:
		older_daily.erase(key)
	GameState.apply_save(older)
	var loaded: Dictionary = GameState.daily_record("home")
	_check(bool(loaded.get("completed", false)),
		"an older daily record without the new fields still loads")
	_check(not loaded.has("recognized_words"),
		"the older save simply has no recognition field to misread")


# --- H. navigation, audio cleanup and save integrity -------------------------

func _test_navigation_and_save() -> void:
	print("")
	print("== H. Navigation, audio cleanup and save integrity ==")
	var stars_before: int = GameState.stars
	var xp_before: int = GameState.experience
	var level_before: int = GameState.level
	var unlocked_before: Array = Array(GameState.unlocked_locations)

	# CONTINUE goes to the real Step 1 - LEARN entry the Word Corner hub uses.
	var continue_button: Button = _find_by_name(_screen, "ContinueButton") as Button
	_check(continue_button != null, "CONTINUE exists on the results")
	var to_learn: Array[String] = []
	if continue_button != null:
		SceneRouter.set_return_host(self, func(path: String) -> void: to_learn.append(path))
		continue_button.pressed.emit()
		SceneRouter.clear_return_host(self)
	_check(to_learn == ["res://scenes/ui/WordCornerActivity.tscn"],
		"CONTINUE opens the real Step 1 - LEARN entry (%s)" % str(to_learn))
	_check(not AudioManager.is_voice_playing(), "CONTINUE stops narration")

	var captured: Array[String] = []
	SceneRouter.set_return_host(self, func(path: String) -> void: captured.append(path))
	var back: Button = _find_by_name(_screen, "BackToHub") as Button
	_check(back != null, "the daily view carries the shared BACK")
	if back != null:
		# One press only: the return host intercepts the router, so it never enters
		# the changing-scene state the duplicate guard relies on. The repeated-press
		# guard is covered by test_daily_warmup_back_to_hub against the real router.
		back.pressed.emit()
	SceneRouter.clear_return_host(self)
	_check(captured.size() == 1 and captured[0] == "res://scenes/ui/PlayerHub.tscn",
		"BACK requests the Player Hub (%s)" % str(captured))
	_check(not AudioManager.is_voice_playing(), "voice playback stops when leaving")

	_check(GameState.stars == stars_before, "stars are unchanged")
	_check(GameState.experience == xp_before, "XP is unchanged")
	_check(GameState.level == level_before, "the level is unchanged")
	_check(Array(GameState.unlocked_locations) == unlocked_before, "unlocks are unchanged")


# --- helpers -----------------------------------------------------------------

func _open_daily() -> void:
	UIKit.forced_viewport_size = Vector2(1280, 720)
	UIKit.begin(Vector2(1280, 720))
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	_screen = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(_screen)
	await _frames(3)
	_screen.call("_open_view", "daily")
	await _frames(4)


func _answer_buttons() -> Array[Button]:
	var out: Array[Button] = []
	_collect_answers(_screen, out)
	return out


func _collect_answers(node: Node, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button:
			var text: String = (child as Button).text
			if not text.is_empty() and not NAV_CAPTIONS.has(text):
				out.append(child as Button)
		_collect_answers(child, out)


func _first_wrong_button(answer: String) -> Button:
	for button: Button in _answer_buttons():
		if _normal(button.text) != answer:
			return button
	return null


func _press_answer(answer: String) -> bool:
	for button: Button in _answer_buttons():
		if _normal(button.text) == answer:
			button.pressed.emit()
			return true
	return false


func _normal(text: String) -> String:
	return text.strip_edges().to_lower().trim_suffix(".").trim_suffix(",")


func _find_by_name(root: Node, node_name: String) -> Node:
	if root.name == node_name:
		return root
	for child: Node in root.get_children():
		var found: Node = _find_by_name(child, node_name)
		if found != null:
			return found
	return null


func _all_by_name(root: Node, node_name: String) -> Array[Node]:
	var out: Array[Node] = []
	if root.name == node_name:
		out.append(root)
	for child: Node in root.get_children():
		out.append_array(_all_by_name(child, node_name))
	return out


func _find_button_text(root: Node, text: String) -> Button:
	if root is Button and (root as Button).text == text:
		return root as Button
	for child: Node in root.get_children():
		var found: Button = _find_button_text(child, text)
		if found != null:
			return found
	return null


func _collect_text(node: Node) -> String:
	var out: String = ""
	for child: Node in node.get_children():
		if child is Label:
			out += str((child as Label).text) + "\n"
		elif child is BaseButton:
			out += str((child as BaseButton).text) + "\n"
		out += _collect_text(child)
	return out


func _count_occurrences(text: String, needle: String) -> int:
	var count: int = 0
	var from: int = 0
	while true:
		var at: int = text.find(needle, from)
		if at < 0:
			return count
		count += 1
		from = at + needle.length()
	return count


## How far the page content runs past the visible area. 0 means nothing is hidden
## behind a scroll at this window size.
func _page_overflow() -> float:
	var scroll: ScrollContainer = _find_by_name(_screen, "PageScroll") as ScrollContainer
	if scroll == null:
		return 9999.0
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	return maxf(0.0, (bar.max_value - bar.page) - bar.value)


func _frames(count: int) -> void:
	for _frame: int in count:
		await get_tree().process_frame


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if condition:
		print("  PASS  %s" % message)
		return
	_failures += 1
	printerr("  FAIL  %s" % message)


func _report() -> void:
	if _save != null and not _save.finish():
		_failures += 1
	print("")
	print("   %d check(s), %d failure(s)" % [_checks, _failures])
	if _failures == 0:
		print("RESULT: PASS - the Daily Word Warm-Up follows the official specification.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d error(s)." % _failures)
	get_tree().quit(1)
