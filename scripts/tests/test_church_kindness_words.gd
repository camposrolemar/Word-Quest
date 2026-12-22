extends Node
## Focused regression test for CHURCH / Activity 3 - SIMULATE:
## The Kindness Words at Church.

const SCREEN: String = "res://scenes/ui/ChurchKindnessWords.tscn"
const HUB_SCREEN: String = "res://scenes/ui/WordTrailSession.tscn"
const SAVE_KEY: String = "church_activity3_simulate"

const TARGETS: Array[String] = ["they", "went", "to", "the", "we"]
const P1_EXPECTED: Array = [
	["They went to the church.", "they"],
	["They went to the church.", "went"],
	["They went to the church.", "to"],
	["They went to the church.", "the"],
	["They went to the church.", "church"],
	["We went to the church.", "we"],
	["We went to the church.", "went"],
	["We went to the church.", "to"],
	["We went to the church.", "the"],
	["We went to the church.", "church"],
]
const P2_EXPECTED: Array = [
	["They went to the church.", "first word", "They", 0],
	["They went to the church.", "went", "went", 1],
	["They went to the church.", "to", "to", 2],
	["They went to the church.", "the", "the", 3],
	["They went to the church.", "last word", "church", 4],
	["We went to the church.", "first word", "We", 0],
	["We went to the church.", "went", "went", 1],
	["We went to the church.", "to", "to", 2],
	["We went to the church.", "the", "the", 3],
	["We went to the church.", "last word", "church", 4],
]
const COMP_EXPECTED: Array = [
	["Who went to the church?", ["They", "We"], "They"],
	["Where did they go?", ["To the church", "To the school", "To the park"],
		"To the church"],
]
const SIZES: Array[Vector2] = [
	Vector2(1280, 720), Vector2(1024, 600), Vector2(960, 540), Vector2(854, 480),
	Vector2(844, 390), Vector2(800, 600), Vector2(600, 800),
	Vector2(412, 915), Vector2(390, 844), Vector2(375, 812), Vector2(360, 800),
]

var _failures: int = 0
var _save: TestSaveGuard = null


func _ready() -> void:
	_save = TestSaveGuard.new("test_church_kindness_words")
	get_tree().current_scene = null
	ChurchKindnessWords.suppress_navigation = true
	ChurchKindnessWords.wrong_flash_seconds = 0.05
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	await get_tree().process_frame

	await _check_route()
	await _check_content()
	await _check_playthrough()
	await _check_replay()
	for size: Vector2 in SIZES:
		await _check_layout(size)

	ChurchKindnessWords.suppress_navigation = false
	ChurchKindnessWords.wrong_flash_seconds = 0.55
	if _save != null and not _save.finish():
		_failures += 1
	if _failures == 0:
		print("RESULT: PASS - Church Kindness Words delivers 20 + 2 client-exact items.")
		get_tree().quit(0)
		return
	print("RESULT: FAIL - %d Church Kindness Words error(s)." % _failures)
	get_tree().quit(1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("   ok   %s" % message)
		return
	_failures += 1
	print("   FAIL %s" % message)


func _check_route() -> void:
	var overlay: Script = load("res://scripts/gameplay/activity_overlay.gd") as Script
	for key: String in ["HOSTED_SCREENS", "SELF_NAVIGATING_SCREENS"]:
		var listed: Array = overlay.get_script_constant_map().get(key, []) as Array
		_check(listed.has(SCREEN), "scene registered in %s" % key)
	var session: Control = (load(HUB_SCREEN) as PackedScene).instantiate() as Control
	_check(session.has_method("_open_church_kindness_words"),
		"WordTrailSession exposes the CHURCH step3 route")
	var constants: Dictionary = session.get_script().get_script_constant_map()
	_check(str(constants.get("CHURCH_KINDNESS_WORDS_SCENE", "")) == SCREEN,
		"WordTrailSession points at the Kindness Words scene")
	session.free()
	await get_tree().process_frame


func _check_content() -> void:
	_check(ChurchKindnessWords.PART1.size() == 10, "Part 1 has ten items")
	_check(ChurchKindnessWords.PART2.size() == 10, "Part 2 has ten items")
	_check(str(ChurchKindnessWords.TARGET_WORDS) == str(TARGETS),
		"five target words are exact")
	for i: int in P1_EXPECTED.size():
		var got: Dictionary = ChurchKindnessWords.PART1[i]
		var exp: Array = P1_EXPECTED[i]
		_check(str(got.get("sentence", "")) == str(exp[0])
			and str(got.get("target", "")) == str(exp[1]),
			"Part 1 item %d sentence/target are exact" % (i + 1))
		var choices_removed: bool = not got.has("choices")
		_check(choices_removed, "Part 1 item %d has no choice list" % (i + 1))
	_check(str(ChurchKindnessWords.PART1[4].get("target", "")) == "church",
		"Part 1 item 5 keeps church")
	_check(str(ChurchKindnessWords.PART1[9].get("target", "")) == "church",
		"Part 1 item 10 keeps church")
	for i: int in P2_EXPECTED.size():
		var got: Dictionary = ChurchKindnessWords.PART2[i]
		var exp: Array = P2_EXPECTED[i]
		_check(str(got.get("sentence", "")) == str(exp[0])
			and str(got.get("request", "")) == str(exp[1])
			and str(got.get("target", "")) == str(exp[2])
			and int(got.get("position", -1)) == int(exp[3]),
			"Part 2 item %d is client-exact" % (i + 1))
	for i: int in COMP_EXPECTED.size():
		var got: Dictionary = ChurchKindnessWords.COMPREHENSION[i]
		var exp: Array = COMP_EXPECTED[i]
		_check(str(got.get("question", "")) == str(exp[0])
			and str(got.get("choices", [])) == str(exp[1])
			and str(got.get("answer", "")) == str(exp[2]),
			"comprehension question %d is exact" % (i + 1))
	_check(str(ChurchKindnessWords.COMPLETION_TITLE) ==
		"THE KINDNESS WORDS AT CHURCH COMPLETED!", "completion heading is exact")
	_check(str(ChurchKindnessWords.COMPLETION_MESSAGE) ==
		"Amazing! You listened, recognized and followed the words in the sentences!",
		"completion message is exact")
	_check(ChurchKindnessWords.INSTRUCTIONS.size() == 6,
		"six concise instructions are present")
	_check(str(ChurchKindnessWords.DISCUSSION_QUESTIONS) ==
		str(["Who went to the church?", "Where did they go?"]),
		"discussion asks who went and where they went")
	_check(str(ChurchKindnessWords.DISCUSSION_ANSWERS) == str(["They", "To the church"]),
		"discussion answers are exact")
	# No instruction may imply that only they/went/to are valid Part 1 answers.
	for line: String in ChurchKindnessWords.INSTRUCTIONS:
		_check(line.find("they, went, or to") == -1,
			"instruction does not restrict Part 1 answers: '%s'" % line)
	_check(not ChurchKindnessWords.TARGET_WORDS.has("church")
		and ChurchKindnessWords.VOCAB_WORDS.has("church"),
		"church stays contextual vocabulary outside the five target words")
	# The shipped data must carry the same distinction and the same open request.
	var raw: String = FileAccess.get_file_as_string("res://data/sessions/day_3_church.json")
	var parsed: Variant = JSON.parse_string(raw)
	var step3: Dictionary = {}
	if typeof(parsed) == TYPE_DICTIONARY:
		for step: Dictionary in ((parsed as Dictionary).get("steps", []) as Array):
			if str(step.get("id", "")) == "step3":
				step3 = step
				break
	_check(not step3.is_empty(), "day 3 step3 content is present in the JSON")
	if not step3.is_empty():
		var shipped: String = str(step3.get("instructions", ""))
		_check(shipped.find("they, went, or to") == -1,
			"shipped instruction does not restrict Part 1 answers")
		_check(shipped.find("they, went, to, the, we") != -1,
			"shipped instruction names the five target words")
		_check(str(step3.get("questions", [])) ==
			str(["Who went to the church?", "Where did they go?"]),
			"shipped discussion questions match the app")
	await get_tree().process_frame


func _check_playthrough() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "boy")
	var screen: Control = await _make_screen()
	_check(str(screen.get("phase")) == "intro", "activity opens on the instructions")
	_check(_text_of(screen, "DestinationLabel") == "CHURCH", "destination is CHURCH")
	_check(_text_of(screen, "TitleLabel").find("KINDNESS WORDS") != -1,
		"wooden sign shows the activity title")
	var avatar: Node = screen.find_child("Avatar", true, false)
	_check(avatar != null, "production 3D avatar is shown")
	if avatar != null:
		_check(str(avatar.get("skin_key")).to_lower().find("boy") != -1,
			"Boy avatar follows the saved character")
	_check(screen.find_child("ChurchScene", true, false) != null,
		"real 3D church scene is shown")
	_check(screen.find_child("VillageWorld", true, false) != null,
		"production VillageWorld is reused, not rebuilt")
	_check(screen.find_child("ChurchCamera", true, false) is Camera3D,
		"church framing camera is active")
	_check(_text_of(screen, "SentenceText").find("They went to the church.") != -1,
		"intro shows the sentence once before play")
	_check(_text_of(screen, "DiscussionQA1").find("WHO?") != -1
		and _text_of(screen, "DiscussionQA1").find("They") != -1,
		"intro asks who went and answers They")
	_check(_text_of(screen, "DiscussionQA2").find("WHERE?") != -1
		and _text_of(screen, "DiscussionQA2").find("To the church") != -1,
		"intro asks where they went and answers To the church")
	_check(_text_of(screen, "WordMeaningsText").find("people") != -1
		and _text_of(screen, "WordMeaningsText").find("action") != -1,
		"intro explains they = people and went = action")
	_check(_text_of(screen, "RespectText").find("respect") != -1,
		"intro reminds learners to respect community places")
	for word: String in TARGETS:
		_check(screen.find_child("TargetWordBoard_%s" % word, true, false) != null,
			"target words panel shows %s" % word)
	_check(screen.find_child("TargetWordBoard_church", true, false) == null,
		"church stays contextual vocabulary, never a sixth target word")
	# The whole activity shares one 3D world: the intro, play and comprehension
	# views re-parent the same VillageWorld instead of building it again.
	var worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(worlds.size() == 1, "exactly one 3D village instance in the intro")
	var world_id: int = worlds[0].get_instance_id() if worlds.size() == 1 else 0
	_check(avatar != null
		and avatar.get_viewport() == screen.find_child("ChurchViewport", true, false),
		"the learner stands inside the 3D church viewport")
	var church_camera: Camera3D = screen.find_child("ChurchCamera", true, false) as Camera3D
	_check(church_camera != null and church_camera.current,
		"the church camera is the active 3D view")
	var listen: Button = screen.find_child("IntroListenButton", true, false) as Button
	if listen != null:
		listen.pressed.emit()
		await get_tree().process_frame
		_check(str(screen.get("last_audio_request")) == "They went to the church.",
			"READ ALOUD requests the full sentence")
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(start != null, "START ACTIVITY exists")
	if start != null:
		# Prove the full-screen 3D layer never blocks real input: a synthetic
		# mouse press at the button's centre has to reach it (pressed.emit()
		# would bypass hit-testing entirely).
		var centre: Vector2 = start.get_global_rect().get_center()
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = centre
		click.global_position = centre
		get_viewport().push_input(click, true)
		await get_tree().process_frame
		var release: InputEventMouseButton = InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.pressed = false
		release.position = centre
		release.global_position = centre
		get_viewport().push_input(release, true)
		await get_tree().process_frame
		_check(int(screen.get("start_press_count")) == 1,
			"a real tap reaches START through the 3D overlay")
	_check(str(screen.get("phase")) == "part1" and int(screen.get("item_index")) == 0,
		"START begins Part 1 item 1")
	var play_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(play_worlds.size() == 1 and play_worlds[0].get_instance_id() == world_id,
		"starting play reuses the same 3D village instance")

	# Part 1 - all ten items, tapping the requested word in the full sentence.
	for i: int in 10:
		var item: Dictionary = ChurchKindnessWords.PART1[i]
		_check(int(screen.get("item_index")) == i,
			"Part 1 item %d is current" % (i + 1))
		_check(_text_of(screen, "RequestText") ==
			"Tap the word \"%s\" in the sentence." % str(item["target"]),
			"Part 1 item %d instruction names the word" % (i + 1))
		var taps: Array[Button] = _word_taps(screen)
		_check(taps.size() == 5, "Part 1 item %d shows all five sentence words" % (i + 1))
		var sentence_words: Array[String] = _words(str(item["sentence"]))
		if taps.size() == 5:
			for slot: int in 5:
				_check(taps[slot].text == sentence_words[slot],
					"Part 1 item %d word %d is exact" % [i + 1, slot + 1])
		_check(screen.find_child("MissingWordBlank", true, false) == null,
			"Part 1 item %d has no missing-word blank" % (i + 1))
		var next: Button = screen.find_child("NextButton", true, false) as Button
		_check(next != null and not next.visible,
			"Part 1 item %d hides NEXT before the answer" % (i + 1))
		if i == 0:
			var listen_button: Button = screen.find_child("ListenButton", true, false) as Button
			var replay: Button = screen.find_child("ReplayButton", true, false) as Button
			_check(listen_button != null and replay != null,
				"Part 1 shows LISTEN and REPLAY")
			if listen_button != null:
				listen_button.pressed.emit()
				await get_tree().process_frame
				_check(str(screen.get("last_audio_request")) == str(item["sentence"]),
					"Part 1 LISTEN requests the full sentence")
				_check(int(screen.get("score")) == 0, "listening scores nothing")
			if replay != null:
				replay.pressed.emit()
				await get_tree().process_frame
				_check(str(screen.get("last_audio_request")) == str(item["sentence"]),
					"Part 1 REPLAY repeats the full sentence")
			var wrong: Button = _find_word_tap(screen, "went")
			if wrong != null:
				wrong.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("score")) == 0 and int(screen.get("stars_earned")) == 0,
					"Part 1 wrong answer awards no point or star")
				_check(_text_of(screen, "FeedbackLabel").find("Try again") != -1,
					"Part 1 wrong answer shows supportive retry")
				var rec: Dictionary = (screen.get("item_results") as Array)[0]
				_check(int(rec.get("wrong_attempts", 0)) == 1,
					"Part 1 wrong answer is logged")
				_check(not next.visible, "Part 1 wrong answer leaves NEXT hidden")
		var correct: Button = _find_word_tap(screen, str(item["target"]))
		_check(correct != null, "Part 1 item %d requested word exists in the sentence" % (i + 1))
		if correct != null:
			correct.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == i + 1,
				"Part 1 item %d awards one point" % (i + 1))
			_check(int(screen.get("stars_earned")) == i + 1,
				"Part 1 item %d awards one star" % (i + 1))
			_check(int(screen.get("part1_score")) == i + 1,
				"Part 1 item %d updates the part score" % (i + 1))
			_check(bool((screen.get("answered") as bool)), "Part 1 item %d locks" % (i + 1))
			_check(str(screen.get("last_audio_request")) == str(item["sentence"]),
				"Part 1 item %d speaks the sentence again" % (i + 1))
			var rec2: Dictionary = (screen.get("item_results") as Array)[i]
			_check(bool(rec2.get("final_correct", false))
				and bool(rec2.get("sequence_completed", false)),
				"Part 1 item %d logs final correctness and sequence completion" % (i + 1))
			_check(int(rec2.get("stars", 0)) == 1 and int(rec2.get("score", 0)) == 1,
				"Part 1 item %d logs one point and one star" % (i + 1))
			_check(next.visible, "Part 1 item %d reveals NEXT at once" % (i + 1))
			correct.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == i + 1,
				"Part 1 item %d duplicate tap scores once" % (i + 1))
			if next.visible:
				next.pressed.emit()
				if i == 0:
					# A second press in the same frame must be a no-op.
					next.pressed.emit()
				await get_tree().process_frame
				_check(int(screen.get("item_index")) == i + 1,
					"Part 1 item %d NEXT advances exactly one item" % (i + 1))
	if int(screen.get("item_index")) == 10:
		_check(str(screen.get("phase")) == "part2",
			"Part 1 boundary enters Part 2, not completion")
	_check(int(screen.get("score")) == 10 and int(screen.get("part1_score")) == 10,
		"Part 1 finishes at 10 / 10")

	# Part 2 - all ten positions.
	for i: int in 10:
		var item: Dictionary = ChurchKindnessWords.PART2[i]
		_check(str(screen.get("phase")) == "part2" and int(screen.get("item_index")) == 10 + i,
			"Part 2 item %d is current" % (i + 1))
		var expected_request: String = (
			"Tap the first word." if str(item["request"]) == "first word"
			else "Tap the last word." if str(item["request"]) == "last word"
			else "Tap the word \"%s\" in the sentence." % str(item["request"]))
		_check(_text_of(screen, "RequestText") == expected_request,
			"Part 2 item %d request is exact" % (i + 1))
		var blocks: Array[Button] = _word_blocks(screen)
		_check(blocks.size() == 5, "Part 2 item %d shows five word blocks" % (i + 1))
		var words: Array[String] = _words(str(item["sentence"]))
		if blocks.size() == 5:
			for slot: int in 5:
				_check(blocks[slot].text == words[slot],
					"Part 2 item %d block %d is exact" % [i + 1, slot + 1])
		_check(_arrow_count(screen) == 4,
			"Part 2 item %d shows left-to-right arrows" % (i + 1))
		if i == 1 and blocks.size() == 5:
			# Position check: the requested word text at the wrong block must fail.
			# Guarded by the five-block assertion above so an upstream failure
			# reports itself instead of crashing on blocks[0].
			var first_block: Button = blocks[0]
			screen.call("_on_word_block_pressed", 0, "went", first_block)
			await get_tree().create_timer(0.08).timeout
			_check(int(screen.get("score")) == 11,
				"Part 2 rejects a matching word in the wrong position")
			var rec: Dictionary = (screen.get("item_results") as Array)[11]
			_check(int(rec.get("wrong_attempts", 0)) == 1,
				"Part 2 wrong position is logged")
			_check(not bool(rec.get("final_correct", false)),
				"Part 2 wrong position does not complete the item")
			var next_wrong: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_wrong != null and not next_wrong.visible,
				"Part 2 wrong position leaves NEXT hidden")
		var pos: int = int(item["position"])
		var target_block: Button = blocks[pos] if pos < blocks.size() else null
		_check(target_block != null, "Part 2 item %d target block exists" % (i + 1))
		if target_block != null:
			target_block.pressed.emit()
			await get_tree().process_frame
			_check(int(screen.get("score")) == 11 + i,
				"Part 2 item %d awards one point" % (i + 1))
			_check(int(screen.get("stars_earned")) == 11 + i,
				"Part 2 item %d awards one star" % (i + 1))
			_check(int(screen.get("part2_score")) == i + 1,
				"Part 2 item %d updates the part score" % (i + 1))
			var rec2: Dictionary = (screen.get("item_results") as Array)[10 + i]
			_check(bool(rec2.get("final_correct", false)),
				"Part 2 item %d logs final correctness" % (i + 1))
			_check(bool(rec2.get("first_try_correct", false)) == (i != 1),
				"Part 2 item %d logs first-try accuracy" % (i + 1))
			var next: Button = screen.find_child("NextButton", true, false) as Button
			_check(next != null and next.visible,
				"Part 2 item %d reveals NEXT" % (i + 1))
			if i == 4:
				_check(_sequence_done(screen, 10, 14),
					"first sentence sequence completes after its fifth position")
			if i == 9:
				_check(_sequence_done(screen, 15, 19),
					"second sentence sequence completes after its fifth position")
			if next != null and next.visible:
				next.pressed.emit()
				await get_tree().process_frame
	_check(str(screen.get("phase")) == "comprehension",
		"item 20 NEXT enters supplemental comprehension")
	_check(int(screen.get("score")) == 20 and int(screen.get("part2_score")) == 10,
		"Part 2 finishes at 10 / 10 and 20 total")

	# Supplemental comprehension - separate score.
	_check(screen.find_child("ComprehensionPanel", true, false) != null,
		"comprehension panel is shown")
	_check(_text_of(screen, "ComprehensionQuestion") == "Who went to the church?",
		"comprehension question 1 is exact")
	_check(_text_of(screen, "QuestionCounter") == "Question 1 of 2",
		"header shows question progress, not the 20-item counter")
	_check(_text_of(screen, "ScoreLabel").find("Comprehension") != -1,
		"header reports the comprehension score")
	_check(_comp_choices(screen).size() == 2, "question 1 shows two choices")
	var comp_wrong: Button = _find_button_text(screen, "CompChoice_", "We")
	if comp_wrong != null:
		comp_wrong.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("comprehension_score")) == 0,
			"comprehension wrong answer scores nothing")
		_check(_text_of(screen, "ComprehensionFeedback").find("Try again") != -1,
			"comprehension wrong answer retries supportively")
	var comp_right: Button = _find_button_text(screen, "CompChoice_", "They")
	if comp_right != null:
		comp_right.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("comprehension_score")) == 1,
			"comprehension question 1 scores once")
	var comp_next: Button = screen.find_child("ComprehensionNextButton", true, false) as Button
	_check(comp_next != null and comp_next.visible,
		"comprehension NEXT appears after the correct answer")
	if comp_next != null and comp_next.visible:
		comp_next.pressed.emit()
		await get_tree().process_frame
	_check(_text_of(screen, "ComprehensionQuestion") == "Where did they go?",
		"comprehension question 2 is exact")
	_check(_text_of(screen, "QuestionCounter") == "Question 2 of 2",
		"header advances to question 2 of 2")
	_check(_comp_choices(screen).size() == 3, "question 2 shows three choices")
	var comp_wrong2: Button = _find_button_text(screen, "CompChoice_", "To the school")
	if comp_wrong2 != null:
		comp_wrong2.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("comprehension_score")) == 1,
			"comprehension question 2 wrong answer scores nothing")
	var comp_right2: Button = _find_button_text(screen, "CompChoice_", "To the church")
	if comp_right2 != null:
		comp_right2.pressed.emit()
		await get_tree().process_frame
		_check(int(screen.get("comprehension_score")) == 2,
			"comprehension question 2 scores once")
	var comp_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(comp_worlds.size() == 1 and comp_worlds[0].get_instance_id() == world_id,
		"comprehension reuses the same 3D village instance")

	# Preserve an existing best while the current run records its own score.
	var trail: Dictionary = GameState.word_trail.duplicate(true)
	trail[SAVE_KEY] = {"best_score": 25}
	trail["sentinel_kindness"] = {"keep": true}
	GameState.word_trail = trail
	comp_next = screen.find_child("ComprehensionNextButton", true, false) as Button
	if comp_next != null and comp_next.visible:
		comp_next.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	_check(bool(screen.get("completed")) and str(screen.get("phase")) == "complete",
		"both comprehension answers finish the activity")
	_check(_text_of(screen, "CompletionTitle") ==
		"THE KINDNESS WORDS AT CHURCH COMPLETED!", "completion heading is exact")
	_check(_text_of(screen, "CompletionMessage") ==
		"Amazing! You listened, recognized and followed the words in the sentences!",
		"completion message is exact")
	_check(_text_of(screen, "CompletionScore") == "Final score: 20 / 20",
		"completion shows final score")
	_check(_text_of(screen, "CompletionQuestions") == "Sentence items: 20 / 20",
		"completion shows 20 / 20 sentence items")
	_check(_text_of(screen, "CompletionPart1") == "Part 1 score: 10 / 10",
		"completion shows Part 1 score")
	_check(_text_of(screen, "CompletionPart2") == "Part 2 score: 10 / 10",
		"completion shows Part 2 score")
	_check(_text_of(screen, "CompletionStars") == "Stars earned: 20 / 20",
		"completion shows 20 / 20 stars")
	_check(_text_of(screen, "CompletionComprehension") == "Comprehension: 2 / 2",
		"completion shows the separate comprehension score")
	_check(_text_of(screen, "CompletionTargetWords") ==
		"Target words: THEY, WENT, TO, THE, WE", "completion lists target words")
	_check(_text_of(screen, "CompletionPractice") ==
		"Still needs practice: None",
		"completion lists only unresolved words for practice")
	_check(_text_of(screen, "CompletionMasteredRetries") ==
		"Tried again and got it right: THEY, WENT",
		"completion separates words mastered after a retry")
	for word: String in _text_of(screen, "CompletionMasteredRetries").split(","):
		var clean: String = word.strip_edges().trim_prefix(
			"Tried again and got it right:").strip_edges()
		if clean.is_empty() or clean.to_lower() == "none":
			continue
		_check(_text_of(screen, "CompletionPractice").find(clean) == -1,
			"retried word %s is not also listed as needing practice" % clean)
	var done_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(done_worlds.size() == 1 and done_worlds[0].get_instance_id() == world_id,
		"completion keeps the same 3D village instance")
	var done_scene: Control = screen.find_child("ChurchScene", true, false) as Control
	_check(done_scene != null and done_scene.is_visible_in_tree(),
		"completion keeps the 3D Church visible")

	var detail: Dictionary = GameState.word_trail.get(SAVE_KEY, {}) as Dictionary
	_check(bool(detail.get("completed", false)) and int(detail.get("score", 0)) == 20
		and int(detail.get("comprehension_score", 0)) == 2
		and int(detail.get("best_score", 0)) == 25,
		"additive record saves the run and preserves the prior best")
	_check((detail.get("item_results", []) as Array).size() == 20,
		"additive record stores all 20 per-item logs")
	_check((detail.get("comprehension_results", []) as Array).size() == 2,
		"additive record stores both comprehension logs")
	var stats: Dictionary = detail.get("word_stats", {}) as Dictionary
	_check(int((stats.get("went", {}) as Dictionary).get("retries", 0)) == 1,
		"per-word retry data is saved")
	_check(bool((GameState.word_trail.get("sentinel_kindness", {}) as Dictionary)
		.get("keep", false)), "other word_trail records are preserved")
	var step: Dictionary = GameState.word_trail_step("church", "step3")
	_check(bool(step.get("completed", false)) and int(step.get("correct", 0)) == 20
		and int(step.get("total", 0)) == 20 and int(step.get("attempts", 0)) == 1,
		"canonical church step3 record is written once")
	screen.call("_finish")
	await get_tree().process_frame
	step = GameState.word_trail_step("church", "step3")
	_check(int(step.get("attempts", 0)) == 1,
		"repeated completion does not record duplicate rewards")
	var back: Button = screen.find_child("BackToChurchButton", true, false) as Button
	if back != null:
		back.pressed.emit()
		await get_tree().process_frame
	_check(int(screen.get("back_press_count")) >= 1, "BACK TO CHURCH is wired")
	await _free_screen(screen)


func _check_replay() -> void:
	GameState.reset_progress()
	GameState.set_profile("TEST_PLAYER_ONLY", "girl")
	var screen: Control = await _make_screen()
	var start: Button = screen.find_child("StartButton", true, false) as Button
	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	var avatar: Node = screen.find_child("Avatar", true, false)
	_check(avatar != null and str(avatar.get("skin_key")).to_lower().find("girl") != -1,
		"Girl avatar follows the saved character")
	var replay_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	var replay_world_id: int = replay_worlds[0].get_instance_id() if replay_worlds.size() == 1 else 0
	screen.set("phase", "part1")
	screen.set("score", 7)
	screen.set("part1_score", 4)
	screen.set("stars_earned", 7)
	screen.set("item_index", 3)
	(screen.get("item_results") as Array)[3]["final_correct"] = true
	screen.set("phase", "complete")
	screen.set("completed", true)
	screen.call("_rebuild")
	await get_tree().process_frame
	var replay: Button = screen.find_child("ReplayActivityButton", true, false) as Button
	_check(replay != null, "REPLAY ACTIVITY exists")
	if replay != null:
		replay.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	_check(str(screen.get("phase")) == "part1" and int(screen.get("item_index")) == 0,
		"REPLAY ACTIVITY restarts at Part 1 item 1")
	var after_worlds: Array[Node] = screen.find_children("VillageWorld", "", true, false)
	_check(after_worlds.size() == 1 and after_worlds[0].get_instance_id() == replay_world_id,
		"REPLAY ACTIVITY reuses the same 3D village instance")
	_check(int(screen.get("score")) == 0 and int(screen.get("stars_earned")) == 0
		and int(screen.get("part1_score")) == 0 and int(screen.get("part2_score")) == 0,
		"REPLAY ACTIVITY clears the run score")
	_check(int(screen.get("comprehension_score")) == 0
		and not bool(screen.get("completed"))
		and not bool(screen.get("completion_recorded")),
		"REPLAY ACTIVITY clears completion state")
	var records: Array = screen.get("item_results") as Array
	_check(records.size() == 20 and not bool((records[0] as Dictionary).get("final_correct", true)),
		"REPLAY ACTIVITY resets the per-item log")
	await _free_screen(screen)


func _check_layout(size: Vector2) -> void:
	var tag: String = "%dx%d" % [int(size.x), int(size.y)]
	UIKit.forced_viewport_size = size
	UIKit.begin(size)
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(size.x), int(size.y))
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	viewport.add_child(screen)
	for _i: int in 8:
		await get_tree().process_frame

	var scroll: ScrollContainer = screen.find_child("PageScroll", true, false) as ScrollContainer
	_check(scroll != null, "%s: page scroll exists" % tag)
	if scroll != null:
		var content: Control = scroll.get_child(0) as Control if scroll.get_child_count() > 0 else null
		_check(scroll.size.x >= size.x - 2.0, "%s: scroll uses viewport width" % tag)
		if content != null:
			_check(content.size.x >= size.x * 0.85, "%s: scroll content is full-width (%.1f)" % [tag, content.size.x])

	var intro_panel: Control = screen.find_child("IntroPanel", true, false) as Control
	var story: Control = screen.find_child("StoryPanel", true, false) as Control
	var sentence: Control = screen.find_child("IntroSentence", true, false) as Control
	var instructions: Control = screen.find_child("InstructionsPanel", true, false) as Control
	var rows: Control = screen.find_child("InstructionRows", true, false) as Control
	var targets: Control = screen.find_child("TargetWordsPanel", true, false) as Control
	var start: Button = screen.find_child("StartButton", true, false) as Button
	_check(intro_panel != null, "%s: intro panel exists" % tag)
	_check(story != null, "%s: story panel exists" % tag)
	_check(instructions != null, "%s: instructions panel exists" % tag)
	_check(rows != null, "%s: instruction rows container exists" % tag)
	if intro_panel != null:
		_check(intro_panel.size.x >= size.x * 0.55, "%s: intro panel width is substantial (%.1f)" % [tag, intro_panel.size.x])
	if story != null:
		_check(story.size.x >= 220.0, "%s: story panel has real width (%.1f)" % [tag, story.size.x])
	if sentence != null:
		_check(sentence.size.x >= 150.0, "%s: sentence card has real width (%.1f)" % [tag, sentence.size.x])
	if instructions != null:
		_check(instructions.size.x >= 200.0, "%s: instructions panel has real width (%.1f)" % [tag, instructions.size.x])
	if rows != null:
		var row_count: int = 0
		for child: Node in rows.get_children():
			if child is HBoxContainer:
				row_count += 1
				var row: HBoxContainer = child as HBoxContainer
				var label: Label = null
				for c: Node in row.get_children():
					if c is Label and str(c.name).begins_with("InstructionLabel"):
						label = c as Label
						break
				_check(row.size.x >= 200.0, "%s: %s width is readable (%.1f)" % [tag, row.name, row.size.x])
				_check(row.size.y >= 18.0 and row.size.y <= 160.0, "%s: %s height is sane (%.1f)" % [tag, row.name, row.size.y])
				if label != null:
					_check(label.size.x >= 180.0, "%s: %s label width is readable (%.1f)" % [tag, row.name, label.size.x])
					_check(label.size.y >= 16.0, "%s: %s label height is readable (%.1f)" % [tag, row.name, label.size.y])
					# Regression: one-character-per-line collapse.
					_check(label.size.x >= 120.0 and label.size.y < 260.0, "%s: %s not collapsed (w=%.1f h=%.1f)" % [tag, row.name, label.size.x, label.size.y])
		_check(row_count == 6, "%s: all six instruction rows rendered (%d)" % [tag, row_count])
	if targets != null:
		_check(targets.size.x >= 180.0, "%s: target words panel has real width (%.1f)" % [tag, targets.size.x])
	_check(start != null and start.visible, "%s: START is visible" % tag)
	if start != null:
		_check(start.size.x >= 120.0 and start.size.y >= 44.0, "%s: START button is tappable (%.1fx%.1f)" % [tag, start.size.x, start.size.y])
		var btn_bottom: float = start.global_position.y + start.size.y
		# Grade 3 sizes are prioritized over fitting every window: only the
		# 1280x720 design size must show START without scrolling. Smaller windows
		# use controlled scrolling (the brief allows it) instead of shrinking text.
		if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
			_check(btn_bottom <= size.y + 2.0, "%s: START ACTIVITY visible without scrolling (bottom=%.1f viewport=%.1f)" % [tag, btn_bottom, size.y])
		_check(start.global_position.y >= -10.0, "%s: START is not above viewport" % tag)

	# Grade 3 readability floors, measured on the real laid-out intro labels.
	for pair: Array in [["TitleLabel", 36.0], ["InstructionLabel1", 26.0],
			["TargetWordBoardLabel_they", 28.0], ["SentenceText", 38.0]]:
		var label: Node = screen.find_child(str(pair[0]), true, false)
		var font_size: int = _font_size(label)
		_check(font_size >= 18, "%s: %s is at least 18px (%d)" % [tag, pair[0], font_size])
		if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
			_check(font_size >= int(pair[1]), "%s: %s meets its Grade 3 size (%d >= %d)" % [
				tag, pair[0], font_size, int(pair[1])])

	if start != null:
		start.pressed.emit()
		await get_tree().process_frame
	for node_name: String in ["HeaderSign", "MainPanel", "SentenceBoard", "SentenceWords",
			"ListenButton", "ReplayButton", "NextButton", "ProgressPanel", "ChurchScene"]:
		_check(screen.find_child(node_name, true, false) != null,
			"%s: %s exists" % [tag, node_name])
	# The full-screen 3D background is a passive layer behind the page.
	var background: Control = screen.find_child("ChurchScene", true, false) as Control
	if background != null:
		_check(background.get_global_rect().size.x >= size.x - 2.0
			and background.get_global_rect().size.y >= size.y - 2.0,
			"%s: 3D background covers the viewport (%.0fx%.0f)" % [tag,
				background.get_global_rect().size.x, background.get_global_rect().size.y])
		_check(background.mouse_filter == Control.MOUSE_FILTER_IGNORE,
			"%s: 3D background never blocks input" % tag)
	_check(_count_named(screen, "NextButton") == 1, "%s: exactly one NEXT" % tag)
	_check(_word_blocks(screen).is_empty(), "%s: Part 1 shows no word blocks" % tag)
	if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
		# NEXT has to stay on screen after an answer, not only exist.
		var first_target: String = str((ChurchKindnessWords.PART1[0] as Dictionary)["target"])
		var target_tap: Button = _find_word_tap(screen, first_target)
		if target_tap != null:
			target_tap.pressed.emit()
			await get_tree().process_frame
			var next_btn: Button = screen.find_child("NextButton", true, false) as Button
			_check(next_btn != null and next_btn.visible
				and next_btn.global_position.y + next_btn.size.y <= size.y + 2.0,
				"%s: NEXT visible without scrolling after an answer" % tag)
	var board: Control = screen.find_child("SentenceBoard", true, false) as Control
	if board != null and size.x >= size.y:
		_check(board.get_global_rect().size.x <= size.x + 120.0,
			"%s: sentence board fits the width" % tag)
	for button: Button in _word_taps(screen):
		_check(button.size.x >= 44.0 and button.size.y >= 44.0,
			"%s: word tap '%s' is tappable (%.0fx%.0f)" % [tag, button.text,
				button.size.x, button.size.y])
		_check(_font_size(button) >= 20,
			"%s: word tap '%s' text is at least 20px (%d)" % [tag, button.text,
				_font_size(button)])
		if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
			_check(button.size.x >= 88.0 and button.size.y >= 88.0,
				"%s: word tap '%s' meets the 88x88 floor" % [tag, button.text])
			_check(_font_size(button) >= 36,
				"%s: word tap '%s' meets its Grade 3 size (%d)" % [tag, button.text,
					_font_size(button)])
	var request: Node = screen.find_child("RequestText", true, false)
	_check(_font_size(request) >= 20,
		"%s: request text is at least 20px (%d)" % [tag, _font_size(request)])
	if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
		_check(_font_size(request) >= 30,
			"%s: request text meets its Grade 3 size (%d)" % [tag, _font_size(request)])
	screen.set("phase", "part2")
	screen.set("item_index", 10)
	screen.set("answered", false)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_word_blocks(screen).size() == 5, "%s: Part 2 shows five blocks" % tag)
	_check(_word_taps(screen).is_empty(), "%s: Part 2 shows no Part 1 word taps" % tag)
	var expected_arrows: int = 0 if size.x < 430.0 else 4
	_check(_arrow_count(screen) == expected_arrows, "%s: Part 2 shows %d arrows" % [tag, expected_arrows])
	var word_board: Control = screen.find_child("SentenceBoard", true, false) as Control
	if word_board != null:
		_check(word_board.get_global_rect().size.x <= size.x + 120.0,
			"%s: word-block board fits the width" % tag)
	for block: Button in _word_blocks(screen):
		_check(block.size.x >= 44.0 and block.size.y >= 44.0,
			"%s: word block '%s' is tappable" % [tag, block.text])
	screen.set("phase", "comprehension")
	screen.set("comp_index", 0)
	screen.set("answered", false)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(_comp_choices(screen).size() == 2, "%s: comprehension shows its choices" % tag)
	for choice: Button in _comp_choices(screen):
		_check(choice.size.y >= 44.0, "%s: comprehension choice is tappable" % tag)
		if is_equal_approx(size.x, 1280.0) and is_equal_approx(size.y, 720.0):
			_check(choice.size.x >= 88.0 and choice.size.y >= 88.0,
				"%s: comprehension choice meets the 88x88 floor" % tag)
	screen.set("phase", "complete")
	screen.set("completed", true)
	screen.call("_rebuild")
	await get_tree().process_frame
	_check(screen.find_child("CompletionPanel", true, false) != null,
		"%s: completion panel is laid out" % tag)
	_check(screen.find_child("ReplayActivityButton", true, false) != null
		and screen.find_child("BackToChurchButton", true, false) != null,
		"%s: completion actions exist" % tag)
	viewport.queue_free()
	await get_tree().process_frame
	UIKit.forced_viewport_size = Vector2.ZERO


# ---------- helpers -----------------------------------------------------------

func _make_screen() -> Control:
	var screen: Control = (load(SCREEN) as PackedScene).instantiate() as Control
	add_child(screen)
	for _i: int in 5:
		await get_tree().process_frame
	return screen


func _free_screen(screen: Control) -> void:
	if screen != null and is_instance_valid(screen):
		screen.queue_free()
		for _i: int in 3:
			await get_tree().process_frame


func _word_taps(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_named_buttons(screen, "WordTap_", out)
	return out


func _font_size(node: Node) -> int:
	if node is Label:
		return (node as Label).get_theme_font_size("font_size")
	if node is Button:
		return (node as Button).get_theme_font_size("font_size")
	return 0


func _count_named(screen: Node, node_name: String) -> int:
	return screen.find_children(node_name, "", true, false).size()


func _word_blocks(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_named_buttons(screen, "WordBlock_", out)
	return out


func _comp_choices(screen: Node) -> Array[Button]:
	var out: Array[Button] = []
	_collect_named_buttons(screen, "CompChoice_", out)
	return out


func _collect_named_buttons(node: Node, prefix: String, out: Array[Button]) -> void:
	for child: Node in node.get_children():
		if child is Button and (child as Button).name.begins_with(prefix):
			out.append(child as Button)
		_collect_named_buttons(child, prefix, out)


func _find_word_tap(screen: Node, text: String) -> Button:
	return _find_button_text(screen, "WordTap_", text)


func _find_button_text(screen: Node, prefix: String, text: String) -> Button:
	for child: Node in screen.find_children("*", "Button", true, false):
		var button: Button = child as Button
		if button != null and button.name.begins_with(prefix) \
				and button.text.strip_edges().to_lower() == text.strip_edges().to_lower():
			return button
	return null


func _arrow_count(screen: Node) -> int:
	var count: int = 0
	for child: Node in screen.find_children("*", "Label", true, false):
		if (child as Label).name.begins_with("DirectionArrow_"):
			count += 1
	return count


func _sequence_done(screen: Node, from_index: int, to_index: int) -> bool:
	var records: Array = screen.get("item_results") as Array
	for i: int in range(from_index, to_index + 1):
		if not bool((records[i] as Dictionary).get("sequence_completed", false)):
			return false
	return true


func _words(sentence: String) -> Array[String]:
	var out: Array[String] = []
	for raw: String in sentence.split(" ", false):
		out.append(raw.strip_edges().trim_suffix(".").trim_suffix(","))
	return out


func _text_of(screen: Node, node_name: String) -> String:
	var node: Node = screen.find_child(node_name, true, false)
	if node is Label:
		return (node as Label).text
	if node is Button:
		return (node as Button).text
	return "<missing>"
